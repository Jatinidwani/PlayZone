const jwt = require('jsonwebtoken');
const { pool } = require('../config/db');

// Maps userId -> Set<socketId> for multi-device presence and targeted emits
const onlineUsers = new Map();
// Maps roomId -> Map<userId, { userId, username }> for voice room audience & speakers
const voiceRoomMembers = new Map();
// Maps roomId -> { seats: Array(8), closed: Array(8), muted: Array(8) }
const voiceRoomSeats = new Map();

function getRoomSeatState(roomId) {
  if (!voiceRoomSeats.has(roomId)) {
    voiceRoomSeats.set(roomId, {
      seats: Array(11).fill(null),
      closed: Array(11).fill(false),
      muted: Array(11).fill(false),
    });
  }
  return voiceRoomSeats.get(roomId);
}

function isUserOnline(userId) {
  const sockets = onlineUsers.get(userId);
  return Boolean(sockets && sockets.size > 0);
}

function emitToUser(io, userId, event, payload) {
  const sockets = onlineUsers.get(userId);
  if (!sockets) return;
  for (const socketId of sockets) {
    io.to(socketId).emit(event, payload);
  }
}

async function handleTempRoomOwnerLeave(io, roomId, userId) {
  try {
    const roomRes = await pool.query(
      'SELECT id, host_id, is_advance, video_id FROM voice_rooms WHERE id = $1',
      [roomId]
    );
    if (roomRes.rows.length === 0) {
      return { status: 'deleted', roomId };
    }
    const room = roomRes.rows[0];
    if (room.host_id !== userId) {
      return { status: 'not_owner', roomId };
    }

    if (room.video_id && room.video_id.trim() !== '') {
      await pool.query("UPDATE voice_rooms SET video_id = '' WHERE id = $1", [roomId]);
      if (io) {
        io.to(`voice:${roomId}`).emit('room:settings_updated', {
          roomId,
          videoId: '',
        });
      }
    }

    if (room.is_advance) {
      return { status: 'kept_permanent', roomId };
    }

    // Temporary room: find lowest-index occupied seat (Seat 1 -> Seat 2 -> ... -> Seat 8+)
    const seatState = voiceRoomSeats.get(roomId);
    let nextOwnerIndex = -1;
    let nextOwner = null;
    if (seatState) {
      for (let i = 0; i < seatState.seats.length; i += 1) {
        const s = seatState.seats[i];
        if (s && s.userId && s.userId !== userId) {
          nextOwnerIndex = i;
          nextOwner = s;
          break;
        }
      }
    }

    if (nextOwner) {
      await pool.query('UPDATE voice_rooms SET host_id = $1 WHERE id = $2', [
        nextOwner.userId,
        roomId,
      ]);
      seatState.seats[nextOwnerIndex] = null;
      if (io) {
        io.to(`voice:${roomId}`).emit('room:seats_sync', {
          roomId,
          seats: seatState.seats,
          closed: seatState.closed,
          muted: seatState.muted,
        });
        io.to(`voice:${roomId}`).emit('room:owner_changed', {
          roomId,
          newHostId: nextOwner.userId,
          newHostName: nextOwner.displayName || 'Player',
          newHostAvatarUrl: nextOwner.avatarUrl || '',
        });
        io.to(`voice:${roomId}`).emit('room:message', {
          roomId,
          senderId: 'system',
          senderName: 'system',
          content: `${nextOwner.displayName || 'Player'} is now the room owner`,
        });
        io.emit('rooms:updated', { action: 'updated', roomId });
      }
      return { status: 'transferred', roomId, newHostId: nextOwner.userId };
    }

    // No other user is on any seat -> permanently delete temp room & expire ID
    await pool.query('DELETE FROM voice_rooms WHERE id = $1', [roomId]);
    voiceRoomMembers.delete(roomId);
    voiceRoomSeats.delete(roomId);
    if (io) {
      io.to(`voice:${roomId}`).emit('room:removed', { roomId, action: 'closed' });
      io.emit('rooms:updated', { action: 'deleted', roomId });
    }
    return { status: 'deleted', roomId };
  } catch (err) {
    console.error('handleTempRoomOwnerLeave error:', err);
    return { status: 'error', roomId };
  }
}

function setupSockets(io) {
  io.use((socket, next) => {
    const token = socket.handshake.auth?.token;
    if (!token) {
      return next(new Error('Authentication required'));
    }
    try {
      const payload = jwt.verify(token, process.env.JWT_SECRET);
      socket.user = {
        id: payload.sub,
        displayName: payload.displayName || payload.username || 'Player',
        publicId: payload.publicId || '',
      };
      return next();
    } catch {
      return next(new Error('Invalid token'));
    }
  });

  io.on('connection', (socket) => {
    const userId = socket.user.id;
    if (!onlineUsers.has(userId)) {
      onlineUsers.set(userId, new Set());
    }
    onlineUsers.get(userId).add(socket.id);

    io.emit('user:status', { userId, isOnline: true });

    // Real-time 1-on-1 message
    socket.on('chat:send', async (data, ack) => {
      try {
        const receiverId = String(data?.receiverId || '').trim();
        const content = String(data?.content || '').trim();
        if (!receiverId || !content) {
          if (ack) ack({ ok: false, error: 'Invalid message' });
          return;
        }

        // Check block status
        const blocked = await pool.query(
          `SELECT 1 FROM blocked_users
           WHERE (blocker_id = $1 AND blocked_id = $2)
              OR (blocker_id = $2 AND blocked_id = $1)`,
          [userId, receiverId]
        );
        if (blocked.rows.length > 0) {
          if (ack) ack({ ok: false, error: 'Cannot message blocked user' });
          return;
        }

        // Enforce 3-message limit until the receiver accepts the friend request
        const friendRes = await pool.query(
          `SELECT status FROM friendships
           WHERE (requester_id = $1 AND addressee_id = $2)
              OR (requester_id = $2 AND addressee_id = $1)
           LIMIT 1`,
          [userId, receiverId]
        );
        const isAcceptedFriend =
          friendRes.rows.length > 0 && friendRes.rows[0].status === 'accepted';
        if (!isAcceptedFriend) {
          const sentCountRes = await pool.query(
            'SELECT COUNT(*)::int AS cnt FROM messages WHERE sender_id = $1 AND receiver_id = $2',
            [userId, receiverId]
          );
          if ((sentCountRes.rows[0]?.cnt ?? 0) >= 3) {
            const errMsg =
              'You can only send 3 messages until they accept your friend request.';
            emitToUser(io, userId, 'chat:error', { receiverId, error: errMsg });
            if (ack) ack({ ok: false, error: errMsg });
            return;
          }
        }

        const saved = await pool.query(
          `INSERT INTO messages (sender_id, receiver_id, content)
           VALUES ($1, $2, $3)
           RETURNING id, sender_id, receiver_id, content, is_read, created_at`,
          [userId, receiverId, content]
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

        emitToUser(io, receiverId, 'chat:receive', payload);
        emitToUser(io, userId, 'chat:receive', payload);
        if (ack) ack({ ok: true, message: payload });
      } catch (err) {
        console.error('Socket chat:send error:', err);
        if (ack) ack({ ok: false, error: 'Failed to send message' });
      }
    });

    socket.on('chat:typing', (data) => {
      const receiverId = String(data?.receiverId || '').trim();
      if (!receiverId) return;
      emitToUser(io, receiverId, 'chat:typing', {
        senderId: userId,
        isTyping: Boolean(data?.isTyping),
      });
    });

    // Voice Room real-time text chat & speaker seat sync
    socket.on('room:join', async (data) => {
      const roomId = String(data?.roomId || '').trim();
      if (!roomId) return;
      socket.join(`voice:${roomId}`);
      socket.data.voiceRoomId = roomId;

      if (!socket.user.avatarUrl) {
        try {
          const uRes = await pool.query(
            'SELECT avatar_url FROM users WHERE id = $1',
            [userId]
          );
          socket.user.avatarUrl = uRes.rows[0]?.avatar_url || '';
        } catch (_) {
          socket.user.avatarUrl = '';
        }
      }

      if (!voiceRoomMembers.has(roomId)) {
        voiceRoomMembers.set(roomId, new Map());
      }
      voiceRoomMembers.get(roomId).set(userId, {
        userId,
        displayName: socket.user.displayName,
        avatarUrl: socket.user.avatarUrl || '',
      });

      // Send current room member list to everyone in the room for real-time user count
      io.to(`voice:${roomId}`).emit('room:members_sync', {
        roomId,
        members: Array.from(voiceRoomMembers.get(roomId).values()),
      });
      const seatState = getRoomSeatState(roomId);
      socket.emit('room:seats_sync', {
        roomId,
        seats: seatState.seats,
        closed: seatState.closed,
        muted: seatState.muted,
      });

      io.to(`voice:${roomId}`).emit('room:member_joined', {
        roomId,
        userId,
        displayName: socket.user.displayName,
        avatarUrl: socket.user.avatarUrl || '',
      });
    });

    socket.on('room:leave', (data) => {
      const roomId = String(data?.roomId || '').trim();
      if (!roomId) return;
      socket.leave(`voice:${roomId}`);
      if (socket.data.voiceRoomId === roomId) {
        socket.data.voiceRoomId = null;
      }
      const members = voiceRoomMembers.get(roomId);
      if (members) {
        members.delete(userId);
        if (members.size === 0) voiceRoomMembers.delete(roomId);
      }
      const seatState = voiceRoomSeats.get(roomId);
      if (seatState) {
        for (let i = 0; i < seatState.seats.length; i += 1) {
          if (seatState.seats[i]?.userId === userId) seatState.seats[i] = null;
        }
        if (!voiceRoomMembers.has(roomId)) voiceRoomSeats.delete(roomId);
      }
      io.to(`voice:${roomId}`).emit('room:member_left', {
        roomId,
        userId,
      });
      io.to(`voice:${roomId}`).emit('room:members_sync', {
        roomId,
        members: voiceRoomMembers.has(roomId)
            ? Array.from(voiceRoomMembers.get(roomId).values())
            : [],
      });
      handleTempRoomOwnerLeave(io, roomId, userId);
    });

    socket.on('room:message', async (data) => {
      const roomId = String(data?.roomId || '').trim();
      const content = String(data?.content || '').trim();
      if (!roomId || !content) return;
      try {
        const roomRes = await pool.query(
          'SELECT host_id, ban_text_chat FROM voice_rooms WHERE id = $1',
          [roomId]
        );
        if (roomRes.rows.length > 0) {
          const { host_id, ban_text_chat } = roomRes.rows[0];
          if (ban_text_chat && host_id !== userId) {
            return;
          }
        }
      } catch (_) {
        // Fallback if column not yet migrated
      }
      io.to(`voice:${roomId}`).emit('room:message', {
        roomId,
        senderId: userId,
        senderName: socket.user.displayName,
        content,
      });
    });

    socket.on('room:seat_update', (data) => {
      const roomId = String(data?.roomId || '').trim();
      if (!roomId) return;
      const targetId = data?.targetUserId || userId;
      const action = data?.action || 'take';
      const idx = Number(data?.seatIndex);
      const members = voiceRoomMembers.get(roomId);
      const cachedAvatar = members?.get(targetId)?.avatarUrl || '';
      const resolvedName =
        data?.targetName || data?.targetUsername || socket.user.displayName;
      const resolvedAvatar =
        cachedAvatar || (targetId === userId ? (socket.user.avatarUrl || '') : '');

      const seatState = getRoomSeatState(roomId);
      if (Number.isInteger(idx) && idx >= 0 && idx < 11) {
        if (action === 'close' || action === 'open') {
          seatState.closed[idx] = action === 'close';
          if (seatState.closed[idx]) seatState.seats[idx] = null;
        } else if (action === 'mute' || action === 'unmute') {
          seatState.muted[idx] = action === 'mute';
        } else {
          for (let i = 0; i < seatState.seats.length; i += 1) {
            if (seatState.seats[i]?.userId === targetId) {
              seatState.seats[i] = null;
            }
          }
          if (action === 'take') {
            seatState.seats[idx] = {
              userId: targetId,
              displayName: resolvedName,
              avatarUrl: resolvedAvatar,
            };
          }
        }
      }

      io.to(`voice:${roomId}`).emit('room:seat_update', {
        roomId,
        seatIndex: data?.seatIndex,
        userId: targetId,
        displayName: resolvedName,
        avatarUrl: resolvedAvatar,
        action,
      });
    });

    socket.on('room:seat_invite', (data) => {
      const roomId = String(data?.roomId || '').trim();
      const targetUserId = String(data?.targetUserId || '').trim();
      if (!roomId || !targetUserId) return;
      emitToUser(io, targetUserId, 'room:seat_invite', {
        roomId,
        seatIndex: data?.seatIndex,
        fromUserId: userId,
        fromName: socket.user.displayName,
      });
    });

    socket.on('disconnect', () => {
      const joinedRoomId = socket.data?.voiceRoomId;
      if (joinedRoomId) {
        const members = voiceRoomMembers.get(joinedRoomId);
        if (members) {
          members.delete(userId);
          if (members.size === 0) voiceRoomMembers.delete(joinedRoomId);
        }
        const seatState = voiceRoomSeats.get(joinedRoomId);
        if (seatState) {
          for (let i = 0; i < seatState.seats.length; i += 1) {
            if (seatState.seats[i]?.userId === userId) {
              seatState.seats[i] = null;
            }
          }
          if (!voiceRoomMembers.has(joinedRoomId)) {
            voiceRoomSeats.delete(joinedRoomId);
          }
        }
        io.to(`voice:${joinedRoomId}`).emit('room:member_left', {
          roomId: joinedRoomId,
          userId,
        });
        io.to(`voice:${joinedRoomId}`).emit('room:members_sync', {
          roomId: joinedRoomId,
          members: voiceRoomMembers.has(joinedRoomId)
              ? Array.from(voiceRoomMembers.get(joinedRoomId).values())
              : [],
        });
        handleTempRoomOwnerLeave(io, joinedRoomId, userId);
      }
      const sockets = onlineUsers.get(userId);
      if (sockets) {
        sockets.delete(socket.id);
        if (sockets.size === 0) {
          onlineUsers.delete(userId);
          io.emit('user:status', { userId, isOnline: false });
        }
      }
    });
  });
}

module.exports = { setupSockets, isUserOnline, emitToUser, handleTempRoomOwnerLeave };
