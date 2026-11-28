const express = require('express');
const { pool } = require('../../config/db');
const { requireAuth } = require('../../middleware/auth');
const { emitToUser } = require('../../sockets/socket');

const router = express.Router();

// GET /api/games/stats
router.get('/stats', requireAuth, async (req, res) => {
  try {
    const userId = req.user.id;
    const matchesRes = await pool.query(
      `SELECT gm.id, gm.game_type, gm.status, gm.winner_id, gm.player_ids, gm.played_at,
              u.display_name AS winner_name
       FROM game_matches gm
       LEFT JOIN users u ON u.id = gm.winner_id
       WHERE $1 = ANY(gm.player_ids)
       ORDER BY gm.played_at DESC
       LIMIT 20`,
      [userId]
    );

    const matches = matchesRes.rows;
    const played = matches.length;
    const wins = matches.filter((m) => m.winner_id === userId).length;
    const losses = played - wins;
    const winRate = played > 0 ? Math.round((wins / played) * 100) : 0;

    return res.status(200).json({
      stats: { played, wins, losses, winRate },
      history: matches.map((m) => ({
        id: m.id,
        gameType: m.game_type,
        isWin: m.winner_id === userId,
        winnerName: m.winner_name || 'Unknown',
        playedAt: m.played_at,
      })),
    });
  } catch (error) {
    console.error('Fetch game stats error:', error);
    return res.status(500).json({ error: 'Failed to load game stats' });
  }
});

// POST /api/games/invite
router.post('/invite', requireAuth, async (req, res) => {
  try {
    const targetUserId = String(req.body.targetUserId || '').trim();
    const gameType = String(req.body.gameType || 'ludo').trim();

    if (!targetUserId || targetUserId === req.user.id) {
      return res.status(400).json({ error: 'Invalid target user' });
    }

    const blockedInv = await pool
      .query(
        'SELECT block_game_invites FROM chat_settings WHERE user_id = $1 AND peer_user_id = $2',
        [targetUserId, req.user.id]
      )
      .catch(() => ({ rows: [] }));
    if (blockedInv.rows[0]?.block_game_invites) {
      return res.status(403).json({ error: 'This user has blocked your game invitations' });
    }

    const notifRes = await pool.query(
      `INSERT INTO notifications (user_id, type, title, body, reference_id)
       VALUES ($1, 'game_invite', $2, $3, $4)
       RETURNING *`,
      [
        targetUserId,
        `${req.user.displayName} invited you to play ${gameType.toUpperCase()}`,
        'Open PlayZone to accept',
        req.user.id,
      ]
    );

    const io = req.app.get('io');
    if (io) {
      emitToUser(io, targetUserId, 'game:invite', {
        fromUserId: req.user.id,
        fromName: req.user.displayName,
        gameType,
      });
      emitToUser(io, targetUserId, 'notification:new', notifRes.rows[0]);
    }

    return res.status(200).json({ status: 'invited' });
  } catch (error) {
    console.error('Game invite error:', error);
    return res.status(500).json({ error: 'Failed to send game invite' });
  }
});

module.exports = { gamesRouter: router };

