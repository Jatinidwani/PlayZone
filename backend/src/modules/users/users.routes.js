const express = require('express');
const fs = require('fs');
const path = require('path');
const { pool } = require('../../config/db');
const { requireAuth } = require('../../middleware/auth');
const { formatUserRow } = require('../auth/auth.routes');
const { isUserOnline } = require('../../sockets/socket');

const router = express.Router();

let profileColumnsReady = false;
async function ensureProfileColumns() {
  if (profileColumnsReady) return;
  await pool.query(
    "ALTER TABLE users ADD COLUMN IF NOT EXISTS avatar_url TEXT DEFAULT ''"
  );
  await pool.query(
    "ALTER TABLE users ADD COLUMN IF NOT EXISTS gender VARCHAR(16) DEFAULT ''"
  );
  await pool.query(
    "ALTER TABLE users ADD COLUMN IF NOT EXISTS birthday VARCHAR(16) DEFAULT ''"
  );
  await pool.query(
    "ALTER TABLE users ADD COLUMN IF NOT EXISTS region VARCHAR(64) DEFAULT '🇮🇳 India'"
  );
  await pool.query(`
    CREATE TABLE IF NOT EXISTS profile_visitors (
      id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
      profile_user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
      visitor_user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
      is_seen BOOLEAN NOT NULL DEFAULT FALSE,
      visited_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
    );
  `);
  profileColumnsReady = true;
}

// GET /api/users/me
router.get('/me', requireAuth, async (req, res) => {
  try {
    await ensureProfileColumns();
    const userRes = await pool.query('SELECT * FROM users WHERE id = $1', [req.user.id]);
    if (userRes.rows.length === 0) {
      return res.status(404).json({ error: 'User not found' });
    }

    const titlesRes = await pool.query(
      'SELECT id, label, icon_key, color_hex, source FROM user_titles WHERE user_id = $1 ORDER BY awarded_at DESC',
      [req.user.id]
    );

    return res.status(200).json({
      user: formatUserRow(userRes.rows[0], titlesRes.rows),
    });
  } catch (error) {
    console.error('Fetch me error:', error);
    return res.status(500).json({ error: 'Failed to fetch profile' });
  }
});

// PUT /api/users/me
router.put('/me', requireAuth, async (req, res) => {
  try {
    await ensureProfileColumns();
    const displayName = String(req.body.displayName || '').trim();
    const signature = String(req.body.signature ?? '').trim();
    const avatarId = req.body.avatarId ? String(req.body.avatarId).trim() : null;
    const gender = req.body.gender !== undefined ? String(req.body.gender).trim() : null;
    const birthday = req.body.birthday !== undefined ? String(req.body.birthday).trim() : null;
    const region = req.body.region !== undefined ? String(req.body.region).trim() : null;

    if (!displayName) {
      return res.status(400).json({ error: 'Display name cannot be empty' });
    }

    const updated = await pool.query(
      `UPDATE users
       SET display_name = $1,
           signature = $2,
           avatar_id = COALESCE($3, avatar_id),
           gender = COALESCE($4, gender),
           birthday = COALESCE($5, birthday),
           region = COALESCE($6, region)
       WHERE id = $7
       RETURNING *`,
      [displayName, signature, avatarId, gender, birthday, region, req.user.id]
    );

    const titlesRes = await pool.query(
      'SELECT id, label, icon_key, color_hex, source FROM user_titles WHERE user_id = $1 ORDER BY awarded_at DESC',
      [req.user.id]
    );

    return res.status(200).json({
      user: formatUserRow(updated.rows[0], titlesRes.rows),
    });
  } catch (error) {
    console.error('Update me error:', error);
    return res.status(500).json({ error: 'Failed to update profile' });
  }
});

// POST /api/users/me/avatar — upload profile photo (base64 image)
router.post('/me/avatar', requireAuth, async (req, res) => {
  try {
    await ensureProfileColumns();
    const rawBase64 = String(req.body?.imageBase64 || '').trim();
    const mimeType = String(req.body?.mimeType || 'image/jpeg').toLowerCase();

    if (!rawBase64) {
      return res.status(400).json({ error: 'Image data is required' });
    }

    const cleanBase64 = rawBase64.replace(/^data:image\/\w+;base64,/, '');
    const buffer = Buffer.from(cleanBase64, 'base64');
    if (buffer.length === 0 || buffer.length > 4 * 1024 * 1024) {
      return res.status(400).json({ error: 'Image must be under 4 MB' });
    }

    let ext = 'jpg';
    if (mimeType.includes('png')) ext = 'png';
    else if (mimeType.includes('webp')) ext = 'webp';

    const dir = path.join(__dirname, '..', '..', '..', 'uploads', 'avatars');
    fs.mkdirSync(dir, { recursive: true });

    const filename = `${req.user.id}_${Date.now()}.${ext}`;
    fs.writeFileSync(path.join(dir, filename), buffer);

    const avatarUrl = `/uploads/avatars/${filename}`;
    const updated = await pool.query(
      'UPDATE users SET avatar_url = $1 WHERE id = $2 RETURNING *',
      [avatarUrl, req.user.id]
    );
    const titlesRes = await pool.query(
      'SELECT id, label, icon_key, color_hex, source FROM user_titles WHERE user_id = $1 ORDER BY awarded_at DESC',
      [req.user.id]
    );

    return res.status(200).json({
      avatarUrl,
      user: formatUserRow(updated.rows[0], titlesRes.rows),
    });
  } catch (error) {
    console.error('Upload avatar error:', error);
    return res.status(500).json({ error: 'Failed to upload profile photo' });
  }
});

// PUT /api/users/me/privacy
router.put('/me/privacy', requireAuth, async (req, res) => {
  try {
    const { allowFriendRequests, friendsOnlyInvites, showOnlineStatus } = req.body;

    const updated = await pool.query(
      `UPDATE users
       SET allow_friend_requests = COALESCE($1, allow_friend_requests),
           friends_only_invites = COALESCE($2, friends_only_invites),
           show_online_status = COALESCE($3, show_online_status)
       WHERE id = $4
       RETURNING *`,
      [allowFriendRequests, friendsOnlyInvites, showOnlineStatus, req.user.id]
    );

    return res.status(200).json({
      user: formatUserRow(updated.rows[0], []),
    });
  } catch (error) {
    console.error('Update privacy error:', error);
    return res.status(500).json({ error: 'Failed to update privacy settings' });
  }
});

// GET /api/users/me/visitors — fetch visitor counts and visitor list
router.get('/me/visitors', requireAuth, async (req, res) => {
  try {
    await ensureProfileColumns();
    const [countsRes, listRes] = await Promise.all([
      pool.query(
        `SELECT
           COUNT(*)::int AS total_visitors,
           COUNT(*) FILTER (WHERE is_seen = FALSE)::int AS new_visitors
         FROM profile_visitors
         WHERE profile_user_id = $1`,
        [req.user.id]
      ),
      pool.query(
        `SELECT pv.id, pv.visitor_user_id, pv.is_seen, pv.visited_at,
                u.public_id, u.display_name, u.avatar_id, u.avatar_url,
                u.signature, u.region, u.level, u.charm, u.squad_name
         FROM profile_visitors pv
         JOIN users u ON u.id = pv.visitor_user_id
         WHERE pv.profile_user_id = $1
         ORDER BY pv.visited_at DESC`,
        [req.user.id]
      ),
    ]);

    const counts = countsRes.rows[0] || {};
    return res.status(200).json({
      newVisitors: counts.new_visitors || 0,
      totalVisitors: counts.total_visitors || 0,
      visitors: listRes.rows.map((v) => ({
        id: v.id,
        visitorUserId: v.visitor_user_id,
        publicId: v.public_id,
        displayName: v.display_name,
        avatarId: v.avatar_id,
        avatarUrl: v.avatar_url || '',
        signature: v.signature || '',
        region: (v.region && v.region.trim()) ? v.region : '🇮🇳 India',
        level: v.level || 1,
        charm: v.charm || 0,
        squadName: v.squad_name || 'PLAYZONE',
        isSeen: Boolean(v.is_seen),
        visitedAt: v.visited_at,
      })),
    });
  } catch (error) {
    console.error('Fetch visitors error:', error);
    return res.status(500).json({ error: 'Failed to load visitors' });
  }
});

// POST /api/users/me/visitors/seen — mark unseen visitors as seen
router.post('/me/visitors/seen', requireAuth, async (req, res) => {
  try {
    await ensureProfileColumns();
    await pool.query(
      'UPDATE profile_visitors SET is_seen = TRUE WHERE profile_user_id = $1 AND is_seen = FALSE',
      [req.user.id]
    );
    return res.status(200).json({ ok: true });
  } catch (error) {
    console.error('Mark visitors seen error:', error);
    return res.status(500).json({ error: 'Failed to mark visitors seen' });
  }
});

// DELETE /api/users/me/visitors — Clear All visitors
router.delete('/me/visitors', requireAuth, async (req, res) => {
  try {
    await ensureProfileColumns();
    await pool.query('DELETE FROM profile_visitors WHERE profile_user_id = $1', [
      req.user.id,
    ]);
    return res.status(200).json({ ok: true, newVisitors: 0, totalVisitors: 0 });
  } catch (error) {
    console.error('Clear visitors error:', error);
    return res.status(500).json({ error: 'Failed to clear visitors' });
  }
});

// POST /api/users/:id/visit — record a profile visit immediately
router.post('/:id/visit', requireAuth, async (req, res) => {
  try {
    await ensureProfileColumns();
    const key = String(req.params.id || '').trim();
    if (!key) {
      return res.status(400).json({ error: 'User ID is required' });
    }
    const isUuid = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(key);
    const targetRes = await pool.query(
      isUuid ? 'SELECT id FROM users WHERE id = $1' : 'SELECT id FROM users WHERE public_id = $1',
      [key]
    );
    if (targetRes.rows.length === 0) {
      return res.status(404).json({ error: 'User not found' });
    }
    const profileUserId = targetRes.rows[0].id;
    if (profileUserId === req.user.id) {
      return res.status(200).json({ ok: true, skippedSelf: true });
    }

    await pool.query(
      'INSERT INTO profile_visitors (profile_user_id, visitor_user_id, is_seen) VALUES ($1, $2, FALSE)',
      [profileUserId, req.user.id]
    );

    const countRes = await pool.query(
      'SELECT COUNT(*)::int AS total_visitors FROM profile_visitors WHERE profile_user_id = $1',
      [profileUserId]
    );
    return res.status(201).json({
      ok: true,
      totalVisitors: countRes.rows[0]?.total_visitors || 0,
    });
  } catch (error) {
    console.error('Record visit error:', error);
    return res.status(500).json({ error: 'Failed to record visit' });
  }
});

// GET /api/users/:id — lookup profile by UUID or 8-digit public_id
router.get('/:id', requireAuth, async (req, res) => {
  try {
    await ensureProfileColumns();
    const key = String(req.params.id || '').trim();
    if (!key) {
      return res.status(400).json({ error: 'User ID is required' });
    }

    const isUuid = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(key);
    const userRes = await pool.query(
      isUuid
        ? 'SELECT * FROM users WHERE id = $1'
        : 'SELECT * FROM users WHERE public_id = $1',
      [key]
    );
    if (userRes.rows.length === 0) {
      return res.status(404).json({ error: 'User not found' });
    }

    const userRow = userRes.rows[0];
    const [titlesRes, gamesRes, friendRes, giftsReceivedRes, giftsGivenRes] = await Promise.all([
      pool.query(
        'SELECT id, label, icon_key, color_hex, source FROM user_titles WHERE user_id = $1 ORDER BY awarded_at DESC',
        [userRow.id]
      ),
      pool.query(
        'SELECT COUNT(*)::int AS cnt FROM game_sessions WHERE winner_id = $1',
        [userRow.id]
      ).catch(() => ({ rows: [{ cnt: 0 }] })),
      pool.query(
        `SELECT requester_id, addressee_id, status
         FROM friendships
         WHERE (requester_id = $1 AND addressee_id = $2)
            OR (requester_id = $2 AND addressee_id = $1)
         LIMIT 1`,
        [req.user.id, userRow.id]
      ),
      pool.query(
        'SELECT COUNT(*)::int AS cnt FROM gift_logs WHERE receiver_id = $1',
        [userRow.id]
      ).catch(() => ({ rows: [{ cnt: 0 }] })),
      pool.query(
        'SELECT COUNT(*)::int AS cnt FROM gift_logs WHERE sender_id = $1',
        [userRow.id]
      ).catch(() => ({ rows: [{ cnt: 0 }] })),
    ]);

    let friendshipStatus = 'none';
    if (friendRes.rows.length > 0) {
      const f = friendRes.rows[0];
      if (f.status === 'accepted') {
        friendshipStatus = 'accepted';
      } else if (f.status === 'pending') {
        friendshipStatus =
          f.requester_id === req.user.id ? 'pending_sent' : 'pending_received';
      }
    }

    const isOnline =
      userRow.show_online_status === false ? false : isUserOnline(userRow.id);

    return res.status(200).json({
      user: formatUserRow(userRow, titlesRes.rows),
      gamesPlayed: gamesRes.rows[0]?.cnt ?? 0,
      friendshipStatus,
      isOnline,
      giftsReceived: giftsReceivedRes.rows[0]?.cnt ?? 0,
      giftsGiven: giftsGivenRes.rows[0]?.cnt ?? 0,
    });
  } catch (error) {
    console.error('Fetch user profile error:', error);
    return res.status(500).json({ error: 'Failed to load user profile' });
  }
});

module.exports = { usersRouter: router };
