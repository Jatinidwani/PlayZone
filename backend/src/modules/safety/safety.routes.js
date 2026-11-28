const express = require('express');
const { pool } = require('../../config/db');
const { requireAuth } = require('../../middleware/auth');

const router = express.Router();

// POST /api/safety/block
router.post('/block', requireAuth, async (req, res) => {
  try {
    const targetUserId = String(req.body.targetUserId || '').trim();
    if (!targetUserId || targetUserId === req.user.id) {
      return res.status(400).json({ error: 'Invalid target user' });
    }

    await pool.query(
      `INSERT INTO blocked_users (blocker_id, blocked_id)
       VALUES ($1, $2)
       ON CONFLICT (blocker_id, blocked_id) DO NOTHING`,
      [req.user.id, targetUserId]
    );

    // Remove any existing friendship or pending request
    await pool.query(
      `DELETE FROM friendships
       WHERE (requester_id = $1 AND addressee_id = $2)
          OR (requester_id = $2 AND addressee_id = $1)`,
      [req.user.id, targetUserId]
    );

    return res.status(200).json({ status: 'blocked' });
  } catch (error) {
    console.error('Block user error:', error);
    return res.status(500).json({ error: 'Failed to block user' });
  }
});

// GET /api/safety/blocked
router.get('/blocked', requireAuth, async (req, res) => {
  try {
    const result = await pool.query(
      `SELECT u.id, u.public_id, u.display_name, b.created_at
       FROM blocked_users b
       JOIN users u ON u.id = b.blocked_id
       WHERE b.blocker_id = $1
       ORDER BY b.created_at DESC`,
      [req.user.id]
    );
    return res.status(200).json({ blocked: result.rows });
  } catch (error) {
    console.error('List blocked error:', error);
    return res.status(500).json({ error: 'Failed to load blocked users' });
  }
});

// DELETE /api/safety/block/:targetUserId
router.delete('/block/:targetUserId', requireAuth, async (req, res) => {
  try {
    const targetUserId = req.params.targetUserId;
    await pool.query(
      'DELETE FROM blocked_users WHERE blocker_id = $1 AND blocked_id = $2',
      [req.user.id, targetUserId]
    );
    return res.status(200).json({ status: 'unblocked' });
  } catch (error) {
    console.error('Unblock user error:', error);
    return res.status(500).json({ error: 'Failed to unblock user' });
  }
});

// POST /api/safety/report
router.post('/report', requireAuth, async (req, res) => {
  try {
    const targetUserId = String(req.body.targetUserId || '').trim();
    const reason = String(req.body.reason || 'Inappropriate behavior').trim();
    const details = String(req.body.details || '').trim();

    if (!targetUserId || targetUserId === req.user.id) {
      return res.status(400).json({ error: 'Invalid target user' });
    }

    const result = await pool.query(
      `INSERT INTO reports (reporter_id, target_user_id, reason, details)
       VALUES ($1, $2, $3, $4)
       RETURNING id, created_at`,
      [req.user.id, targetUserId, reason, details]
    );

    return res.status(201).json({ report: result.rows[0] });
  } catch (error) {
    console.error('Report user error:', error);
    return res.status(500).json({ error: 'Failed to submit report' });
  }
});

module.exports = { safetyRouter: router };
