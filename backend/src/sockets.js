import { Server } from 'socket.io';
import { verifySocketToken } from './middleware/auth.js';
import { query } from './db.js';
import { findOrCreateThread, persistMessage } from './routes/messages.js';

/**
 * KF05 — pengiriman pesan real-time.
 *
 * Socket.io dipakai alih-alih polling agar pesan sampai tanpa jeda dan
 * tanpa membebani server dengan permintaan berulang. Namespace terpisah
 * dari Tracking API menjaga lonjakan trafik GPS tidak mengganggu chat,
 * sesuai pemisahan layanan pada Bagian 3.2 dokumen.
 */
export function attachSockets(httpServer) {
  const io = new Server(httpServer, {
    cors: { origin: '*' },
    pingInterval: 20000,
    pingTimeout: 25000,
  });

  io.use((socket, next) => {
    const payload = verifySocketToken(socket.handshake.auth?.token);
    if (!payload) return next(new Error('Token tidak valid.'));
    socket.userId = payload.sub;
    next();
  });

  io.on('connection', (socket) => {
    socket.join(`user:${socket.userId}`);

    socket.on('thread:join', async (threadId, ack) => {
      const member = await query(
        'SELECT 1 FROM threads WHERE id = $1 AND $2 IN (user_a, user_b)',
        [threadId, socket.userId]);
      if (!member.rowCount) return ack?.({ error: 'Bukan anggota percakapan ini.' });
      socket.join(`thread:${threadId}`);
      ack?.({ ok: true });
    });

    socket.on('message:send', async ({ toUserId, threadId, text }, ack) => {
      try {
        if (!text?.trim()) return ack?.({ error: 'Pesan kosong.' });
        if (text.length > 500) return ack?.({ error: 'Pesan melebihi 500 karakter.' });

        let tid = threadId;
        let receiver = toUserId;

        if (!tid) {
          tid = await findOrCreateThread(socket.userId, toUserId);
        } else {
          const t = await query('SELECT user_a, user_b FROM threads WHERE id = $1', [tid]);
          if (!t.rowCount) return ack?.({ error: 'Percakapan tidak ditemukan.' });
          const { user_a, user_b } = t.rows[0];
          if (![user_a, user_b].includes(socket.userId)) {
            return ack?.({ error: 'Bukan anggota percakapan ini.' });
          }
          receiver = user_a === socket.userId ? user_b : user_a;
        }

        const saved = await persistMessage({
          threadId: tid, senderId: socket.userId, receiverId: receiver, text: text.trim(),
        });

        io.to(`thread:${tid}`).emit('message:new', saved);
        io.to(`user:${receiver}`).emit('message:notify', saved);
        ack?.({ ok: true, message: saved });
      } catch (err) {
        ack?.({ error: 'Pesan gagal dikirim.' });
      }
    });

    socket.on('typing', ({ threadId, typing }) => {
      socket.to(`thread:${threadId}`).emit('typing', { userId: socket.userId, typing });
    });
  });

  return io;
}
