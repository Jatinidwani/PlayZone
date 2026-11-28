const express = require('express');
const { pool } = require('../../config/db');
const { requireAuth } = require('../../middleware/auth');
const { emitToUser } = require('../../sockets/socket');

const router = express.Router();

let chatSettingsReady = false;
async function ensureChatSettingsTable() {
  if (chatSettingsReady) return;
  await pool.query(
    'ALTER TABLE messages ADD COLUMN IF NOT EXISTS visible_to_user_id UUID REFERENCES users(id) ON DELETE CASCADE'
  );
  await pool.query(`
    CREATE TABLE IF NOT EXISTS chat_settings (
      user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
      peer_user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
      mute_notifications BOOLEAN NOT NULL DEFAULT FALSE,
      block_game_invites BOOLEAN NOT NULL DEFAULT FALSE,
      updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
      PRIMARY KEY (user_id, peer_user_id)
    );
  `);
  chatSettingsReady = true;
}

// GET /api/chat/:friendId/settings
router.get('/:friendId/settings', requireAuth, async (req, res) => {
  try {
    await ensureChatSettingsTable();
    const peerId = String(req.params.friendId || '').trim();
    if (!peerId) {
      return res.status(400).json({ error: 'Friend ID is required' });
    }

    const [settingsRes, blockRes, peerRes, friendRes] = await Promise.all([
      pool.query(
        'SELECT mute_notifications, block_game_invites FROM chat_settings WHERE user_id = $1 AND peer_user_id = $2',
        [req.user.id, peerId]
      ),
      pool.query(
        'SELECT 1 FROM blocked_users WHERE blocker_id = $1 AND blocked_id = $2',
        [req.user.id, peerId]
      ),
      pool.query(
        `SELECT id, public_id, display_name, avatar_url, signature, level, charm, squad_name, region
         FROM users WHERE id = $1`,
        [peerId]
      ),
      pool.query(
        `SELECT id, requester_id, status
         FROM friendships
         WHERE (requester_id = $1 AND addressee_id = $2)
            OR (requester_id = $2 AND addressee_id = $1)
         LIMIT 1`,
        [req.user.id, peerId]
      ),
    ]);

    let friendshipStatus = 'none';
    let requestId = null;
    if (friendRes.rows.length > 0) {
      const f = friendRes.rows[0];
      requestId = f.id;
      if (f.status === 'accepted') {
        friendshipStatus = 'accepted';
      } else if (f.status === 'pending') {
        friendshipStatus =
          f.requester_id === req.user.id ? 'pending_sent' : 'pending_received';
      }
    }

    const s = settingsRes.rows[0] || {};
    const p = peerRes.rows[0] || {};

    return res.status(200).json({
      muteNotifications: Boolean(s.mute_notifications),
      blockGameInvites: Boolean(s.block_game_invites),
      isBlocked: blockRes.rows.length > 0,
      friendshipStatus,
      requestId,
      peer: {
        id: p.id || peerId,
        publicId: p.public_id || '',
        displayName: p.display_name || 'Player',
        avatarUrl: p.avatar_url || '',
        signature: p.signature || '',
        level: p.level || 1,
        charm: p.charm || 0,
        squadName: p.squad_name || 'PLAYZONE',
        region: (p.region && p.region.trim()) ? p.region : '🇮🇳 India',
      },
    });
  } catch (error) {
    console.error('Fetch chat settings error:', error);
    return res.status(500).json({ error: 'Failed to load chat settings' });
  }
});

// PUT /api/chat/:friendId/settings
router.put('/:friendId/settings', requireAuth, async (req, res) => {
  try {
    await ensureChatSettingsTable();
    const peerId = String(req.params.friendId || '').trim();
    if (!peerId) {
      return res.status(400).json({ error: 'Friend ID is required' });
    }

    const mute =
      typeof req.body.muteNotifications === 'boolean'
        ? req.body.muteNotifications
        : null;
    const blockGames =
      typeof req.body.blockGameInvites === 'boolean'
        ? req.body.blockGameInvites
        : null;

    const updated = await pool.query(
      `INSERT INTO chat_settings (user_id, peer_user_id, mute_notifications, block_game_invites, updated_at)
       VALUES ($1, $2, COALESCE($3, FALSE), COALESCE($4, FALSE), NOW())
       ON CONFLICT (user_id, peer_user_id)
       DO UPDATE SET
         mute_notifications = COALESCE($3, chat_settings.mute_notifications),
         block_game_invites = COALESCE($4, chat_settings.block_game_invites),
         updated_at = NOW()
       RETURNING mute_notifications, block_game_invites`,
      [req.user.id, peerId, mute, blockGames]
    );

    const row = updated.rows[0];
    return res.status(200).json({
      muteNotifications: Boolean(row.mute_notifications),
      blockGameInvites: Boolean(row.block_game_invites),
    });
  } catch (error) {
    console.error('Update chat settings error:', error);
    return res.status(500).json({ error: 'Failed to update chat settings' });
  }
});

// GET /api/chat/:friendId
router.get('/:friendId', requireAuth, async (req, res) => {
  try {
    await ensureChatSettingsTable();
    const friendId = req.params.friendId;

    await pool.query(
      `UPDATE messages
       SET is_read = TRUE
       WHERE sender_id = $1 AND receiver_id = $2 AND is_read = FALSE
         AND (visible_to_user_id IS NULL OR visible_to_user_id = $2)`,
      [friendId, req.user.id]
    );

    const result = await pool.query(
      `SELECT id, sender_id, receiver_id, content, is_read, created_at
       FROM messages
       WHERE ((sender_id = $1 AND receiver_id = $2)
           OR (sender_id = $2 AND receiver_id = $1))
         AND (visible_to_user_id IS NULL OR visible_to_user_id = $1)
       ORDER BY created_at ASC
       LIMIT 100`,
      [req.user.id, friendId]
    );

    const messages = result.rows.map((m) => ({
      id: m.id,
      senderId: m.sender_id,
      receiverId: m.receiver_id,
      content: m.content,
      isRead: m.is_read,
      createdAt: m.created_at,
    }));

    return res.status(200).json({ messages });
  } catch (error) {
    console.error('Fetch chat error:', error);
    return res.status(500).json({ error: 'Failed to load messages' });
  }
});

// POST /api/chat/:friendId — reliable REST message send + Socket.IO broadcast
router.post('/:friendId', requireAuth, async (req, res) => {
  try {
    const receiverId = String(req.params.friendId || '').trim();
    const content = String(req.body?.content || '').trim();
    if (!receiverId || !content) {
      return res.status(400).json({ error: 'Invalid message' });
    }

    const blocked = await pool.query(
      `SELECT 1 FROM blocked_users
       WHERE (blocker_id = $1 AND blocked_id = $2)
          OR (blocker_id = $2 AND blocked_id = $1)`,
      [req.user.id, receiverId]
    );
    if (blocked.rows.length > 0) {
      return res.status(403).json({ error: 'Cannot message blocked user' });
    }

    const friendRes = await pool.query(
      `SELECT status FROM friendships
       WHERE (requester_id = $1 AND addressee_id = $2)
          OR (requester_id = $2 AND addressee_id = $1)
       LIMIT 1`,
      [req.user.id, receiverId]
    );
    const isAcceptedFriend =
      friendRes.rows.length > 0 && friendRes.rows[0].status === 'accepted';
    if (!isAcceptedFriend) {
      const sentCountRes = await pool.query(
        'SELECT COUNT(*)::int AS cnt FROM messages WHERE sender_id = $1 AND receiver_id = $2',
        [req.user.id, receiverId]
      );
      if ((sentCountRes.rows[0]?.cnt ?? 0) >= 3) {
        return res.status(403).json({
          error: 'You can only send 3 messages until they accept your friend request.',
        });
      }
    }

    const saved = await pool.query(
      `INSERT INTO messages (sender_id, receiver_id, content)
       VALUES ($1, $2, $3)
       RETURNING id, sender_id, receiver_id, content, is_read, created_at`,
      [req.user.id, receiverId, content]
    );

    const msg = saved.rows[0];
    const payload = {
      id: msg.id,
      senderId: msg.sender_id,
      receiverId: msg.receiver_id,
      content: msg.content,
      isRead: msg.is_read,
      createdAt: msg.created_at,
    };

    const io = req.app.get('io');
    if (io) {
      emitToUser(io, receiverId, 'chat:receive', payload);
      emitToUser(io, req.user.id, 'chat:receive', payload);
    }

    return res.status(201).json({ message: payload });
  } catch (error) {
    console.error('Send chat error:', error);
    return res.status(500).json({ error: 'Failed to send message' });
  }
});

module.exports = { chatRouter: router };
