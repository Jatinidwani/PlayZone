const express = require('express');
const bcrypt = require('bcryptjs');
const jwt = require('jsonwebtoken');
const { pool } = require('../../config/db');

const router = express.Router();

async function generateUniquePublicId() {
  for (let i = 0; i < 15; i += 1) {
    const candidate = String(Math.floor(10000000 + Math.random() * 90000000));
    const check = await pool.query('SELECT 1 FROM users WHERE public_id = $1', [candidate]);
    if (check.rows.length === 0) return candidate;
  }
  return String(Math.floor(10000000 + Math.random() * 90000000));
}

function signToken(user) {
  return jwt.sign(
    {
      sub: user.id,
      displayName: user.display_name || 'Player',
      publicId: user.public_id || '',
    },
    process.env.JWT_SECRET,
    { expiresIn: '30d' }
  );
}

function formatUserRow(row, titles = []) {
  return {
    id: row.id,
    publicId: row.public_id,
    email: row.email,
    displayName: row.display_name,
    avatarId: row.avatar_id,
    avatarUrl: row.avatar_url || '',
    signature: row.signature || '',
    gender: row.gender || '',
    birthday: row.birthday || '',
    region: row.region || '🇮🇳 India',
    xp: row.xp,
    level: row.level,
    coins: row.coins ?? 2500,
    charm: row.charm ?? 0,
    squadName: row.squad_name,
    allowFriendRequests: row.allow_friend_requests,
    friendsOnlyInvites: row.friends_only_invites,
    showOnlineStatus: row.show_online_status,
    titles,
  };
}

// POST /api/auth/signup
router.post('/signup', async (req, res) => {
  try {
    const displayName = String(req.body.displayName || req.body.username || '').trim();
    const email = String(req.body.email || '').trim().toLowerCase();
    const password = String(req.body.password || '');
    const avatarId = String(req.body.avatarId || 'avatar_1').trim();

    if (displayName.length < 2 || !email.includes('@') || password.length < 6) {
      return res.status(400).json({
        error: 'Provide a valid name (2+ chars), email, and password (6+ chars).',
      });
    }

    const existing = await pool.query(
      'SELECT id FROM users WHERE email = $1',
      [email]
    );
    if (existing.rows.length > 0) {
      return res.status(409).json({ error: 'Email already exists.' });
    }

    const passwordHash = await bcrypt.hash(password, 10);
    const publicId = await generateUniquePublicId();
    const internalUsername = `u_${publicId}`;

    const result = await pool.query(
      `INSERT INTO users (public_id, username, email, password_hash, display_name, avatar_id)
       VALUES ($1, $2, $3, $4, $5, $6)
       RETURNING *`,
      [publicId, internalUsername, email, passwordHash, displayName, avatarId]
    );

    const user = result.rows[0];
    const token = signToken(user);

    return res.status(201).json({
      token,
      user: formatUserRow(user, []),
    });
  } catch (error) {
    console.error('Signup error:', error);
    return res.status(500).json({ error: 'Failed to create account' });
  }
});

// POST /api/auth/login
router.post('/login', async (req, res) => {
  try {
    const email = String(req.body.email || '').trim().toLowerCase();
    const password = String(req.body.password || '');

    if (!email || !password) {
      return res.status(400).json({ error: 'Email and password are required.' });
    }

    const result = await pool.query('SELECT * FROM users WHERE email = $1', [email]);
    if (result.rows.length === 0) {
      return res.status(401).json({ error: 'Invalid email or password.' });
    }

    const user = result.rows[0];
    const isMatch = await bcrypt.compare(password, user.password_hash);
    if (!isMatch) {
      return res.status(401).json({ error: 'Invalid email or password.' });
    }

    const titlesResult = await pool.query(
      'SELECT id, label, icon_key, color_hex, source FROM user_titles WHERE user_id = $1 ORDER BY awarded_at DESC',
      [user.id]
    );

    const token = signToken(user);
    return res.status(200).json({
      token,
      user: formatUserRow(user, titlesResult.rows),
    });
  } catch (error) {
    console.error('Login error:', error);
    return res.status(500).json({ error: 'Failed to log in' });
  }
});

module.exports = { authRouter: router, formatUserRow };
