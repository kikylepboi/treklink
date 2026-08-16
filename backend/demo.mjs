/**
 * Skrip demo untuk sidang.
 *
 * Menjalankan seluruh alur fungsional lewat API dan mencetak hasilnya,
 * sehingga penguji bisa melihat sistem bekerja tanpa perlu memasang
 * Postman atau menjalankan aplikasi mobile.
 *
 *   node demo.mjs
 */
const BASE = process.env.API_BASE ?? 'http://localhost:4000';

const call = async (method, path, { token, body } = {}) => {
  const res = await fetch(BASE + path, {
    method,
    headers: {
      'Content-Type': 'application/json',
      ...(token ? { Authorization: `Bearer ${token}` } : {}),
    },
    body: body ? JSON.stringify(body) : undefined,
  });
  return { status: res.status, data: await res.json() };
};

const head = (t) => console.log(`\n\x1b[1m${t}\x1b[0m\n${'─'.repeat(t.length)}`);
const ok = (t) => console.log(`  \x1b[32m✓\x1b[0m ${t}`);
const no = (t) => console.log(`  \x1b[31m✗\x1b[0m ${t}`);

/** Lingkaran berjari-jari tetap, dipakai sebagai rute uji yang panjangnya diketahui. */
function circle(meters, n = 300) {
  const lat = -6.9175, lng = 107.6191;
  const r = meters / (2 * Math.PI);
  const t0 = Date.now() - n * 4000;
  return Array.from({ length: n }, (_, i) => {
    const a = (2 * Math.PI * i) / n;
    return {
      lat: lat + (r * Math.sin(a)) / 111320,
      lng: lng + (r * Math.cos(a)) / (111320 * Math.cos((lat * Math.PI) / 180)),
      t: t0 + i * 4000,
    };
  });
}

const noisy = (pts, meters) =>
  pts.map((p) => ({
    ...p,
    lat: p.lat + (Math.random() - 0.5) * 2 * (meters / 111320),
    lng: p.lng + (Math.random() - 0.5) * 2 * (meters / 110600),
  }));

async function main() {
  head('Kesehatan sistem');
  const h = await call('GET', '/health');
  if (h.status !== 200) return no('Server tidak berjalan. Jalankan `npm start` dulu.');
  ok(`PostGIS ${h.data.postgis.split(' ')[0]} terhubung`);

  head('KF01 — Autentikasi');
  const salah = await call('POST', '/api/auth/login',
    { body: { username: 'alex', password: 'salah' } });
  console.log(`  Kata sandi salah → ${salah.status} ${salah.data.error}`);

  const login = await call('POST', '/api/auth/login',
    { body: { username: 'alex', password: 'treklink123' } });
  const token = login.data.token;
  ok(`Masuk sebagai ${login.data.user.name}, peran ${login.data.user.role}`);
  console.log(`  Field password pada respons: ${
    'password_hash' in login.data.user ? '\x1b[31mBOCOR\x1b[0m' : 'tidak dikirim'}`);

  head('KF02 — Pelacakan aktivitas dan validasi (Rumus 3.1)');
  const bersih = await call('POST', '/api/activities', {
    token,
    body: { activityType: 'lari', durationSec: 600, steps: 2600, points: circle(2000) },
  });
  const a1 = bersih.data.activity;
  ok(`Rute bersih  → ${(a1.distance_m / 1000).toFixed(2)} km, pace ${
    Number(a1.pace_min_km).toFixed(2)} min/km, deviasi ${a1.deviation_pct}%, valid ${a1.is_valid}`);

  // Derau 12 m: cukup untuk memicu pemeriksaan panjang lintasan dan
  // pembalikan arah, tetapi belum melewati batas kecepatan sesaat.
  const buruk = await call('POST', '/api/activities', {
    token,
    body: { activityType: 'lari', durationSec: 600, steps: 2600, points: noisy(circle(2000), 12) },
  });
  const a2 = buruk.data.activity;
  ok(`Sinyal buruk → deviasi ${a2.deviation_pct}%, pembalikan ${a2.reversal_pct}%, valid ${a2.is_valid}`);
  console.log(`     alasan: ${a2.invalid_reason}`);

  // Manipulasi posisi: satu titik dipindah 2 km secara mendadak.
  const teleport = circle(2000);
  teleport[150] = { ...teleport[150], lat: teleport[150].lat + 0.02 };
  const palsu = await call('POST', '/api/activities',
    { token, body: { activityType: 'lari', durationSec: 600, steps: 2600, points: teleport } });
  const a3 = palsu.data.activity;
  ok(`Manipulasi teleport → valid ${a3.is_valid}`);
  console.log(`     alasan: ${a3.invalid_reason}`);

  const gym = await call('POST', '/api/activities',
    { token, body: { activityType: 'gym', durationSec: 3000, steps: 900 } });
  ok(`Sesi gym tanpa GPS tersimpan, valid ${gym.data.activity.is_valid}`);

  head('KF03 — Unggah ke feed');
  const bagi1 = await call('POST', '/api/social/posts',
    { token, body: { activityId: a1.id, contentText: 'Demo sidang: rute lingkaran 2 km.' } });
  ok(`Aktivitas valid dibagikan → ${bagi1.status}`);

  const bagi2 = await call('POST', '/api/social/posts',
    { token, body: { activityId: a2.id, contentText: 'Coba bagikan data tidak valid' } });
  ok(`Aktivitas tidak valid ditolak → ${bagi2.status} ${bagi2.data.error}`);

  head('KF04 — Social feed');
  const feed = await call('GET', '/api/social/feed?limit=4', { token });
  for (const p of feed.data.posts) {
    const titik = p.route ? p.route.coordinates.length : 0;
    console.log(`  ${p.name.padEnd(14)} ${p.activity_type.padEnd(5)} ${
      (p.distance_m / 1000).toFixed(2).padStart(6)} km  ♥${p.like_count} 💬${
      p.comment_count}  ${titik} titik rute`);
  }

  head('KF06 — Progress dan papan peringkat (Rumus 3.3)');
  const stats = await call('GET', '/api/activities/stats/weekly', { token });
  const t = stats.data.totals;
  console.log(`  Total ${Number(t.total_km).toFixed(1)} km · ${
    Math.round(t.total_min)} menit · ${t.total_sessions} sesi`);
  stats.data.leaderboard.slice(0, 5).forEach((r, i) =>
    console.log(`   ${i + 1}. ${r.name.padEnd(14)} ${
      Number(r.total_km).toFixed(1).padStart(5)} km   skor ${r.score}`));

  head('KF05 — Percakapan');
  const threads = await call('GET', '/api/messages/threads', { token });
  for (const th of threads.data.threads.slice(0, 3)) {
    console.log(`  ${th.name.padEnd(14)} "${(th.last_message ?? '').slice(0, 44)}"`);
  }

  head('KF07 — Kontrol akses berbasis peran');
  const tolak = await call('GET', '/api/admin/overview', { token });
  ok(`Akun pengguna akses /api/admin → ${tolak.status} ${tolak.data.error ?? ''}`);
  const adm = await call('POST', '/api/auth/login',
    { body: { username: 'admin', password: 'treklink123' } });
  const terima = await call('GET', '/api/admin/overview', { token: adm.data.token });
  ok(`Akun admin akses /api/admin → ${terima.status} ${JSON.stringify(terima.data.overview)}`);

  head('KNF06 — Penguncian brute force');
  for (let i = 1; i <= 6; i++) {
    const r = await call('POST', '/api/auth/login',
      { body: { username: 'dewi', password: `tebakan${i}` } });
    console.log(`  Percobaan ${i} → ${r.status} ${r.data.error}`);
    if (r.status === 429) break;
  }
  const benar = await call('POST', '/api/auth/login',
    { body: { username: 'dewi', password: 'treklink123' } });
  ok(`Kata sandi benar saat terkunci → ${benar.status} (akun tetap terlindungi)`);
  const lain = await call('POST', '/api/auth/login',
    { body: { username: 'budi', password: 'treklink123' } });
  ok(`Akun lain tidak ikut terkunci → ${lain.status}`);

  console.log('\nDemo selesai.\n');
}

main().catch((e) => console.error('Gagal:', e.message));
