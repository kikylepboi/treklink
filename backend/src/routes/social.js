import { Router } from 'express';
import { z } from 'zod';
import { query } from '../db.js';
import { requireAuth } from '../middleware/auth.js';

export const socialRouter = Router();
socialRouter.use(requireAuth);

/** KF03 — hanya aktivitas tervalidasi yang boleh dibagikan. */
socialRouter.post('/posts', async (req, res, next) => {
  try {
    const body = z.object({
      activityId: z.string().uuid(),
      contentText: z.string().max(280).default(''),
      mapSnapshotUrl: z.string().url().optional(),
    }).parse(req.body);

    const act = await query(
      'SELECT id, is_valid, invalid_reason FROM activities WHERE id = $1 AND user_id = $2',
      [body.activityId, req.user.id]
    );
    if (!act.rowCount) return res.status(404).json({ error: 'Aktivitas tidak ditemukan.' });
    if (!act.rows[0].is_valid) {
      return res.status(422).json({
        error: 'Aktivitas ini gagal validasi dan tidak dapat dibagikan.',
        reason: act.rows[0].invalid_reason,
      });
    }

    const { rows } = await query(
      `INSERT INTO posts (user_id, activity_id, content_text, map_snapshot_url)
       VALUES ($1,$2,$3,$4) RETURNING id, created_at`,
      [req.user.id, body.activityId, body.contentText, body.mapSnapshotUrl ?? null]
    );
    res.status(201).json({ post: rows[0] });
  } catch (err) {
    if (err.code === '23505') {
      return res.status(409).json({ error: 'Aktivitas ini sudah pernah dibagikan.' });
    }
    next(err);
  }
});

/** KF04 — feed dari pengguna yang diikuti, ditambah postingan sendiri. */
socialRouter.get('/feed', async (req, res, next) => {
  try {
    const limit = Math.min(Number(req.query.limit ?? 20), 50);
    const before = req.query.before ?? null;
    const scope = req.query.scope === 'mine' ? 'mine' : 'following';

    const { rows } = await query(
      `SELECT f.*,
              EXISTS (SELECT 1 FROM likes l
                      WHERE l.post_id = f.post_id AND l.user_id = $1) AS liked_by_me
       FROM v_feed f
       WHERE CASE
               WHEN $4 = 'mine' THEN f.user_id = $1
               ELSE f.user_id = $1
                    OR f.user_id IN (SELECT following_id FROM follows
                                     WHERE follower_id = $1)
             END
         AND ($2::timestamptz IS NULL OR f.created_at < $2::timestamptz)
       ORDER BY f.created_at DESC
       LIMIT $3`,
      [req.user.id, before, limit, scope]
    );
    res.json({ posts: rows, nextCursor: rows.at(-1)?.created_at ?? null });
  } catch (err) { next(err); }
});

socialRouter.post('/posts/:id/like', async (req, res, next) => {
  try {
    const { rowCount } = await query(
      'INSERT INTO likes (post_id, user_id) VALUES ($1,$2) ON CONFLICT DO NOTHING',
      [req.params.id, req.user.id]
    );
    res.json({ liked: true, changed: rowCount > 0 });
  } catch (err) { next(err); }
});

socialRouter.delete('/posts/:id/like', async (req, res, next) => {
  try {
    await query('DELETE FROM likes WHERE post_id = $1 AND user_id = $2',
      [req.params.id, req.user.id]);
    res.json({ liked: false });
  } catch (err) { next(err); }
});

socialRouter.get('/posts/:id/comments', async (req, res, next) => {
  try {
    const { rows } = await query(
      `SELECT c.id, c.text, c.created_at,
              u.id AS user_id, u.name, u.username, u.avatar_color, u.role
       FROM comments c JOIN users u ON u.id = c.user_id
       WHERE c.post_id = $1 AND c.deleted_at IS NULL
       ORDER BY c.created_at`, [req.params.id]);
    res.json({ comments: rows });
  } catch (err) { next(err); }
});

socialRouter.post('/posts/:id/comments', async (req, res, next) => {
  try {
    const { text } = z.object({ text: z.string().min(1).max(240) }).parse(req.body);
    const { rows } = await query(
      `INSERT INTO comments (post_id, user_id, text) VALUES ($1,$2,$3)
       RETURNING id, text, created_at`,
      [req.params.id, req.user.id, text]
    );
    res.status(201).json({ comment: { ...rows[0], user_id: req.user.id, name: req.user.name } });
  } catch (err) { next(err); }
});

socialRouter.post('/users/:id/follow', async (req, res, next) => {
  try {
    if (req.params.id === req.user.id) {
      return res.status(400).json({ error: 'Tidak bisa mengikuti diri sendiri.' });
    }
    await query(
      'INSERT INTO follows (follower_id, following_id) VALUES ($1,$2) ON CONFLICT DO NOTHING',
      [req.user.id, req.params.id]);
    res.json({ following: true });
  } catch (err) { next(err); }
});

socialRouter.delete('/users/:id/follow', async (req, res, next) => {
  try {
    await query('DELETE FROM follows WHERE follower_id = $1 AND following_id = $2',
      [req.user.id, req.params.id]);
    res.json({ following: false });
  } catch (err) { next(err); }
});

socialRouter.get('/users/:id/profile', async (req, res, next) => {
  try {
    const { rows } = await query(
      `SELECT u.id, u.name, u.username, u.role, u.bio, u.avatar_color, u.created_at,
              (SELECT count(*)::int FROM follows WHERE following_id = u.id) AS followers,
              (SELECT count(*)::int FROM follows WHERE follower_id  = u.id) AS following,
              (SELECT count(*)::int FROM activities WHERE user_id = u.id)   AS activities,
              EXISTS (SELECT 1 FROM follows
                      WHERE follower_id = $2 AND following_id = u.id)       AS followed_by_me
       FROM users u WHERE u.id = $1 AND u.suspended = FALSE`,
      [req.params.id, req.user.id]);
    if (!rows.length) return res.status(404).json({ error: 'Pengguna tidak ditemukan.' });
    res.json({ profile: rows[0] });
  } catch (err) { next(err); }
});
