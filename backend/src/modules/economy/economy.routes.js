const express = require('express');
const { pool } = require('../../config/db');
const { requireAuth } = require('../../middleware/auth');
const { emitToUser } = require('../../sockets/socket');

const router = express.Router();

// 5 Gold = 1 Charm ratio across all gifts; 10 Gold = 1 Voice Room EXP
const ROOM_LEVEL_THRESHOLDS = [
  0,
  8000,
  30000,
  100000,
  300000,
  800000,
  2000000,
  4800000,
  11000000,
  24000000,
];

function computeRoomLevel(totalExp) {
  let lv = 1;
  for (let i = 0; i < ROOM_LEVEL_THRESHOLDS.length; i += 1) {
    if (totalExp >= ROOM_LEVEL_THRESHOLDS[i]) lv = i + 1;
  }
  return Math.min(10, Math.max(1, lv));
}

const GIFT_CATALOG = [
  { id: 'rose', category: 'Gift', name: 'Neon Rose', cost: 5, charm: 1, xp: 10, emoji: '🌹' },
  { id: 'controller', category: 'Gift', name: 'Pro Controller', cost: 50, charm: 10, xp: 50, emoji: '🎮' },
  { id: 'crown', category: 'VIP', name: 'Royal Crown', cost: 100, charm: 20, xp: 120, emoji: '👑' },
  { id: 'supercar', category: 'Special', name: 'Cyber Car', cost: 500, charm: 100, xp: 500, emoji: '🏎️' },
];

const DAILY_TASKS = [
  {
    id: 'daily_checkin',
    title: 'Daily Check-In',
    description: 'Log in to PlayZone today',
    coins: 100,
    xp: 30,
  },
  {
    id: 'voice_hangout',
    title: 'Voice Room Vibes',
    description: 'Join or create a Voice Room',
    coins: 150,
    xp: 45,
  },
  {
    id: 'play_ludo',
    title: 'Ludo Challenger',
    description: 'Play a 4-player Ludo match',
    coins: 200,
    xp: 60,
  },
];

async function awardXpAndLevelUp(client, userId, xpGain) {
  const res = await client.query(
    'SELECT xp, level FROM users WHERE id = $1 FOR UPDATE',
    [userId]
  );
  if (res.rows.length === 0) return { xp: 0, level: 1, leveledUp: false };

  let xp = res.rows[0].xp + xpGain;
  let level = res.rows[0].level;
  let leveledUp = false;

  while (xp >= level * 100) {
    xp -= level * 100;
    level += 1;
    leveledUp = true;
  }

  await client.query('UPDATE users SET xp = $1, level = $2 WHERE id = $3', [
    xp,
    level,
    userId,
  ]);

  return { xp, level, leveledUp };
}

/**
 * Calculates random coin return on gift send:
 * - 99.999% chance: random return strictly within [1 .. totalCost]
 * - 0.001% chance: JACKPOT return > totalCost (2x to 5x)
 */
function calculateCoinReturn(totalCost) {
  const roll = Math.random();
  if (roll < 0.00001) {
    const multiplier = 2 + Math.floor(Math.random() * 4); // 2x..5x
    return { coinsReturned: totalCost * multiplier, isJackpot: true };
  }
  const minReturn = Math.max(1, Math.floor(totalCost * 0.1));
  const maxReturn = totalCost;
  const coinsReturned =
    minReturn + Math.floor(Math.random() * (maxReturn - minReturn + 1));
  return { coinsReturned, isJackpot: false };
}

// GET /api/economy/gifts
router.get('/gifts', requireAuth, (_req, res) => {
  return res.status(200).json({ gifts: GIFT_CATALOG });
});

// POST /api/economy/gifts/send
router.post('/gifts/send', requireAuth, async (req, res) => {
  const client = await pool.connect();
  try {
    const receiverId = String(req.body.receiverId || '').trim();
    const giftId = String(req.body.giftId || '').trim();
    const quantity = Math.max(1, Math.min(99, Number(req.body.quantity || 1)));
    const roomId = req.body.roomId ? String(req.body.roomId).trim() : null;

    const gift = GIFT_CATALOG.find((g) => g.id === giftId);
    if (!gift) {
      return res.status(400).json({ error: 'Invalid gift selected' });
    }
    if (!receiverId) {
      return res.status(400).json({ error: 'Invalid receiver' });
    }

    const totalCost = gift.cost * quantity;
    const totalCharm = Math.floor(totalCost / 5); // 5 Gold = 1 Charm
    const totalXp = gift.xp * quantity;

    await client.query('BEGIN');

    const senderRes = await client.query(
      'SELECT coins FROM users WHERE id = $1 FOR UPDATE',
      [req.user.id]
    );
    if (senderRes.rows.length === 0 || senderRes.rows[0].coins < totalCost) {
      await client.query('ROLLBACK');
      return res.status(400).json({ error: 'Not enough coins!' });
    }

    // Deduct gift cost from sender only
    await client.query(
      'UPDATE users SET coins = coins - $1 WHERE id = $2',
      [totalCost, req.user.id]
    );

    // Credit coins + Charm ONLY to receiver
    const updatedReceiver = await client.query(
      'UPDATE users SET coins = coins + $1, charm = charm + $2 WHERE id = $3 RETURNING charm, coins',
      [totalCost, totalCharm, receiverId]
    );
    if (updatedReceiver.rows.length === 0) {
      await client.query('ROLLBACK');
      return res.status(404).json({ error: 'Receiver not found' });
    }

    const updatedSender = await client.query(
      'SELECT coins FROM users WHERE id = $1',
      [req.user.id]
    );
    const coinsReturned = 0;
    const isJackpot = false;

    const levelInfo = await awardXpAndLevelUp(client, receiverId, totalXp);

    await client.query(
      `INSERT INTO coin_transactions (user_id, amount, type, description)
       VALUES ($1, $2, 'gift_sent', $3), ($4, $5, 'gift_received', $6)`,
      [
        req.user.id,
        -totalCost,
        `Sent ${quantity}x ${gift.name}`,
        receiverId,
        totalCost,
        `Received ${quantity}x ${gift.name}`,
      ]
    );

    await client.query(
      `INSERT INTO gift_logs (sender_id, receiver_id, gift_id, gift_name, coins_spent, charm_gained, xp_gained, room_id)
       VALUES ($1, $2, $3, $4, $5, $6, $7, $8)`,
      [
        req.user.id,
        receiverId,
        gift.id,
        `${quantity}x ${gift.name}`,
        totalCost,
        totalCharm,
        totalXp,
        roomId,
      ]
    );

    let roomExpGained = Math.floor(totalCost / 10); // 10 Gold = 1 Room EXP
    let roomExpToday = null;
    let roomTotalExp = null;
    let roomLevel = null;
    if (roomId && roomExpGained > 0) {
      await client.query(
        'ALTER TABLE voice_rooms ADD COLUMN IF NOT EXISTS total_exp INTEGER NOT NULL DEFAULT 0'
      );
      await client.query(
        'ALTER TABLE voice_rooms ADD COLUMN IF NOT EXISTS exp_today INTEGER NOT NULL DEFAULT 0'
      );
      const roomUpd = await client.query(
        `UPDATE voice_rooms
         SET exp_today = LEAST(55000, COALESCE(exp_today, 0) + $1),
             total_exp = COALESCE(total_exp, 0) + $1
         WHERE id = $2
         RETURNING exp_today, total_exp`,
        [roomExpGained, roomId]
      );
      if (roomUpd.rows.length > 0) {
        roomExpToday = roomUpd.rows[0].exp_today ?? 0;
        roomTotalExp = roomUpd.rows[0].total_exp ?? 0;
        roomLevel = computeRoomLevel(roomTotalExp);
      }
    }

    await client.query('COMMIT');

    const eventPayload = {
      senderName: req.user.displayName,
      receiverId,
      giftId: gift.id,
      giftName: gift.name,
      quantity,
      emoji: gift.emoji,
      charmGained: totalCharm,
      receiverCharm: updatedReceiver.rows[0].charm,
      receiverCoins: updatedReceiver.rows[0].coins,
      xpGained: totalXp,
      receiverLevel: levelInfo.level,
      leveledUp: levelInfo.leveledUp,
      roomId,
      roomExpGained,
      roomExpToday,
      roomTotalExp,
      roomLevel,
    };

    const io = req.app.get('io');
    if (io) {
      emitToUser(io, receiverId, 'gift:received', eventPayload);
      if (roomId) {
        io.to(`voice:${roomId}`).emit('gift:received', eventPayload);
        if (roomTotalExp !== null) {
          io.to(`voice:${roomId}`).emit('room:exp_updated', {
            roomId,
            expToday: roomExpToday,
            totalExp: roomTotalExp,
            roomLevel,
          });
        }
      }
    }

    return res.status(200).json({
      coins: updatedSender.rows[0].coins,
      coinsReturned,
      isJackpot,
      gift: eventPayload,
    });
  } catch (error) {
    await client.query('ROLLBACK');
    console.error('Send gift error:', error);
    return res.status(500).json({ error: 'Failed to send gift' });
  } finally {
    client.release();
  }
});

// GET /api/economy/tasks
router.get('/tasks', requireAuth, async (req, res) => {
  try {
    const claimsRes = await pool.query(
      `SELECT task_id FROM task_claims
       WHERE user_id = $1 AND claimed_date = CURRENT_DATE`,
      [req.user.id]
    );
    const claimedSet = new Set(claimsRes.rows.map((r) => r.task_id));

    const tasks = DAILY_TASKS.map((t) => ({
      ...t,
      claimed: claimedSet.has(t.id),
    }));

    return res.status(200).json({ tasks });
  } catch (error) {
    console.error('List tasks error:', error);
    return res.status(500).json({ error: 'Failed to load tasks' });
  }
});

// POST /api/economy/tasks/:taskId/claim
router.post('/tasks/:taskId/claim', requireAuth, async (req, res) => {
  const client = await pool.connect();
  try {
    const task = DAILY_TASKS.find((t) => t.id === req.params.taskId);
    if (!task) {
      return res.status(404).json({ error: 'Task not found' });
    }

    await client.query('BEGIN');

    const insertClaim = await client.query(
      `INSERT INTO task_claims (user_id, task_id, claimed_date)
       VALUES ($1, $2, CURRENT_DATE)
       ON CONFLICT DO NOTHING
       RETURNING task_id`,
      [req.user.id, task.id]
    );
    if (insertClaim.rows.length === 0) {
      await client.query('ROLLBACK');
      return res.status(409).json({ error: 'Task already claimed today' });
    }

    const userRes = await client.query(
      'UPDATE users SET coins = coins + $1 WHERE id = $2 RETURNING coins',
      [task.coins, req.user.id]
    );
    const levelInfo = await awardXpAndLevelUp(client, req.user.id, task.xp);

    await client.query(
      `INSERT INTO coin_transactions (user_id, amount, type, description)
       VALUES ($1, $2, 'task_reward', $3)`,
      [req.user.id, task.coins, `Claimed ${task.title}`]
    );

    await client.query('COMMIT');

    return res.status(200).json({
      coins: userRes.rows[0].coins,
      xp: levelInfo.xp,
      level: levelInfo.level,
      leveledUp: levelInfo.leveledUp,
    });
  } catch (error) {
    await client.query('ROLLBACK');
    console.error('Claim task error:', error);
    return res.status(500).json({ error: 'Failed to claim task' });
  } finally {
    client.release();
  }
});

// POST /api/economy/purchase (Free dev/test coin top-up)
router.post('/purchase', requireAuth, async (req, res) => {
  try {
    const amount = Number(req.body.amount || 500);
    if (![500, 1000, 2000, 5000].includes(amount)) {
      return res.status(400).json({ error: 'Invalid coin package' });
    }

    const updated = await pool.query(
      'UPDATE users SET coins = coins + $1 WHERE id = $2 RETURNING coins',
      [amount, req.user.id]
    );

    await pool.query(
      `INSERT INTO coin_transactions (user_id, amount, type, description)
       VALUES ($1, $2, 'topup', $3)`,
      [req.user.id, amount, `Added ${amount} Coins`]
    );

    return res.status(200).json({ coins: updated.rows[0].coins });
  } catch (error) {
    console.error('Purchase coins error:', error);
    return res.status(500).json({ error: 'Failed to add coins' });
  }
});

module.exports = { economyRouter: router };
