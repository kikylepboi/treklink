import { Router } from 'express';
import { z } from 'zod';
import { query } from '../db.js';
import { requireAuth } from '../middleware/auth.js';
import { encryptMessage, decryptMessage } from '../services/crypto.js';

export const messageRouter = Router();
messageRouter.use(requireAuth);

/** threads.user_a selalu UUID terkecil, jadi pasangan percakapan unik. */
export async function findOrCreateThread(a, b) {
  const [lo, hi] = a < b ? [a, b] : [b, a];
  const { rows } = await query(
    `INSERT INTO threads (user_a, user_b) VALUES ($1,$2)
     ON CONFLICT (user_a, user_b) DO UPDATE SET user_a = EXCLUDED.user_a
     RETURNING id`, [lo, hi]);
  return rows[0].id;
}

messageRouter.get('/threads', async (req, res, next) => {
  try {
    const { rows } = await query(
      `SELECT t.id AS thread_id,
              u.id AS other_id, u.name, u.username, u.avatar_color, u.role,
              m.text_cipher, m.text_iv, m.text_tag,
              m.sender_id AS last_sender, m.created_at AS last_at,
              (SELECT count(*)::int FROM messages x
               WHERE x.thread_id = t.id AND x.receiver_id = $1 AND x.read_at IS NULL) AS unread
       FROM threads t
       JOIN users u ON u.id = CASE WHEN t.user_a = $1 THEN t.user_b ELSE t.user_a END
       LEFT JOIN LATERAL (
         SELECT * FROM messages WHERE thread_id = t.id ORDER BY created_at DESC LIMIT 1
       ) m ON TRUE
       WHERE $1 IN (t.user_a, t.user_b) AND u.suspended = FALSE
       ORDER BY m.created_at DESC NULLS LAST`, [req.user.id]);

    res.json({
      threads: rows.map(({ text_cipher, text_iv, text_tag, ...r }) => ({
        ...r,
        last_message: text_cipher ? decryptMessage(text_cipher, text_iv, text_tag) : null,
      })),
    });
  } catch (err) { next(err); }
});

messageRouter.get('/threads/:id/messages', async (req, res, next) => {
  try {
    const member = await query(
      'SELECT 1 FROM threads WHERE id = $1 AND $2 IN (user_a, user_b)',
      [req.params.id, req.user.id]);
    if (!member.rowCount) return res.status(403).json({ error: 'Kamu bukan anggota percakapan ini.' });

    const { rows } = await query(
      'SELECT * FROM messages WHERE thread_id = $1 ORDER BY created_at LIMIT 200',
      [req.params.id]);
    await query(
      'UPDATE messages SET read_at = now() WHERE thread_id = $1 AND receiver_id = $2 AND read_at IS NULL',
      [req.params.id, req.user.id]);

    res.json({
      messages: rows.map((m) => ({
        id: m.id, senderId: m.sender_id, createdAt: m.created_at,
        text: decryptMessage(m.text_cipher, m.text_iv, m.text_tag),
      })),
    });
  } catch (err) { next(err); }
});

/** Pengiriman lewat REST. Jalur utama tetap WebSocket (lihat sockets.js). */
messageRouter.post('/threads', async (req, res, next) => {
  try {
    const { userId } = z.object({ userId: z.string().uuid() }).parse(req.body);
    const threadId = await findOrCreateThread(req.user.id, userId);
    res.status(201).json({ threadId });
  } catch (err) { next(err); }
});

export async function persistMessage({ threadId, senderId, receiverId, text }) {
  const { cipherText, iv, tag } = encryptMessage(text);
  const { rows } = await query(
    `INSERT INTO messages (thread_id, sender_id, receiver_id, text_cipher, text_iv, text_tag)
     VALUES ($1,$2,$3,$4,$5,$6) RETURNING id, created_at`,
    [threadId, senderId, receiverId, cipherText, iv, tag]);
  return { id: rows[0].id, createdAt: rows[0].created_at, threadId, senderId, text };
}
