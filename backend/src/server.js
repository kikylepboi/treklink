import http from 'node:http';
import express from 'express';
import helmet from 'helmet';
import cors from 'cors';
import compression from 'compression';
import rateLimit from 'express-rate-limit';
import { ZodError } from 'zod';

import { config } from './config.js';
import { pool } from './db.js';
import { attachSockets } from './sockets.js';
import { authRouter } from './routes/auth.js';
import { activityRouter } from './routes/activities.js';
import { socialRouter } from './routes/social.js';
import { messageRouter } from './routes/messages.js';
import { adminRouter } from './routes/admin.js';

const app = express();

app.set('trust proxy', 1);
app.use(helmet());
app.use(cors());
app.use(compression());
app.use(express.json({ limit: '4mb' }));   // log GPS panjang butuh ruang
app.use(rateLimit({ windowMs: 60_000, limit: 300 }));

app.get('/health', async (req, res) => {
  try {
    const { rows } = await pool.query('SELECT postgis_version() AS postgis, now() AS at');
    res.json({ status: 'ok', ...rows[0] });
  } catch {
    res.status(503).json({ status: 'database tidak terjangkau' });
  }
});

app.use('/api/auth', authRouter);
app.use('/api/activities', activityRouter);
app.use('/api/social', socialRouter);
app.use('/api/messages', messageRouter);
app.use('/api/admin', adminRouter);

app.use((req, res) => res.status(404).json({ error: 'Endpoint tidak ditemukan.' }));

app.use((err, req, res, next) => {
  if (err instanceof ZodError) {
    return res.status(400).json({
      error: 'Data yang dikirim tidak sesuai format.',
      details: err.issues.map((i) => ({ field: i.path.join('.'), message: i.message })),
    });
  }
  if (config.env !== 'production') console.error(err);
  res.status(500).json({ error: 'Terjadi kesalahan di server.' });
});

const server = http.createServer(app);
attachSockets(server);

server.listen(config.port, () => {
  console.log(`TrekLink API berjalan di http://localhost:${config.port} (${config.env})`);
});

const shutdown = async () => {
  server.close();
  await pool.end();
  process.exit(0);
};
process.on('SIGTERM', shutdown);
process.on('SIGINT', shutdown);
