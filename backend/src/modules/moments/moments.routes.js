const express = require('express');
const fs = require('fs');
const path = require('path');
const { pool } = require('../../config/db');
const { requireAuth } = require('../../middleware/auth');

const router = express.Router();

let momentsTablesReady = false;
async function ensureMomentsTables() {
  if (momentsTablesReady) return;
  await pool.query(`
    CREATE TABLE IF NOT EXISTS moments (
      id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
      user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
      content TEXT NOT NULL DEFAULT '',
      image_url TEXT NOT NULL DEFAULT '',
      media_type TEXT NOT NULL DEFAULT 'image',
      music_title TEXT NOT NULL DEFAULT '',
      music_artist TEXT NOT NULL DEFAULT '',
      music_url TEXT NOT NULL DEFAULT '',
      created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
    );
  `);
  await pool.query(`
    ALTER TABLE moments ADD COLUMN IF NOT EXISTS media_type TEXT NOT NULL DEFAULT 'image';
    ALTER TABLE moments ADD COLUMN IF NOT EXISTS music_title TEXT NOT NULL DEFAULT '';
    ALTER TABLE moments ADD COLUMN IF NOT EXISTS music_artist TEXT NOT NULL DEFAULT '';
    ALTER TABLE moments ADD COLUMN IF NOT EXISTS music_url TEXT NOT NULL DEFAULT '';
  `);
  await pool.query(`
    CREATE TABLE IF NOT EXISTS moment_likes (
      moment_id UUID NOT NULL REFERENCES moments(id) ON DELETE CASCADE,
      user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
      created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
      PRIMARY KEY (moment_id, user_id)
    );
  `);
  await pool.query(`
    CREATE TABLE IF NOT EXISTS moment_comments (
      id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
      moment_id UUID NOT NULL REFERENCES moments(id) ON DELETE CASCADE,
      user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
      content TEXT NOT NULL,
      created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
    );
  `);
  momentsTablesReady = true;
}

const UUID_RE = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

async function resolveTargetUserId(rawUserId) {
  const cleaned = String(rawUserId || '').trim();
  if (!cleaned) return null;
  if (UUID_RE.test(cleaned)) {
    const r = await pool.query('SELECT id FROM users WHERE id = $1', [cleaned]);
    return r.rows[0]?.id || null;
  }
  const r = await pool.query('SELECT id FROM users WHERE public_id = $1', [cleaned]);
  return r.rows[0]?.id || null;
}

async function fetchMomentWithDetails(momentId, viewerId) {
  const res = await pool.query(
    `SELECT m.id, m.user_id, m.content, m.image_url, m.media_type,
            m.music_title, m.music_artist, m.music_url, m.created_at,
            u.display_name AS author_name,
            u.public_id AS author_public_id,
            u.avatar_id AS author_avatar_id,
            u.avatar_url AS author_avatar_url,
            (SELECT COUNT(*)::int FROM moment_likes ml WHERE ml.moment_id = m.id) AS like_count,
            EXISTS(SELECT 1 FROM moment_likes ml WHERE ml.moment_id = m.id AND ml.user_id = $2) AS liked_by_me,
            (SELECT COUNT(*)::int FROM moment_comments mc WHERE mc.moment_id = m.id) AS comment_count
     FROM moments m
     JOIN users u ON u.id = m.user_id
     WHERE m.id = $1`,
    [momentId, viewerId]
  );
  if (res.rows.length === 0) return null;
  const row = res.rows[0];
  const commentsRes = await pool.query(
    `SELECT mc.id, mc.moment_id, mc.user_id, mc.content, mc.created_at,
            u.display_name AS author_name,
            u.avatar_id AS author_avatar_id,
            u.avatar_url AS author_avatar_url
     FROM moment_comments mc
     JOIN users u ON u.id = mc.user_id
     WHERE mc.moment_id = $1
     ORDER BY mc.created_at ASC`,
    [momentId]
  );

  return {
    id: row.id,
    userId: row.user_id,
    authorName: row.author_name,
    authorPublicId: row.author_public_id,
    authorAvatarId: row.author_avatar_id,
    authorAvatarUrl: row.author_avatar_url || '',
    content: row.content || '',
    imageUrl: row.image_url || '',
    mediaType: row.media_type || 'image',
    musicTitle: row.music_title || '',
    musicArtist: row.music_artist || '',
    musicUrl: row.music_url || '',
    createdAt: row.created_at,
    likeCount: row.like_count || 0,
    likedByMe: Boolean(row.liked_by_me),
    commentCount: row.comment_count || 0,
    comments: commentsRes.rows.map((c) => ({
      id: c.id,
      userId: c.user_id,
      authorName: c.author_name,
      authorAvatarId: c.author_avatar_id,
      authorAvatarUrl: c.author_avatar_url || '',
      content: c.content,
      createdAt: c.created_at,
    })),
  };
}

// GET /api/moments/user/:userId — fetch moments for a user (newest first)
router.get('/user/:userId', requireAuth, async (req, res) => {
  try {
    await ensureMomentsTables();
    const targetUserId = await resolveTargetUserId(req.params.userId);
    if (!targetUserId) {
      return res.status(200).json({ moments: [] });
    }

    const momentsRes = await pool.query(
      `SELECT m.id, m.user_id, m.content, m.image_url, m.media_type,
              m.music_title, m.music_artist, m.music_url, m.created_at,
              u.display_name AS author_name,
              u.public_id AS author_public_id,
              u.avatar_id AS author_avatar_id,
              u.avatar_url AS author_avatar_url,
              (SELECT COUNT(*)::int FROM moment_likes ml WHERE ml.moment_id = m.id) AS like_count,
              EXISTS(SELECT 1 FROM moment_likes ml WHERE ml.moment_id = m.id AND ml.user_id = $2) AS liked_by_me,
              (SELECT COUNT(*)::int FROM moment_comments mc WHERE mc.moment_id = m.id) AS comment_count
       FROM moments m
       JOIN users u ON u.id = m.user_id
       WHERE m.user_id = $1
       ORDER BY m.created_at DESC`,
      [targetUserId, req.user.id]
    );

    const momentIds = momentsRes.rows.map((r) => r.id);
    const commentsByMoment = new Map();
    if (momentIds.length > 0) {
      const commentsRes = await pool.query(
        `SELECT mc.id, mc.moment_id, mc.user_id, mc.content, mc.created_at,
                u.display_name AS author_name,
                u.avatar_id AS author_avatar_id,
                u.avatar_url AS author_avatar_url
         FROM moment_comments mc
         JOIN users u ON u.id = mc.user_id
         WHERE mc.moment_id = ANY($1::uuid[])
         ORDER BY mc.created_at ASC`,
        [momentIds]
      );
      for (const c of commentsRes.rows) {
        if (!commentsByMoment.has(c.moment_id)) {
          commentsByMoment.set(c.moment_id, []);
        }
        commentsByMoment.get(c.moment_id).push({
          id: c.id,
          userId: c.user_id,
          authorName: c.author_name,
          authorAvatarId: c.author_avatar_id,
          authorAvatarUrl: c.author_avatar_url || '',
          content: c.content,
          createdAt: c.created_at,
        });
      }
    }

    const moments = momentsRes.rows.map((row) => ({
      id: row.id,
      userId: row.user_id,
      authorName: row.author_name,
      authorPublicId: row.author_public_id,
      authorAvatarId: row.author_avatar_id,
      authorAvatarUrl: row.author_avatar_url || '',
      content: row.content || '',
      imageUrl: row.image_url || '',
      mediaType: row.media_type || 'image',
      musicTitle: row.music_title || '',
      musicArtist: row.music_artist || '',
      musicUrl: row.music_url || '',
      createdAt: row.created_at,
      likeCount: row.like_count || 0,
      likedByMe: Boolean(row.liked_by_me),
      commentCount: row.comment_count || 0,
      comments: commentsByMoment.get(row.id) || [],
    }));

    return res.status(200).json({ moments });
  } catch (error) {
    console.error('Fetch moments error:', error);
    return res.status(500).json({ error: 'Failed to load moments' });
  }
});

// GET /api/moments/youtube-search?q=... — search YouTube tracks or resolve a YouTube link
router.get('/youtube-search', requireAuth, async (req, res) => {
  try {
    const q = String(req.query.q || '').trim();
    if (!q) {
      return res.status(200).json({ results: [] });
    }

    const ytIdMatch = q.match(
      /(?:youtu\.be\/|youtube\.com\/(?:watch\?v=|shorts\/|embed\/))([A-Za-z0-9_-]{11})/
    );
    if (ytIdMatch || /^[A-Za-z0-9_-]{11}$/.test(q)) {
      const videoId = ytIdMatch ? ytIdMatch[1] : q;
      const oembedRes = await fetch(
        `https://www.youtube.com/oembed?url=https://www.youtube.com/watch?v=${videoId}&format=json`
      );
      if (oembedRes.ok) {
        const info = await oembedRes.json();
        return res.status(200).json({
          results: [
            {
              videoId,
              title: info.title || 'YouTube Track',
              channel: info.author_name || 'YouTube',
              thumbnailUrl:
                info.thumbnail_url || `https://i.ytimg.com/vi/${videoId}/hqdefault.jpg`,
              url: `https://www.youtube.com/watch?v=${videoId}`,
            },
          ],
        });
      }
    }

    const searchUrl = `https://www.youtube.com/results?search_query=${encodeURIComponent(q)}`;
    const htmlRes = await fetch(searchUrl, {
      headers: {
        'User-Agent':
          'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36',
        'Accept-Language': 'en-US,en;q=0.9',
      },
    });
    const html = await htmlRes.text();
    const match = html.match(/var ytInitialData = (\{.*?\});<\/script>/);
    const results = [];
    if (match) {
      const data = JSON.parse(match[1]);
      const sections =
        data?.contents?.twoColumnSearchResultsRenderer?.primaryContents
          ?.sectionListRenderer?.contents || [];
      for (const sec of sections) {
        const items = sec?.itemSectionRenderer?.contents || [];
        for (const item of items) {
          const v = item?.videoRenderer;
          if (!v?.videoId) continue;
          const title = v.title?.runs?.map((r) => r.text).join('') || 'YouTube Track';
          const channel =
            v.ownerText?.runs?.map((r) => r.text).join('') ||
            v.longBylineText?.runs?.map((r) => r.text).join('') ||
            'YouTube';
          const thumbs = v.thumbnail?.thumbnails || [];
          const thumbnailUrl =
            thumbs[thumbs.length - 1]?.url ||
            `https://i.ytimg.com/vi/${v.videoId}/hqdefault.jpg`;
          results.push({
            videoId: v.videoId,
            title,
            channel,
            thumbnailUrl,
            url: `https://www.youtube.com/watch?v=${v.videoId}`,
          });
          if (results.length >= 12) break;
        }
        if (results.length >= 12) break;
      }
    }

    return res.status(200).json({ results });
  } catch (error) {
    console.error('YouTube search error:', error);
    return res.status(200).json({ results: [] });
  }
});

// POST /api/moments — create a new moment (text, image/video, and optional music)
router.post('/', requireAuth, async (req, res) => {
  try {
    await ensureMomentsTables();
    const content = String(req.body?.content || '').trim();
    const rawBase64 = String(req.body?.imageBase64 || '').trim();
    const mimeType = String(req.body?.mimeType || 'image/jpeg').toLowerCase();
    const mediaType = mimeType.startsWith('video/') || req.body?.mediaType === 'video'
      ? 'video'
      : 'image';
    const musicTitle = String(req.body?.musicTitle || '').trim().slice(0, 160);
    const musicArtist = String(req.body?.musicArtist || '').trim().slice(0, 120);
    const musicUrl = String(req.body?.musicUrl || '').trim().slice(0, 300);

    if (!content && !rawBase64) {
      return res.status(400).json({ error: 'Please write something or attach media' });
    }

    let imageUrl = '';
    if (rawBase64) {
      const cleanBase64 = rawBase64.replace(/^data:(image|video)\/[\w.+-]+;base64,/, '');
      const buffer = Buffer.from(cleanBase64, 'base64');
      const maxBytes = mediaType === 'video' ? 15 * 1024 * 1024 : 5 * 1024 * 1024;
      if (buffer.length === 0 || buffer.length > maxBytes) {
        return res.status(400).json({
          error: mediaType === 'video' ? 'Video must be under 15 MB' : 'Image must be under 5 MB',
        });
      }
      let ext = mediaType === 'video' ? 'mp4' : 'jpg';
      if (mimeType.includes('png')) ext = 'png';
      else if (mimeType.includes('webp')) ext = 'webp';
      else if (mimeType.includes('quicktime') || mimeType.includes('mov')) ext = 'mov';
      else if (mimeType.includes('webm')) ext = 'webm';

      const dir = path.join(__dirname, '..', '..', '..', 'uploads', 'moments');
      fs.mkdirSync(dir, { recursive: true });
      const filename = `${req.user.id}_${Date.now()}.${ext}`;
      fs.writeFileSync(path.join(dir, filename), buffer);
      imageUrl = `/uploads/moments/${filename}`;
    }

    const inserted = await pool.query(
      `INSERT INTO moments (user_id, content, image_url, media_type, music_title, music_artist, music_url)
       VALUES ($1, $2, $3, $4, $5, $6, $7)
       RETURNING id`,
      [req.user.id, content, imageUrl, mediaType, musicTitle, musicArtist, musicUrl]
    );

    const moment = await fetchMomentWithDetails(inserted.rows[0].id, req.user.id);
    return res.status(201).json({ moment });
  } catch (error) {
    console.error('Create moment error:', error);
    return res.status(500).json({ error: 'Failed to post moment' });
  }
});

// DELETE /api/moments/:momentId — delete own moment
router.delete('/:momentId', requireAuth, async (req, res) => {
  try {
    await ensureMomentsTables();
    const { momentId } = req.params;
    const found = await pool.query('SELECT user_id, image_url FROM moments WHERE id = $1', [momentId]);
    if (found.rows.length === 0) {
      return res.status(404).json({ error: 'Moment not found' });
    }
    if (found.rows[0].user_id !== req.user.id) {
      return res.status(403).json({ error: 'Only the author can delete this moment' });
    }

    await pool.query('DELETE FROM moments WHERE id = $1', [momentId]);

    const imgUrl = found.rows[0].image_url || '';
    if (imgUrl.startsWith('/uploads/moments/')) {
      const filePath = path.join(__dirname, '..', '..', '..', imgUrl.replace(/^\//, ''));
      if (fs.existsSync(filePath)) {
        try {
          fs.unlinkSync(filePath);
        } catch (_) {}
      }
    }

    return res.status(200).json({ ok: true });
  } catch (error) {
    console.error('Delete moment error:', error);
    return res.status(500).json({ error: 'Failed to delete moment' });
  }
});

// POST /api/moments/:momentId/like — toggle like (any user)
router.post('/:momentId/like', requireAuth, async (req, res) => {
  try {
    await ensureMomentsTables();
    const { momentId } = req.params;
    const exists = await pool.query('SELECT id FROM moments WHERE id = $1', [momentId]);
    if (exists.rows.length === 0) {
      return res.status(404).json({ error: 'Moment not found' });
    }

    const already = await pool.query(
      'SELECT 1 FROM moment_likes WHERE moment_id = $1 AND user_id = $2',
      [momentId, req.user.id]
    );
    let liked = false;
    if (already.rows.length > 0) {
      await pool.query(
        'DELETE FROM moment_likes WHERE moment_id = $1 AND user_id = $2',
        [momentId, req.user.id]
      );
      liked = false;
    } else {
      await pool.query(
        'INSERT INTO moment_likes (moment_id, user_id) VALUES ($1, $2) ON CONFLICT DO NOTHING',
        [momentId, req.user.id]
      );
      liked = true;
    }

    const countRes = await pool.query(
      'SELECT COUNT(*)::int AS cnt FROM moment_likes WHERE moment_id = $1',
      [momentId]
    );
    return res.status(200).json({
      liked,
      likeCount: countRes.rows[0]?.cnt || 0,
    });
  } catch (error) {
    console.error('Like moment error:', error);
    return res.status(500).json({ error: 'Failed to update like' });
  }
});

// POST /api/moments/:momentId/comments — add a comment (any user)
router.post('/:momentId/comments', requireAuth, async (req, res) => {
  try {
    await ensureMomentsTables();
    const { momentId } = req.params;
    const content = String(req.body?.content || '').trim();
    if (!content) {
      return res.status(400).json({ error: 'Comment cannot be empty' });
    }

    const exists = await pool.query('SELECT id FROM moments WHERE id = $1', [momentId]);
    if (exists.rows.length === 0) {
      return res.status(404).json({ error: 'Moment not found' });
    }

    const inserted = await pool.query(
      `INSERT INTO moment_comments (moment_id, user_id, content)
       VALUES ($1, $2, $3)
       RETURNING id, user_id, content, created_at`,
      [momentId, req.user.id, content]
    );
    const userRes = await pool.query(
      'SELECT display_name, avatar_id, avatar_url FROM users WHERE id = $1',
      [req.user.id]
    );
    const countRes = await pool.query(
      'SELECT COUNT(*)::int AS cnt FROM moment_comments WHERE moment_id = $1',
      [momentId]
    );

    const u = userRes.rows[0] || {};
    const c = inserted.rows[0];
    return res.status(201).json({
      comment: {
        id: c.id,
        userId: c.user_id,
        authorName: u.display_name || 'Player',
        authorAvatarId: u.avatar_id || 'avatar_1',
        authorAvatarUrl: u.avatar_url || '',
        content: c.content,
        createdAt: c.created_at,
      },
      commentCount: countRes.rows[0]?.cnt || 1,
    });
  } catch (error) {
    console.error('Add moment comment error:', error);
    return res.status(500).json({ error: 'Failed to post comment' });
  }
});

module.exports = { momentsRouter: router };
