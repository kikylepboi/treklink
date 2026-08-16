import { Router } from 'express';
import { z } from 'zod';
import { query } from '../db.js';
import { requireAuth, requireRole } from '../middleware/auth.js';

export const adminRouter = Router();
adminRouter.use(requireAuth, requireRole('admin'));

adminRouter.get('/overview', async (req, res, next) => {
  try {
    const { rows } = await query(`
      SELECT (SELECT count(*)::int FROM users)                             AS users,
             (SELECT count(*)::int FROM posts WHERE deleted_at IS NULL)    AS posts,
             (SELECT count(*)::int FROM activities WHERE NOT is_valid)     AS rejected,
             (SELECT count(*)::int FROM users WHERE suspended)             AS suspended`);
    res.json({ overview: rows[0] });
  } catch (err) { next(err); }
});

adminRouter.get('/users', async (req, res, next) => {
  try {
    const { rows } = await query(
      `SELECT u.id, u.name, u.username, u.email, u.role, u.suspended, u.created_at,
              (SELECT count(*)::int FROM activities WHERE user_id = u.id) AS activity_count
       FROM users u ORDER BY u.created_at`);
    res.json({ users: rows });
  } catch (err) { next(err); }
});

adminRouter.patch('/users/:id', async (req, res, next) => {
  try {
    const body = z.object({
      suspended: z.boolean().optional(),
      role: z.enum(['pengguna', 'pelatih', 'admin']).optional(),
    }).parse(req.body);

    if (req.params.id === req.user.id && body.suspended) {
      return res.status(400).json({ error: 'Admin tidak bisa menangguhkan akunnya sendiri.' });
    }
    const { rows } = await query(
      `UPDATE users SET suspended = coalesce($2, suspended), role = coalesce($3, role)
       WHERE id = $1 RETURNING id, name, username, role, suspended`,
      [req.params.id, body.suspended ?? null, body.role ?? null]);
    if (!rows.length) return res.status(404).json({ error: 'Pengguna tidak ditemukan.' });
    res.json({ user: rows[0] });
  } catch (err) { next(err); }
});

/** Soft delete agar jejak audit tetap ada. */
adminRouter.delete('/posts/:id', async (req, res, next) => {
  try {
    const { rowCount } = await query(
      'UPDATE posts SET deleted_at = now() WHERE id = $1 AND deleted_at IS NULL',
      [req.params.id]);
    if (!rowCount) return res.status(404).json({ error: 'Postingan tidak ditemukan.' });
    res.json({ deleted: true });
  } catch (err) { next(err); }
});

adminRouter.get('/posts', async (req, res, next) => {
  try {
    const { rows } = await query('SELECT * FROM v_feed ORDER BY created_at DESC LIMIT 100');
    res.json({ posts: rows });
  } catch (err) { next(err); }
});
