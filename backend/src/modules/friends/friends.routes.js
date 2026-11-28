const express = require('express');
const { pool } = require('../../config/db');
const { requireAuth } = require('../../middleware/auth');
const { isUserOnline, emitToUser } = require('../../sockets/socket');

const router = express.Router();

// GET /api/friends/search?q=...
router.get('/search', requireAuth, async (req, res) => {
  try {
    const q = String(req.query.q || '').trim();
    const digitsOnly = q.replace(/\D/g, '');
    const pattern = digitsOnly ? `%${digitsOnly}%` : '%';

    const result = await pool.query(
      `SELECT u.id, u.public_id, u.display_name, u.avatar_url, u.signature,
              u.level, u.charm, u.squad_name, u.show_online_status,
              (SELECT CASE
                 WHEN f.status = 'accepted' THEN 'accepted'
                 WHEN f.status = 'pending' AND f.requester_id = $1 THEN 'pending_sent'
                 WHEN f.status = 'pending' AND f.addressee_id = $1 THEN 'pending_received'
                 ELSE 'none'
               END
               FROM friendships f
               WHERE (f.requester_id = $1 AND f.addressee_id = u.id)
                  OR (f.requester_id = u.id AND f.addressee_id = $1)
               LIMIT 1) AS friendship_status
       FROM users u
       WHERE u.id <> $1
         AND ($2 = '' OR TRIM(u.public_id) = $2 OR u.public_id LIKE $3)
         AND NOT EXISTS (
           SELECT 1 FROM blocked_users b
           WHERE (b.blocker_id = $1 AND b.blocked_id = u.id)
              OR (b.blocker_id = u.id AND b.blocked_id = $1)
         )
       ORDER BY (TRIM(u.public_id) = $2) DESC, u.created_at DESC
       LIMIT 25`,
      [req.user.id, digitsOnly || q, pattern]
    );

    const players = result.rows.map((row) => ({
      id: row.id,
      publicId: row.public_id,
      displayName: row.display_name,
      avatarUrl: row.avatar_url || '',
      signature: row.signature || '',
      level: row.level,
      charm: row.charm ?? 0,
      squadName: row.squad_name || 'PLAYZONE',
      isOnline: row.show_online_status ? isUserOnline(row.id) : false,
      friendshipStatus: row.friendship_status || 'none',
    }));

    return res.status(200).json({ players });
  } catch (error) {
    console.error('Search players error:', error);
    return res.status(500).json({ error: 'Failed to search players' });
  }
});

// POST /api/friends/request
router.post('/request', requireAuth, async (req, res) => {
  try {
    const targetUserId = String(req.body.targetUserId || '').trim();
    if (!targetUserId || targetUserId === req.user.id) {
      return res.status(400).json({ error: 'Invalid target user' });
    }

    // Check blocked or privacy settings
    const targetRes = await pool.query(
      'SELECT id, allow_friend_requests FROM users WHERE id = $1',
      [targetUserId]
    );
    if (targetRes.rows.length === 0) {
      return res.status(404).json({ error: 'User not found' });
    }
    if (!targetRes.rows[0].allow_friend_requests) {
      return res.status(403).json({ error: 'User is not accepting friend requests' });
    }

    const blocked = await pool.query(
      `SELECT 1 FROM blocked_users
       WHERE (blocker_id = $1 AND blocked_id = $2)
          OR (blocker_id = $2 AND blocked_id = $1)`,
      [req.user.id, targetUserId]
    );
    if (blocked.rows.length > 0) {
      return res.status(403).json({ error: 'Action not allowed' });
    }

    const existing = await pool.query(
      `SELECT id, status FROM friendships
       WHERE (requester_id = $1 AND addressee_id = $2)
          OR (requester_id = $2 AND addressee_id = $1)`,
      [req.user.id, targetUserId]
    );
    if (existing.rows.length > 0) {
      return res.status(409).json({
        error: `Friendship already ${existing.rows[0].status}`,
      });
    }

    const created = await pool.query(
      `INSERT INTO friendships (requester_id, addressee_id, status)
       VALUES ($1, $2, 'pending')
       RETURNING id, status, created_at`,
      [req.user.id, targetUserId]
    );

    const notifRes = await pool.query(
      `INSERT INTO notifications (user_id, type, title, body, reference_id)
       VALUES ($1, 'friend_request', $2, 'Tap to view friend requests', $3)
       RETURNING *`,
      [
        targetUserId,
        `${req.user.displayName} sent you a friend request`,
        created.rows[0].id,
      ]
    );

    const io = req.app.get('io');
    if (io) {
      emitToUser(io, targetUserId, 'notification:new', notifRes.rows[0]);
    }

    return res.status(201).json({ request: created.rows[0] });
  } catch (error) {
    console.error('Friend request error:', error);
    return res.status(500).json({ error: 'Failed to send friend request' });
  }
});

// GET /api/friends/requests
router.get('/requests', requireAuth, async (req, res) => {
  try {
    const incomingRes = await pool.query(
      `SELECT f.id, u.id AS user_id, u.public_id, u.display_name, u.level
       FROM friendships f
       JOIN users u ON u.id = f.requester_id
       WHERE f.addressee_id = $1 AND f.status = 'pending'
       ORDER BY f.created_at DESC`,
      [req.user.id]
    );

    const sentRes = await pool.query(
      `SELECT f.id, u.id AS user_id, u.public_id, u.display_name, u.level
       FROM friendships f
       JOIN users u ON u.id = f.addressee_id
       WHERE f.requester_id = $1 AND f.status = 'pending'
       ORDER BY f.created_at DESC`,
      [req.user.id]
    );

    return res.status(200).json({
      incoming: incomingRes.rows,
      sent: sentRes.rows,
    });
  } catch (error) {
    console.error('List requests error:', error);
    return res.status(500).json({ error: 'Failed to load friend requests' });
  }
});

// POST /api/friends/respond
router.post('/respond', requireAuth, async (req, res) => {
  try {
    const requestId = String(req.body.requestId || '').trim();
    const action = String(req.body.action || '').trim(); // accept | reject

    if (!requestId || !['accept', 'reject'].includes(action)) {
      return res.status(400).json({ error: 'Invalid requestId or action' });
    }

    if (action === 'reject') {
      await pool.query(
        `DELETE FROM friendships WHERE id = $1 AND addressee_id = $2`,
        [requestId, req.user.id]
      );
      return res.status(200).json({ status: 'rejected' });
    }

    const updated = await pool.query(
      `UPDATE friendships
       SET status = 'accepted'
       WHERE id = $1 AND addressee_id = $2 AND status = 'pending'
       RETURNING requester_id`,
      [requestId, req.user.id]
    );
    if (updated.rows.length === 0) {
      return res.status(404).json({ error: 'Friend request not found' });
    }

    const requesterId = updated.rows[0].requester_id;
    const notifRes = await pool.query(
      `INSERT INTO notifications (user_id, type, title, body)
       VALUES ($1, 'friend_accepted', $2, 'You are now friends on PlayZone!')
       RETURNING *`,
      [requesterId, `${req.user.displayName} accepted your friend request`]
    );

    const io = req.app.get('io');
    if (io) {
      emitToUser(io, requesterId, 'notification:new', notifRes.rows[0]);
    }

    return res.status(200).json({ status: 'accepted' });
  } catch (error) {
    console.error('Respond request error:', error);
    return res.status(500).json({ error: 'Failed to respond to request' });
  }
});

// GET /api/friends
router.get('/', requireAuth, async (req, res) => {
  try {
    const friendsRes = await pool.query(
      `SELECT u.id, u.public_id, u.display_name, u.avatar_url, u.level, u.show_online_status,
              (SELECT m.content FROM messages m
               WHERE (m.sender_id = $1 AND m.receiver_id = u.id)
                  OR (m.sender_id = u.id AND m.receiver_id = $1)
               ORDER BY m.created_at DESC LIMIT 1) AS last_message,
              (SELECT COUNT(*)::int FROM messages m
               WHERE m.sender_id = u.id AND m.receiver_id = $1 AND m.is_read = FALSE) AS unread_count
       FROM friendships f
       JOIN users u ON u.id = CASE
         WHEN f.requester_id = $1 THEN f.addressee_id
         ELSE f.requester_id
       END
       WHERE (f.requester_id = $1 OR f.addressee_id = $1)
         AND f.status = 'accepted'
       ORDER BY u.display_name ASC`,
      [req.user.id]
    );

    const friends = friendsRes.rows.map((row) => ({
      id: row.id,
      publicId: row.public_id,
      displayName: row.display_name,
      avatarUrl: row.avatar_url || '',
      level: row.level,
      isOnline: row.show_online_status ? isUserOnline(row.id) : false,
      lastMessage: row.last_message || 'Say hi to your new friend!',
      unreadCount: row.unread_count || 0,
    }));

    return res.status(200).json({ friends });
  } catch (error) {
    console.error('List friends error:', error);
    return res.status(500).json({ error: 'Failed to load friends' });
  }
});

module.exports = { friendsRouter: router };
