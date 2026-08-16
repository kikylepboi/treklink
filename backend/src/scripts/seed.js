import { pool, query } from '../db.js';
import { hashPassword, encryptMessage } from '../services/crypto.js';
import { validateActivity, calcPace, toLineStringWKT } from '../services/validation.js';

const BANDUNG = { lat: -6.9175, lng: 107.6191 };

const rng = (seed) => { let s = seed >>> 0; return () => (s = (s * 1664525 + 1013904223) >>> 0) / 4294967296; };

/** Rute melingkar sintetis yang menyerupai jalur lari di jalan raya. */
function genRoute(seed, center, targetMeters) {
  const n = Math.max(60, Math.round(targetMeters / 12));
  const r = rng(seed), p1 = r() * 6.28, p2 = r() * 6.28, p3 = r() * 6.28;
  const shape = [];
  for (let i = 0; i <= n; i++) {
    const a = (2 * Math.PI * i) / n;
    const rad = 1 + 0.26 * Math.sin(2 * a + p1) + 0.11 * Math.sin(3 * a + p2) + 0.05 * Math.sin(5 * a + p3);
    shape.push([Math.cos(a) * rad, Math.sin(a) * rad]);
  }
  let per = 0;
  for (let i = 1; i < shape.length; i++) per += Math.hypot(shape[i][0] - shape[i - 1][0], shape[i][1] - shape[i - 1][1]);
  const scale = targetMeters / per;
  const kLat = 111320, kLng = 111320 * Math.cos((center.lat * Math.PI) / 180);
  const t0 = Date.now() - (targetMeters / 2.8) * 1000;
  return shape.map(([x, y], i) => ({
    lat: center.lat + (y * scale + (r() - 0.5) * 2.2) / kLat,
    lng: center.lng + (x * scale + (r() - 0.5) * 2.2) / kLng,
    t: t0 + i * ((targetMeters / 2.8) * 1000) / n,
  }));
}

const PEOPLE = [
  ['Alex Runner',    'alex',  'pengguna', 'Pelari rutin · Bandung',        '#5A4FCF'],
  ['Sari Lestari',   'sari',  'pengguna', 'Morning run enthusiast',        '#C08A2E'],
  ['Budi Santoso',   'budi',  'pengguna', 'Half-marathon 2025',            '#B8386A'],
  ['Dewi Rahayu',    'dewi',  'pengguna', 'Jalan sore dan angkat beban',   '#E4572E'],
  ['Coach Purba',    'coach', 'pelatih',  'Pelatih lari berlisensi',       '#2E9E5B'],
  ['Admin TrekLink', 'admin', 'admin',    'Moderasi dan keamanan sistem',  '#0B6E75'],
];

async function seed() {
  console.log('Mengosongkan tabel...');
  await query('TRUNCATE users RESTART IDENTITY CASCADE');

  const hash = await hashPassword('treklink123');
  const users = {};
  for (const [name, username, role, bio, color] of PEOPLE) {
    const { rows } = await query(
      `INSERT INTO users (name, username, email, password_hash, role, bio, avatar_color)
       VALUES ($1,$2,$3,$4,$5,$6,$7) RETURNING id`,
      [name, username, `${username}@treklink.id`, hash, role, bio, color]);
    users[username] = rows[0].id;
    console.log(`  ${username.padEnd(6)} ${role}`);
  }

  const follow = async (a, b) =>
    query('INSERT INTO follows (follower_id, following_id) VALUES ($1,$2) ON CONFLICT DO NOTHING',
      [users[a], users[b]]);
  for (const u of ['sari', 'budi', 'dewi', 'coach']) await follow('alex', u);
  for (const u of ['sari', 'budi', 'dewi']) await follow(u, 'alex');

  const HOUR = 3600000;
  const PLAN = [
    ['sari', 'lari',  8500,  2535,  7,  2, 'Morning run di Taman Kota. Pace akhirnya konsisten.'],
    ['dewi', 'jalan', 4200,  3120, 13,  4, 'Jalan sore muter komplek, santai dulu.'],
    ['budi', 'lari', 12300,  3510, 21, 26, 'Long run mingguan. Kaki remuk tapi puas.'],
    ['alex', 'gym',      0,  3300,  0, 30, 'Leg day. Squat 5x5 naik 5 kg dari minggu lalu.'],
    ['alex', 'lari',  6100,  1980, 33, 50, 'Interval 6x800. Berat tapi jalan.'],
    ['alex', 'lari',  5400,  1830, 41, 74, null],
    ['alex', 'jalan', 3200,  2400, 47, 98, null],
    ['alex', 'lari', 10200,  3300, 55,122, null],
  ];

  console.log('Menyisipkan aktivitas...');
  const posts = [];
  for (const [who, type, dist, dur, seed_, agoH, caption] of PLAN) {
    const isGym = type === 'gym';
    const pts = isGym ? null : genRoute(seed_, BANDUNG, dist);
    const v = isGym
      ? { distance: 0, rawDistance: 0, deviation: 0, reversal: 0, speedJumps: 0, isValid: true, reason: null }
      : validateActivity(pts, dur);
    const pace = isGym ? 0 : calcPace(dur, v.distance);
    const at = new Date(Date.now() - agoH * HOUR);

    // $3 selalu disertakan meski NULL. Menghilangkan placeholder untuk gym
    // menggeser penomoran parameter dan membuat PostgreSQL gagal menebak tipe.
    const { rows } = await query(
      `INSERT INTO activities
         (user_id, activity_type, gps_logs, distance_m, raw_distance_m, duration_s,
          pace_min_km, steps, deviation_pct, reversal_pct, speed_jumps,
          is_valid, invalid_reason, created_at)
       VALUES ($1,$2,
               CASE WHEN $3::text IS NULL THEN NULL ELSE ST_GeogFromText($3::text) END,
               $4,$5,$6,$7,$8,$9,$10,$11,$12,$13,$14)
       RETURNING id`,
      [users[who], type, isGym ? null : toLineStringWKT(pts),
       v.distance.toFixed(2), v.rawDistance.toFixed(2), dur, pace.toFixed(3),
       isGym ? Math.round(dur * 0.4) : Math.round(v.distance / 0.78),
       v.deviation.toFixed(2), v.reversal.toFixed(2), v.speedJumps,
       v.isValid, v.reason, at]);

    console.log(`  ${who.padEnd(6)} ${type.padEnd(5)} ${(v.distance / 1000).toFixed(2)} km  deviasi ${v.deviation.toFixed(2)}%  valid: ${v.isValid}`);

    if (caption !== null) {
      const p = await query(
        `INSERT INTO posts (user_id, activity_id, content_text, created_at)
         VALUES ($1,$2,$3,$4) RETURNING id`, [users[who], rows[0].id, caption, at]);
      posts.push(p.rows[0].id);
    }
  }

  for (const [pi, who] of [[0, 'alex'], [0, 'budi'], [0, 'dewi'], [2, 'alex'], [2, 'sari'], [1, 'budi']]) {
    await query('INSERT INTO likes (post_id, user_id) VALUES ($1,$2) ON CONFLICT DO NOTHING',
      [posts[pi], users[who]]);
  }
  for (const [pi, who, text] of [
    [0, 'budi',  'Pace-nya luar biasa!'],
    [0, 'alex',  'Besok pagi ikut lari bareng gak?'],
    [2, 'coach', 'Cadence sudah bagus. Minggu depan tambah tempo run 20 menit ya.'],
  ]) {
    await query('INSERT INTO comments (post_id, user_id, text) VALUES ($1,$2,$3)',
      [posts[pi], users[who], text]);
  }

  console.log('Menyisipkan percakapan...');
  const chats = [
    ['sari', 'alex', 'Lari pagi tadi seru banget! Besok ikut lagi yuk?'],
    ['alex', 'budi', 'Hei, lihat lari kamu pagi ini. Pace-nya luar biasa'],
    ['budi', 'alex', 'Makasih! Belakangan lagi rajin latihan'],
    ['coach','alex', 'Alex, minggu ini volume larimu naik 30%. Turunkan sedikit biar tidak overuse.'],
  ];
  for (const [from, to, text] of chats) {
    const [lo, hi] = users[from] < users[to] ? [users[from], users[to]] : [users[to], users[from]];
    const t = await query(
      `INSERT INTO threads (user_a, user_b) VALUES ($1,$2)
       ON CONFLICT (user_a, user_b) DO UPDATE SET user_a = EXCLUDED.user_a RETURNING id`, [lo, hi]);
    const { cipherText, iv, tag } = encryptMessage(text);
    await query(
      `INSERT INTO messages (thread_id, sender_id, receiver_id, text_cipher, text_iv, text_tag)
       VALUES ($1,$2,$3,$4,$5,$6)`,
      [t.rows[0].id, users[from], users[to], cipherText, iv, tag]);
  }

  console.log('\nSelesai. Semua akun memakai kata sandi: treklink123');
}

try { await seed(); } catch (e) { console.error(e); process.exitCode = 1; }
finally { await pool.end(); }
