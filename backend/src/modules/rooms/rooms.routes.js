const express = require('express');
const fs = require('fs');
const path = require('path');
const bcrypt = require('bcryptjs');
const { AccessToken, RoomServiceClient } = require('livekit-server-sdk');
const { pool } = require('../../config/db');
const { requireAuth } = require('../../middleware/auth');
const { emitToUser, handleTempRoomOwnerLeave } = require('../../sockets/socket');

const router = express.Router();

const LIVEKIT_URL = process.env.LIVEKIT_URL || 'ws://localhost:7880';
const LIVEKIT_API_KEY = process.env.LIVEKIT_API_KEY || 'devkey';
const LIVEKIT_API_SECRET = process.env.LIVEKIT_API_SECRET || 'secret';

let roomCodeReady = false;
async function ensureRoomCodeColumn() {
  if (roomCodeReady) return;
  await pool.query(
    `ALTER TABLE voice_rooms
       ADD COLUMN IF NOT EXISTS room_code VARCHAR(7) UNIQUE,
       ADD COLUMN IF NOT EXISTS announcement TEXT NOT NULL DEFAULT 'Welcome to the room! Be respectful and have fun.',
       ADD COLUMN IF NOT EXISTS ban_text_chat BOOLEAN NOT NULL DEFAULT FALSE,
       ADD COLUMN IF NOT EXISTS is_advance BOOLEAN NOT NULL DEFAULT FALSE,
       ADD COLUMN IF NOT EXISTS cover_url TEXT DEFAULT '',
       ADD COLUMN IF NOT EXISTS region VARCHAR(40) NOT NULL DEFAULT 'India',
       ADD COLUMN IF NOT EXISTS exp_today INTEGER NOT NULL DEFAULT 0,
       ADD COLUMN IF NOT EXISTS total_exp INTEGER NOT NULL DEFAULT 0,
       ADD COLUMN IF NOT EXISTS background_key VARCHAR(40) NOT NULL DEFAULT 'brief',
       ADD COLUMN IF NOT EXISTS room_mode VARCHAR(24) NOT NULL DEFAULT 'normal',
       ADD COLUMN IF NOT EXISTS video_id VARCHAR(32) DEFAULT ''`
  );
  await pool.query(
    `CREATE TABLE IF NOT EXISTS room_followers (
       room_id UUID NOT NULL REFERENCES voice_rooms(id) ON DELETE CASCADE,
       user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
       followed_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
       PRIMARY KEY (room_id, user_id)
     )`
  );
  await pool.query(
    `CREATE TABLE IF NOT EXISTS room_members (
       room_id UUID NOT NULL REFERENCES voice_rooms(id) ON DELETE CASCADE,
       user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
       joined_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
       PRIMARY KEY (room_id, user_id)
     )`
  );
  roomCodeReady = true;
}

async function generateUniqueRoomCode() {
  for (let attempt = 0; attempt < 15; attempt++) {
    const code = String(Math.floor(1000000 + Math.random() * 9000000));
    const existing = await pool.query(
      'SELECT 1 FROM voice_rooms WHERE room_code = $1',
      [code]
    );
    if (existing.rows.length === 0) return code;
  }
  throw new Error('Could not generate unique 7-digit room code');
}

function getRoomService() {
  const httpUrl = LIVEKIT_URL.replace(/^ws:/, 'http:').replace(/^wss:/, 'https:');
  return new RoomServiceClient(httpUrl, LIVEKIT_API_KEY, LIVEKIT_API_SECRET);
}

async function getUserRoomRole(roomId, userId, hostId) {
  if (hostId === userId) return 'owner';
  const modRes = await pool.query(
    'SELECT 1 FROM room_moderators WHERE room_id = $1 AND user_id = $2',
    [roomId, userId]
  );
  return modRes.rows.length > 0 ? 'moderator' : 'member';
}

// GET /api/rooms
router.get('/', requireAuth, async (req, res) => {
  try {
    await ensureRoomCodeColumn();
    const category = String(req.query.category || '').trim();
    const params = [];
    let where = 'WHERE r.is_active = TRUE';

    if (category && category !== 'All' && category !== 'Recents') {
      const lower = category.toLowerCase();
      if (lower === 'games' || lower === 'game' || lower === 'gaming') {
        where += ` AND LOWER(r.category) IN ('game', 'games', 'gaming')`;
      } else if (lower === 'video') {
        where += ` AND (LOWER(r.category) = 'video' OR r.room_mode = 'video')`;
      } else {
        params.push(category);
        where += ` AND LOWER(r.category) = LOWER($${params.length})`;
      }
    }

    const result = await pool.query(
      `SELECT r.id, r.room_code, r.title, r.category, r.announcement, r.ban_text_chat, r.is_advance,
              r.room_mode, r.host_id, r.is_private, r.created_at,
              u.display_name AS host_name, u.username AS host_username, u.avatar_url AS host_avatar_url
       FROM voice_rooms r
       JOIN users u ON u.id = r.host_id
       ${where}
       ORDER BY r.created_at DESC
       LIMIT 50`,
      params
    );

    const rooms = result.rows.map((r) => ({
      id: r.id,
      roomCode: r.room_code,
      title: r.title,
      category: r.category,
      roomMode: r.room_mode || 'normal',
      announcement: r.announcement,
      banTextChat: r.ban_text_chat,
      isAdvance: r.is_advance === true,
      hostId: r.host_id,
      hostName: r.host_name || r.host_username,
      hostAvatarUrl: r.host_avatar_url || '',
      isPrivate: r.is_private,
      createdAt: r.created_at,
    }));

    return res.status(200).json({ rooms });
  } catch (error) {
    console.error('List rooms error:', error);
    return res.status(500).json({ error: 'Failed to load voice rooms' });
  }
});

// POST /api/rooms
router.post('/', requireAuth, async (req, res) => {
  try {
    const title = String(req.body.title || '').trim();
    const category = String(req.body.category || 'Gaming').trim();
    const isPrivate = Boolean(req.body.isPrivate);
    const pin = String(req.body.pin || '').trim();

    if (title.length < 2) {
      return res.status(400).json({ error: 'Room title must be at least 2 characters' });
    }
    if (isPrivate && pin.length < 4) {
      return res.status(400).json({ error: 'Private room requires a 4+ digit PIN' });
    }

    await ensureRoomCodeColumn();
    const pinHash = isPrivate ? await bcrypt.hash(pin, 8) : null;
    const roomCode = await generateUniqueRoomCode();

    const created = await pool.query(
      `INSERT INTO voice_rooms (room_code, title, category, host_id, is_private, pin_hash)
       VALUES ($1, $2, $3, $4, $5, $6)
       RETURNING id, room_code, title, category, host_id, is_private, created_at`,
      [roomCode, title, category, req.user.id, isPrivate, pinHash]
    );

    const r = created.rows[0];
    const roomPayload = {
      id: r.id,
      roomCode: r.room_code,
      title: r.title,
      category: r.category,
      hostId: r.host_id,
      hostName: req.user.displayName,
      isPrivate: r.is_private,
      createdAt: r.created_at,
    };

    const io = req.app.get('io');
    if (io) {
      io.emit('rooms:updated', { action: 'created', room: roomPayload });
    }

    return res.status(201).json({ room: roomPayload });
  } catch (error) {
    console.error('Create room error:', error);
    return res.status(500).json({ error: 'Failed to create voice room' });
  }
});

async function handleJoinRoom(room, req, res) {
  const roomId = room.id;
  const pin = String(req.body?.pin || '').trim();

  // Enforce room ban
  const banRes = await pool.query(
    'SELECT 1 FROM room_bans WHERE room_id = $1 AND user_id = $2',
    [roomId, req.user.id]
  );
  if (banRes.rows.length > 0) {
    return res.status(403).json({ error: 'You are banned from this voice room' });
  }

  // Enforce private room PIN (host bypasses PIN)
  if (room.is_private && room.host_id !== req.user.id) {
    const validPin = room.pin_hash && (await bcrypt.compare(pin, room.pin_hash));
    if (!validPin) {
      return res.status(403).json({ error: 'Invalid room PIN' });
    }
  }

  const role = await getUserRoomRole(roomId, req.user.id, room.host_id);

  const at = new AccessToken(LIVEKIT_API_KEY, LIVEKIT_API_SECRET, {
    identity: req.user.id,
    name: req.user.displayName,
  });
  at.addGrant({
    roomJoin: true,
    room: `playzone_${roomId}`,
    canPublish: true,
    canSubscribe: true,
    canPublishData: true,
  });

  const token = await at.toJwt();

  const [memCountRes, folCountRes, isMemRes, isFolRes, adminsRes] = await Promise.all([
    pool.query('SELECT COUNT(*)::int AS cnt FROM room_members WHERE room_id = $1', [roomId]),
    pool.query('SELECT COUNT(*)::int AS cnt FROM room_followers WHERE room_id = $1', [roomId]),
    pool.query('SELECT 1 FROM room_members WHERE room_id = $1 AND user_id = $2', [roomId, req.user.id]),
    pool.query('SELECT 1 FROM room_followers WHERE room_id = $1 AND user_id = $2', [roomId, req.user.id]),
    pool.query(
      `SELECT u.id, u.public_id, u.username, u.display_name, u.avatar_url
       FROM room_moderators rm
       JOIN users u ON u.id = rm.user_id
       WHERE rm.room_id = $1
       ORDER BY rm.assigned_at ASC`,
      [roomId]
    ),
  ]);

  const admins = adminsRes.rows.map((u) => ({
    id: u.id,
    publicId: u.public_id,
    username: u.username,
    displayName: u.display_name || u.username,
    avatarUrl: u.avatar_url || '',
  }));

  return res.status(200).json({
    room: {
      id: room.id,
      roomCode: room.room_code,
      title: room.title,
      category: room.category,
      announcement: room.announcement,
      banTextChat: room.ban_text_chat,
      isAdvance: room.is_advance === true,
      coverUrl: room.cover_url || '',
      backgroundKey: room.background_key || 'brief',
      roomMode: room.room_mode || 'normal',
      videoId: room.video_id || '',
      region: room.region || 'India',
      expToday: room.exp_today ?? 0,
      totalExp: room.total_exp ?? 0,
      membersCount: memCountRes.rows[0]?.cnt ?? 0,
      followersCount: folCountRes.rows[0]?.cnt ?? 0,
      isMember: isMemRes.rows.length > 0,
      isFollowing: isFolRes.rows.length > 0,
      admins,
      hostId: room.host_id,
      hostName: room.host_name || room.host_username,
      hostAvatarUrl: room.host_avatar_url || '',
      isPrivate: room.is_private,
    },
    role,
    livekitUrl: LIVEKIT_URL,
    token,
  });
}

// POST /api/rooms/code/:code/join — join by 7-digit numeric roomCode
router.post('/code/:code/join', requireAuth, async (req, res) => {
  try {
    await ensureRoomCodeColumn();
    const code = String(req.params.code || '').trim();
    if (!/^\d{7}$/.test(code)) {
      return res.status(400).json({ error: 'Please enter a valid 7-digit Room UID' });
    }
    const roomRes = await pool.query(
      `SELECT r.*, u.display_name AS host_name, u.username AS host_username
       FROM voice_rooms r
       JOIN users u ON u.id = r.host_id
       WHERE r.room_code = $1 AND r.is_active = TRUE`,
      [code]
    );
    if (roomRes.rows.length === 0) {
      return res.status(404).json({ error: 'Voice room not found or closed' });
    }
    return await handleJoinRoom(roomRes.rows[0], req, res);
  } catch (error) {
    console.error('Join room by code error:', error);
    return res.status(500).json({ error: 'Failed to join voice room' });
  }
});

// POST /api/rooms/:id/join
router.post('/:id/join', requireAuth, async (req, res) => {
  try {
    const roomId = req.params.id;
    const roomRes = await pool.query(
      `SELECT r.*, u.display_name AS host_name, u.username AS host_username
       FROM voice_rooms r
       JOIN users u ON u.id = r.host_id
       WHERE r.id = $1 AND r.is_active = TRUE`,
      [roomId]
    );
    if (roomRes.rows.length === 0) {
      return res.status(404).json({ error: 'Voice room not found or closed' });
    }
    return await handleJoinRoom(roomRes.rows[0], req, res);
  } catch (error) {
    console.error('Join room error:', error);
    return res.status(500).json({ error: 'Failed to join voice room' });
  }
});

// POST /api/rooms/:id/moderate
router.post('/:id/moderate', requireAuth, async (req, res) => {
  try {
    const roomId = req.params.id;
    const targetUserId = String(req.body.targetUserId || '').trim();
    const action = String(req.body.action || '').trim();
    // action: mute | unmute | kick | ban | promote | demote

    if (!targetUserId || !['mute', 'unmute', 'kick', 'ban', 'promote', 'demote'].includes(action)) {
      return res.status(400).json({ error: 'Invalid moderation action' });
    }

    const roomRes = await pool.query(
      'SELECT id, host_id FROM voice_rooms WHERE id = $1 AND is_active = TRUE',
      [roomId]
    );
    if (roomRes.rows.length === 0) {
      return res.status(404).json({ error: 'Voice room not found' });
    }

    const room = roomRes.rows[0];
    const actorRole = await getUserRoomRole(roomId, req.user.id, room.host_id);
    if (actorRole === 'member') {
      return res.status(403).json({ error: 'Only room owner or moderators can moderate' });
    }
    if (targetUserId === room.host_id) {
      return res.status(403).json({ error: 'Cannot moderate the room owner' });
    }
    if ((action === 'promote' || action === 'demote') && actorRole !== 'owner') {
      return res.status(403).json({ error: 'Only the room owner can manage moderators' });
    }

    const io = req.app.get('io');
    const lkRoomName = `playzone_${roomId}`;

    if (action === 'promote') {
      await pool.query(
        'INSERT INTO room_moderators (room_id, user_id) VALUES ($1, $2) ON CONFLICT DO NOTHING',
        [roomId, targetUserId]
      );
    } else if (action === 'demote') {
      await pool.query(
        'DELETE FROM room_moderators WHERE room_id = $1 AND user_id = $2',
        [roomId, targetUserId]
      );
    } else if (action === 'ban') {
      await pool.query(
        `INSERT INTO room_bans (room_id, user_id, banned_by)
         VALUES ($1, $2, $3) ON CONFLICT DO NOTHING`,
        [roomId, targetUserId, req.user.id]
      );
    }

    // Best-effort LiveKit enforcement (safe if LiveKit isn't running during unit tests)
    try {
      const roomService = getRoomService();
      if (action === 'kick' || action === 'ban') {
        await roomService.removeParticipant(lkRoomName, targetUserId);
      } else if (action === 'mute' || action === 'unmute') {
        await roomService.updateParticipant(lkRoomName, targetUserId, undefined, {
          canPublish: action === 'unmute',
          canSubscribe: true,
        });
      }
    } catch (_) {
      // Ignore if participant isn't currently connected to LiveKit
    }

    if (io) {
      io.to(`voice:${roomId}`).emit('room:moderation', {
        roomId,
        targetUserId,
        action,
      });
      if (action === 'kick' || action === 'ban') {
        emitToUser(io, targetUserId, 'room:removed', { roomId, action });
      }
    }

    return res.status(200).json({ status: 'ok', action, targetUserId });
  } catch (error) {
    console.error('Moderate room error:', error);
    return res.status(500).json({ error: 'Failed to apply moderation action' });
  }
});

// PATCH /api/rooms/:id — owner updates room settings
router.patch('/:id', requireAuth, async (req, res) => {
  try {
    await ensureRoomCodeColumn();
    const roomId = req.params.id;
    const roomRes = await pool.query(
      'SELECT * FROM voice_rooms WHERE id = $1 AND is_active = TRUE',
      [roomId]
    );
    if (roomRes.rows.length === 0) {
      return res.status(404).json({ error: 'Voice room not found' });
    }
    const existing = roomRes.rows[0];
    const actorRole = await getUserRoomRole(roomId, req.user.id, existing.host_id);
    if (actorRole !== 'owner' && actorRole !== 'moderator') {
      return res.status(403).json({ error: 'Only room owner or admins can change settings' });
    }

    const nextTitle =
      req.body.title !== undefined
        ? String(req.body.title).trim()
        : existing.title;
    if (nextTitle.length < 2) {
      return res.status(400).json({ error: 'Room title must be at least 2 characters' });
    }

    const nextCategory =
      req.body.category !== undefined
        ? String(req.body.category).trim()
        : existing.category;
    const nextAnnouncement =
      req.body.announcement !== undefined
        ? String(req.body.announcement).trim()
        : existing.announcement;
    const nextBanTextChat =
      req.body.banTextChat !== undefined
        ? Boolean(req.body.banTextChat)
        : existing.ban_text_chat;
    const nextIsPrivate =
      req.body.isPrivate !== undefined
        ? Boolean(req.body.isPrivate)
        : existing.is_private;
    const nextBackgroundKey =
      req.body.backgroundKey !== undefined
        ? String(req.body.backgroundKey).trim()
        : (existing.background_key || 'brief');
    const nextRoomMode =
      req.body.roomMode !== undefined
        ? String(req.body.roomMode).trim()
        : (existing.room_mode || 'normal');
    const nextVideoId =
      req.body.videoId !== undefined
        ? String(req.body.videoId).trim()
        : (existing.video_id || '');

    let nextPinHash = existing.pin_hash;
    if (req.body.isPrivate === false) {
      nextPinHash = null;
    } else if (req.body.pin !== undefined && String(req.body.pin).trim().length > 0) {
      const pinStr = String(req.body.pin).trim();
      if (pinStr.length < 4) {
        return res.status(400).json({ error: 'Password must be at least 4 characters' });
      }
      nextPinHash = await bcrypt.hash(pinStr, 8);
    } else if (nextIsPrivate && !nextPinHash) {
      return res.status(400).json({ error: 'Private room requires a 4+ digit password' });
    }

    const updated = await pool.query(
      `UPDATE voice_rooms
       SET title = $1,
           category = $2,
           announcement = $3,
           ban_text_chat = $4,
           is_private = $5,
           pin_hash = $6,
           background_key = $7,
           room_mode = $8,
           video_id = $9
       WHERE id = $10
       RETURNING id, room_code, title, category, announcement, ban_text_chat, host_id, is_private, background_key, room_mode, video_id`,
      [
        nextTitle,
        nextCategory,
        nextAnnouncement,
        nextBanTextChat,
        nextIsPrivate,
        nextPinHash,
        nextBackgroundKey,
        nextRoomMode,
        nextVideoId,
        roomId,
      ]
    );

    const r = updated.rows[0];
    const payload = {
      roomId: r.id,
      roomCode: r.room_code,
      title: r.title,
      category: r.category,
      announcement: r.announcement,
      banTextChat: r.ban_text_chat,
      isPrivate: r.is_private,
      backgroundKey: r.background_key || 'brief',
      roomMode: r.room_mode || 'normal',
      videoId: r.video_id || '',
    };

    const io = req.app.get('io');
    if (io) {
      io.to(`voice:${roomId}`).emit('room:settings_updated', payload);
      io.emit('rooms:updated', { action: 'updated', roomId });
    }

    return res.status(200).json({ room: payload });
  } catch (error) {
    console.error('Update room settings error:', error);
    return res.status(500).json({ error: 'Failed to update room settings' });
  }
});

// GET /api/rooms/advance/mine — check if user owns a permanent Advance Voice Room
router.get('/advance/mine', requireAuth, async (req, res) => {
  try {
    await ensureRoomCodeColumn();
    const resRoom = await pool.query(
      `SELECT r.*, u.display_name AS host_name, u.username AS host_username, u.avatar_url AS host_avatar_url
       FROM voice_rooms r
       JOIN users u ON u.id = r.host_id
       WHERE r.host_id = $1 AND r.is_advance = TRUE AND r.is_active = TRUE
       LIMIT 1`,
      [req.user.id]
    );
    if (resRoom.rows.length === 0) {
      return res.status(200).json({ room: null });
    }
    const r = resRoom.rows[0];
    return res.status(200).json({
      room: {
        id: r.id,
        roomCode: r.room_code,
        title: r.title,
        category: r.category,
        announcement: r.announcement,
        banTextChat: r.ban_text_chat,
        isAdvance: true,
        hostId: r.host_id,
        hostName: r.host_name || r.host_username,
        hostAvatarUrl: r.host_avatar_url || '',
        isPrivate: r.is_private,
      },
    });
  } catch (error) {
    console.error('Get my advance room error:', error);
    return res.status(500).json({ error: 'Failed to check advance room' });
  }
});

// POST /api/rooms/advance/refresh-ids — deduct 100 gold (when requested) and return 6 unique 7-digit IDs
router.post('/advance/refresh-ids', requireAuth, async (req, res) => {
  const client = await pool.connect();
  try {
    await ensureRoomCodeColumn();
    const chargeFee = Boolean(req.body?.chargeFee);
    await client.query('BEGIN');

    let updatedCoins = null;
    if (chargeFee) {
      const userRes = await client.query(
        'SELECT coins FROM users WHERE id = $1 FOR UPDATE',
        [req.user.id]
      );
      const currentCoins = userRes.rows[0]?.coins ?? 0;
      if (currentCoins < 100) {
        await client.query('ROLLBACK');
        return res.status(400).json({ error: 'Gold Not Enough' });
      }
      const upd = await client.query(
        'UPDATE users SET coins = coins - 100 WHERE id = $1 RETURNING coins',
        [req.user.id]
      );
      updatedCoins = upd.rows[0].coins;
      await client.query(
        `INSERT INTO coin_transactions (user_id, amount, type, description)
         VALUES ($1, -100, 'advance_id_refresh', 'Refreshed 6 Advance Room IDs')`,
        [req.user.id]
      );
    } else {
      const userRes = await client.query('SELECT coins FROM users WHERE id = $1', [req.user.id]);
      updatedCoins = userRes.rows[0]?.coins ?? 0;
    }

    const ids = [];
    const seen = new Set();
    while (ids.length < 6) {
      const candidate = String(Math.floor(1000000 + Math.random() * 9000000));
      if (seen.has(candidate)) continue;
      const exists = await client.query(
        'SELECT 1 FROM voice_rooms WHERE room_code = $1',
        [candidate]
      );
      if (exists.rows.length === 0) {
        seen.add(candidate);
        ids.push(candidate);
      }
    }

    await client.query('COMMIT');
    return res.status(200).json({ ids, coins: updatedCoins });
  } catch (error) {
    await client.query('ROLLBACK');
    console.error('Refresh advance IDs error:', error);
    return res.status(500).json({ error: 'Failed to generate room IDs' });
  } finally {
    client.release();
  }
});

// POST /api/rooms/advance/purchase — deduct 1899 gold and create permanent Advance Voice Room
router.post('/advance/purchase', requireAuth, async (req, res) => {
  const client = await pool.connect();
  try {
    await ensureRoomCodeColumn();
    const roomCode = String(req.body?.roomCode || '').trim();
    if (!/^\d{7}$/.test(roomCode)) {
      return res.status(400).json({ error: 'Please select a valid 7-digit Room ID' });
    }

    await client.query('BEGIN');
    const existingAdvance = await client.query(
      'SELECT id FROM voice_rooms WHERE host_id = $1 AND is_advance = TRUE AND is_active = TRUE',
      [req.user.id]
    );
    if (existingAdvance.rows.length > 0) {
      await client.query('ROLLBACK');
      return res.status(400).json({ error: 'You already own an Advance Voice Room' });
    }

    const codeCheck = await client.query(
      'SELECT 1 FROM voice_rooms WHERE room_code = $1',
      [roomCode]
    );
    if (codeCheck.rows.length > 0) {
      await client.query('ROLLBACK');
      return res.status(409).json({ error: 'This Room ID is already taken, please refresh' });
    }

    const userRes = await client.query(
      'SELECT coins, display_name, username FROM users WHERE id = $1 FOR UPDATE',
      [req.user.id]
    );
    const userRow = userRes.rows[0];
    if (!userRow || userRow.coins < 1899) {
      await client.query('ROLLBACK');
      return res.status(400).json({ error: 'Gold Not Enough' });
    }

    const updUser = await client.query(
      'UPDATE users SET coins = coins - 1899 WHERE id = $1 RETURNING coins',
      [req.user.id]
    );
    await client.query(
      `INSERT INTO coin_transactions (user_id, amount, type, description)
       VALUES ($1, -1899, 'advance_room_purchase', $2)`,
      [req.user.id, `Purchased Advance Voice Room ID: ${roomCode}`]
    );

    const defaultTitle = `${userRow.display_name || userRow.username}'s Room`;
    const created = await client.query(
      `INSERT INTO voice_rooms (room_code, title, category, host_id, is_private, is_advance)
       VALUES ($1, $2, 'Friends', $3, FALSE, TRUE)
       RETURNING id, room_code, title, category, announcement, ban_text_chat, is_advance, host_id, is_private, created_at`,
      [roomCode, defaultTitle, req.user.id]
    );

    await client.query('COMMIT');
    const r = created.rows[0];
    return res.status(201).json({
      coins: updUser.rows[0].coins,
      room: {
        id: r.id,
        roomCode: r.room_code,
        title: r.title,
        category: r.category,
        announcement: r.announcement,
        banTextChat: r.ban_text_chat,
        isAdvance: true,
        hostId: r.host_id,
        hostName: userRow.display_name || userRow.username,
        isPrivate: r.is_private,
        createdAt: r.created_at,
      },
    });
  } catch (error) {
    await client.query('ROLLBACK');
    console.error('Purchase advance room error:', error);
    return res.status(500).json({ error: 'Failed to purchase Advance Voice Room' });
  } finally {
    client.release();
  }
});

// POST /api/rooms/:id/cover — owner uploads room cover photo
router.post('/:id/cover', requireAuth, async (req, res) => {
  try {
    await ensureRoomCodeColumn();
    const roomId = req.params.id;
    const roomRes = await pool.query(
      'SELECT id, host_id FROM voice_rooms WHERE id = $1 AND is_active = TRUE',
      [roomId]
    );
    if (roomRes.rows.length === 0) {
      return res.status(404).json({ error: 'Voice room not found' });
    }
    const actorRole = await getUserRoomRole(roomId, req.user.id, roomRes.rows[0].host_id);
    if (actorRole !== 'owner' && actorRole !== 'moderator') {
      return res.status(403).json({ error: 'Only room owner or admins can change cover photo' });
    }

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

    const dir = path.join(__dirname, '..', '..', '..', 'uploads', 'rooms');
    fs.mkdirSync(dir, { recursive: true });
    const filename = `${roomId}_${Date.now()}.${ext}`;
    fs.writeFileSync(path.join(dir, filename), buffer);

    const coverUrl = `/uploads/rooms/${filename}`;
    await pool.query('UPDATE voice_rooms SET cover_url = $1 WHERE id = $2', [
      coverUrl,
      roomId,
    ]);

    const io = req.app.get('io');
    if (io) {
      io.to(`voice:${roomId}`).emit('room:settings_updated', {
        roomId,
        coverUrl,
      });
    }

    return res.status(200).json({ coverUrl });
  } catch (error) {
    console.error('Upload room cover error:', error);
    return res.status(500).json({ error: 'Failed to upload room cover' });
  }
});

// POST /api/rooms/:id/follow — toggle follow on an Advance Room
router.post('/:id/follow', requireAuth, async (req, res) => {
  try {
    await ensureRoomCodeColumn();
    const roomId = req.params.id;
    const exists = await pool.query(
      'SELECT 1 FROM room_followers WHERE room_id = $1 AND user_id = $2',
      [roomId, req.user.id]
    );
    let isFollowing = false;
    if (exists.rows.length > 0) {
      await pool.query(
        'DELETE FROM room_followers WHERE room_id = $1 AND user_id = $2',
        [roomId, req.user.id]
      );
      isFollowing = false;
    } else {
      await pool.query(
        'INSERT INTO room_followers (room_id, user_id) VALUES ($1, $2) ON CONFLICT DO NOTHING',
        [roomId, req.user.id]
      );
      isFollowing = true;
    }
    const cntRes = await pool.query(
      'SELECT COUNT(*)::int AS cnt FROM room_followers WHERE room_id = $1',
      [roomId]
    );
    return res.status(200).json({
      isFollowing,
      followersCount: cntRes.rows[0]?.cnt ?? 0,
    });
  } catch (error) {
    console.error('Follow room error:', error);
    return res.status(500).json({ error: 'Failed to update follow status' });
  }
});

// POST /api/rooms/:id/join-member — join Advance Room as a member
router.post('/:id/join-member', requireAuth, async (req, res) => {
  try {
    await ensureRoomCodeColumn();
    const roomId = req.params.id;
    await pool.query(
      'INSERT INTO room_members (room_id, user_id) VALUES ($1, $2) ON CONFLICT DO NOTHING',
      [roomId, req.user.id]
    );
    const cntRes = await pool.query(
      'SELECT COUNT(*)::int AS cnt FROM room_members WHERE room_id = $1',
      [roomId]
    );
    return res.status(200).json({
      isMember: true,
      membersCount: cntRes.rows[0]?.cnt ?? 0,
    });
  } catch (error) {
    console.error('Join room member error:', error);
    return res.status(500).json({ error: 'Failed to join room' });
  }
});

// POST /api/rooms/:id/leave-member — unfollow / leave Advance Room membership
router.post('/:id/leave-member', requireAuth, async (req, res) => {
  try {
    await ensureRoomCodeColumn();
    const roomId = req.params.id;
    await pool.query(
      'DELETE FROM room_members WHERE room_id = $1 AND user_id = $2',
      [roomId, req.user.id]
    );
    await pool.query(
      'DELETE FROM room_followers WHERE room_id = $1 AND user_id = $2',
      [roomId, req.user.id]
    );
    const [memCnt, folCnt] = await Promise.all([
      pool.query('SELECT COUNT(*)::int AS cnt FROM room_members WHERE room_id = $1', [roomId]),
      pool.query('SELECT COUNT(*)::int AS cnt FROM room_followers WHERE room_id = $1', [roomId]),
    ]);
    return res.status(200).json({
      isMember: false,
      isFollowing: false,
      membersCount: memCnt.rows[0]?.cnt ?? 0,
      followersCount: folCnt.rows[0]?.cnt ?? 0,
    });
  } catch (error) {
    console.error('Leave room member error:', error);
    return res.status(500).json({ error: 'Failed to leave room membership' });
  }
});

// GET /api/rooms/:id/admins — list admins for a room
router.get('/:id/admins', requireAuth, async (req, res) => {
  try {
    const roomId = req.params.id;
    const adminsRes = await pool.query(
      `SELECT u.id, u.public_id, u.username, u.display_name, u.avatar_url
       FROM room_moderators rm
       JOIN users u ON u.id = rm.user_id
       WHERE rm.room_id = $1
       ORDER BY rm.assigned_at ASC`,
      [roomId]
    );
    return res.status(200).json({
      admins: adminsRes.rows.map((u) => ({
        id: u.id,
        publicId: u.public_id,
        username: u.username,
        displayName: u.display_name || u.username,
        avatarUrl: u.avatar_url || '',
      })),
    });
  } catch (error) {
    console.error('List room admins error:', error);
    return res.status(500).json({ error: 'Failed to load room admins' });
  }
});

// GET /api/rooms/:id/members — list joined members (not followers) eligible for admin
router.get('/:id/members', requireAuth, async (req, res) => {
  try {
    await ensureRoomCodeColumn();
    const roomId = req.params.id;
    const roomRes = await pool.query('SELECT host_id FROM voice_rooms WHERE id = $1', [roomId]);
    if (roomRes.rows.length === 0) {
      return res.status(404).json({ error: 'Voice room not found' });
    }
    const hostId = roomRes.rows[0].host_id;
    const membersRes = await pool.query(
      `SELECT u.id, u.public_id, u.username, u.display_name, u.avatar_url,
              EXISTS (SELECT 1 FROM room_moderators rm WHERE rm.room_id = $1 AND rm.user_id = u.id) AS is_admin
       FROM room_members m
       JOIN users u ON u.id = m.user_id
       WHERE m.room_id = $1 AND u.id <> $2
       ORDER BY m.joined_at DESC`,
      [roomId, hostId]
    );
    return res.status(200).json({
      members: membersRes.rows.map((u) => ({
        id: u.id,
        publicId: u.public_id,
        username: u.username,
        displayName: u.display_name || u.username,
        avatarUrl: u.avatar_url || '',
        isAdmin: u.is_admin === true,
      })),
    });
  } catch (error) {
    console.error('List room members error:', error);
    return res.status(500).json({ error: 'Failed to load room members' });
  }
});

// POST /api/rooms/:id/admins — owner promotes selected joined members to admins
router.post('/:id/admins', requireAuth, async (req, res) => {
  try {
    const roomId = req.params.id;
    const userIds = Array.isArray(req.body?.userIds) ? req.body.userIds : [];
    const roomRes = await pool.query('SELECT host_id FROM voice_rooms WHERE id = $1', [roomId]);
    if (roomRes.rows.length === 0) {
      return res.status(404).json({ error: 'Voice room not found' });
    }
    if (roomRes.rows[0].host_id !== req.user.id) {
      return res.status(403).json({ error: 'Only the room owner can add admins' });
    }

    for (const uid of userIds) {
      const cleanId = String(uid || '').trim();
      if (cleanId && cleanId !== req.user.id) {
        await pool.query(
          'INSERT INTO room_moderators (room_id, user_id) VALUES ($1, $2) ON CONFLICT DO NOTHING',
          [roomId, cleanId]
        );
      }
    }

    const adminsRes = await pool.query(
      `SELECT u.id, u.public_id, u.username, u.display_name, u.avatar_url
       FROM room_moderators rm
       JOIN users u ON u.id = rm.user_id
       WHERE rm.room_id = $1
       ORDER BY rm.assigned_at ASC`,
      [roomId]
    );
    const admins = adminsRes.rows.map((u) => ({
      id: u.id,
      publicId: u.public_id,
      username: u.username,
      displayName: u.display_name || u.username,
      avatarUrl: u.avatar_url || '',
    }));

    const io = req.app.get('io');
    if (io) {
      io.to(`voice:${roomId}`).emit('room:admins_updated', { roomId, admins });
    }
    return res.status(200).json({ admins });
  } catch (error) {
    console.error('Add room admins error:', error);
    return res.status(500).json({ error: 'Failed to add admins' });
  }
});

// DELETE /api/rooms/:id/admins/:targetUserId — owner removes an admin
router.delete('/:id/admins/:targetUserId', requireAuth, async (req, res) => {
  try {
    const { id: roomId, targetUserId } = req.params;
    const roomRes = await pool.query('SELECT host_id FROM voice_rooms WHERE id = $1', [roomId]);
    if (roomRes.rows.length === 0) {
      return res.status(404).json({ error: 'Voice room not found' });
    }
    if (roomRes.rows[0].host_id !== req.user.id) {
      return res.status(403).json({ error: 'Only the room owner can remove admins' });
    }

    await pool.query(
      'DELETE FROM room_moderators WHERE room_id = $1 AND user_id = $2',
      [roomId, targetUserId]
    );

    const adminsRes = await pool.query(
      `SELECT u.id, u.public_id, u.username, u.display_name, u.avatar_url
       FROM room_moderators rm
       JOIN users u ON u.id = rm.user_id
       WHERE rm.room_id = $1
       ORDER BY rm.assigned_at ASC`,
      [roomId]
    );
    const admins = adminsRes.rows.map((u) => ({
      id: u.id,
      publicId: u.public_id,
      username: u.username,
      displayName: u.display_name || u.username,
      avatarUrl: u.avatar_url || '',
    }));

    const io = req.app.get('io');
    if (io) {
      io.to(`voice:${roomId}`).emit('room:admins_updated', { roomId, admins });
    }
    return res.status(200).json({ admins });
  } catch (error) {
    console.error('Remove room admin error:', error);
    return res.status(500).json({ error: 'Failed to remove admin' });
  }
});

// GET /api/rooms/user/:userId/advance — user's own Advance Room + rooms they joined
router.get('/user/:userId/advance', requireAuth, async (req, res) => {
  try {
    await ensureRoomCodeColumn();
    const targetUserId =
      req.params.userId === 'me' ? req.user.id : req.params.userId;

    const formatSummary = (r) => ({
      id: r.id,
      roomCode: r.room_code,
      title: r.title,
      category: r.category,
      coverUrl: r.cover_url || '',
      isAdvance: Boolean(r.is_advance),
      isPrivate: Boolean(r.is_private),
      hostId: r.host_id,
      hostName: r.host_name || 'Player',
      hostAvatarUrl: r.host_avatar_url || '',
      membersCount: r.members_count ?? 0,
    });

    const [myRes, joinedRes] = await Promise.all([
      pool.query(
        `SELECT r.*, u.display_name AS host_name, u.avatar_url AS host_avatar_url,
                (SELECT COUNT(*)::int FROM room_members rm2 WHERE rm2.room_id = r.id) AS members_count
         FROM voice_rooms r
         JOIN users u ON u.id = r.host_id
         WHERE r.host_id = $1 AND r.is_advance = TRUE AND r.is_active = TRUE
         LIMIT 1`,
        [targetUserId]
      ),
      pool.query(
        `SELECT r.*, u.display_name AS host_name, u.avatar_url AS host_avatar_url,
                (SELECT COUNT(*)::int FROM room_members rm2 WHERE rm2.room_id = r.id) AS members_count
         FROM room_members rm
         JOIN voice_rooms r ON r.id = rm.room_id
         JOIN users u ON u.id = r.host_id
         WHERE rm.user_id = $1 AND r.is_active = TRUE
         ORDER BY rm.joined_at DESC`,
        [targetUserId]
      ),
    ]);

    return res.status(200).json({
      myRoom: myRes.rows.length > 0 ? formatSummary(myRes.rows[0]) : null,
      joinedRooms: joinedRes.rows.map(formatSummary),
    });
  } catch (error) {
    console.error('Get user advance rooms error:', error);
    return res.status(500).json({ error: 'Failed to load user rooms' });
  }
});

// DELETE /api/rooms/:id — close temp room if empty, or transfer ownership to lowest-seat user
router.delete('/:id', requireAuth, async (req, res) => {
  try {
    const roomId = req.params.id;
    const io = req.app.get('io');
    const result = await handleTempRoomOwnerLeave(io, roomId, req.user.id);

    if (result.status === 'deleted') {
      try {
        const roomService = getRoomService();
        await roomService.deleteRoom(`playzone_${roomId}`);
      } catch (_) {
        // Ignore if LiveKit room already closed
      }
    }

    return res.status(200).json(result);
  } catch (error) {
    console.error('Delete room error:', error);
    return res.status(500).json({ error: 'Failed to close voice room' });
  }
});

module.exports = { roomsRouter: router };
