import { Router } from 'express';
import rateLimit from 'express-rate-limit';
import { z } from 'zod';
import { query } from '../db.js';
import { hashPassword, verifyPassword } from '../services/crypto.js';
import { signToken, requireAuth } from '../middleware/auth.js';
import { config } from '../config.js';

export const authRouter = Router();

// Pertahanan lapis pertama terhadap brute force (KNF06, Tabel 2.28).
const loginLimiter = rateLimit({
  windowMs: config.login.lockMinutes * 60 * 1000,
  limit: 20,
  standardHeaders: true,
  message: { error: 'Terlalu banyak percobaan dari alamat ini. Coba lagi nanti.' },
});

const registerSchema = z.object({
  name: z.string().min(2).max(80),
  username: z.string().regex(/^[a-z0-9_]{3,32}$/, 'Username hanya huruf kecil, angka, dan garis bawah.'),
  email: z.string().email(),
  password: z.string().min(8, 'Kata sandi minimal 8 karakter.'),
  role: z.enum(['pengguna', 'pelatih', 'admin']).default('pengguna'),
});

authRouter.post('/register', async (req, res, next) => {
  try {
    const body = registerSchema.parse(req.body);
    const dupe = await query('SELECT 1 FROM users WHERE username = $1 OR email = $2',
      [body.username, body.email]);
    if (dupe.rowCount) return res.status(409).json({ error: 'Username atau email sudah terdaftar.' });

    const passwordHash = await hashPassword(body.password);
    const { rows } = await query(
      `INSERT INTO users (name, username, email, password_hash, role)
       VALUES ($1,$2,$3,$4,$5)
       RETURNING id, name, username, email, role, bio, avatar_color`,
      [body.name, body.username, body.email, passwordHash, body.role]
    );
    res.status(201).json({ user: rows[0], token: signToken(rows[0]) });
  } catch (err) { next(err); }
});

authRouter.post('/login', loginLimiter, async (req, res, next) => {
  try {
    const { username, password } = z.object({
      username: z.string(), password: z.string(),
    }).parse(req.body);

    // Lapis kedua: kunci per akun setelah N kegagalan berturut-turut.
    const fails = await query(
      `SELECT count(*)::int AS n FROM login_attempts
       WHERE username = $1 AND success = FALSE
         AND created_at > now() - ($2 || ' minutes')::interval`,
      [username, config.login.lockMinutes]
    );
    if (fails.rows[0].n >= config.login.maxAttempts) {
      return res.status(429).json({
        error: `Akun dikunci sementara selama ${config.login.lockMinutes} menit setelah ${config.login.maxAttempts} percobaan gagal.`,
      });
    }

    const { rows } = await query('SELECT * FROM users WHERE username = $1', [username]);
    const user = rows[0];
    const ok = user && (await verifyPassword(user.password_hash, password));

    await query('INSERT INTO login_attempts (username, ip, success) VALUES ($1,$2,$3)',
      [username, req.ip, Boolean(ok)]);

    // Pesan galat sengaja disamakan agar tidak membocorkan username mana yang ada.
    if (!ok) return res.status(401).json({ error: 'Username atau kata sandi salah.' });
    if (user.suspended) return res.status(403).json({ error: 'Akun sedang ditangguhkan admin.' });

    const { password_hash, ...safe } = user;
    res.json({ user: safe, token: signToken(user) });
  } catch (err) { next(err); }
});

authRouter.get('/me', requireAuth, (req, res) => res.json({ user: req.user }));
