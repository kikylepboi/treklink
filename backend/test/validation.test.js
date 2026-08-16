import { test } from 'node:test';
import assert from 'node:assert/strict';
import {
  validateActivity, calcPace, pathLength, reversalRate, smoothPath,
} from '../src/services/validation.js';

const BANDUNG = { lat: -6.9175, lng: 107.6191 };
const rng = (s) => () => (s = (s * 1664525 + 1013904223) >>> 0) / 4294967296;

function route(seed, meters, n = null) {
  n = n ?? Math.max(60, Math.round(meters / 12));
  const r = rng(seed), p1 = r() * 6.28, p2 = r() * 6.28;
  const shape = [];
  for (let i = 0; i <= n; i++) {
    const a = (2 * Math.PI * i) / n;
    const rad = 1 + 0.26 * Math.sin(2 * a + p1) + 0.11 * Math.sin(3 * a + p2);
    shape.push([Math.cos(a) * rad, Math.sin(a) * rad]);
  }
  let per = 0;
  for (let i = 1; i < shape.length; i++) per += Math.hypot(shape[i][0] - shape[i-1][0], shape[i][1] - shape[i-1][1]);
  const sc = meters / per, kLat = 111320, kLng = 111320 * Math.cos(BANDUNG.lat * Math.PI / 180);
  return shape.map(([x, y], i) => ({
    lat: BANDUNG.lat + (y * sc) / kLat,
    lng: BANDUNG.lng + (x * sc) / kLng,
    t: Date.now() - (n - i) * 4000,
  }));
}

const jitter = (pts, meters) => {
  const j = meters / 111320;
  return pts.map((p) => ({ ...p,
    lat: p.lat + (Math.random() - 0.5) * 2 * j,
    lng: p.lng + (Math.random() - 0.5) * 2 * j }));
};

test('rute bersih lolos validasi dengan margin lebar', () => {
  for (const meters of [4200, 6100, 8500, 12300]) {
    const v = validateActivity(route(7, meters), Math.round(meters / 2.8));
    assert.ok(v.isValid, `${meters} m seharusnya valid`);
    assert.ok(v.deviation < 2, `deviasi ${v.deviation.toFixed(2)}% terlalu tinggi untuk rute bersih`);
    assert.equal(v.reversal, 0);
  }
});

test('sesi pendek tidak ditolak karena artefak ujung penghalus', () => {
  // Regresi: sebelum titik ujung dikunci, segmen 15 titik menghasilkan 16,8%.
  for (const n of [15, 35, 60, 150]) {
    const v = validateActivity(route(99, 4200, 300).slice(0, n), 600);
    assert.ok(v.deviation < 2, `${n} titik menghasilkan deviasi ${v.deviation.toFixed(2)}%`);
  }
});

test('GPS ponsel wajar (jitter 5 m) tetap diterima', () => {
  const v = validateActivity(jitter(route(7, 6000), 5), 2100);
  assert.ok(v.deviation < 8, 'jitter 5 m seharusnya masih di kisaran wajar');
});

test('sinyal berderau ditolak', () => {
  for (const m of [10, 15, 25]) {
    const v = validateActivity(jitter(route(7, 6000), m), 2100);
    assert.equal(v.isValid, false, `jitter ${m} m seharusnya ditolak`);
    assert.ok(v.reason);
  }
});

test('lompatan posisi mustahil terdeteksi', () => {
  const pts = route(7, 6000);
  pts[200] = { ...pts[200], lat: pts[200].lat + 0.02, lng: pts[200].lng + 0.02 };
  const v = validateActivity(pts, 2100);
  assert.equal(v.isValid, false);
  assert.ok(v.speedJumps > 0);
  assert.match(v.reason, /lompatan posisi mustahil/);
});

test('laju pembalikan arah membedakan derau dari tikungan', () => {
  assert.equal(reversalRate(route(7, 6000)), 0, 'tikungan mulus tidak boleh terhitung');
  assert.ok(reversalRate(jitter(route(7, 6000), 15)) > 20, 'derau harus terdeteksi');
});

test('penghalus memperpendek lintasan, tidak memperpanjang', () => {
  const pts = jitter(route(7, 6000), 10);
  assert.ok(pathLength(smoothPath(pts, 5)) < pathLength(pts));
});

test('rumus pace 3.2 memakai satuan menit per kilometer', () => {
  assert.equal(calcPace(1800, 5000).toFixed(2), '6.00');   // 30 menit / 5 km
  assert.equal(calcPace(0, 10), 0, 'jarak di bawah 20 m mengembalikan 0');
});

test('titik terlalu sedikit ditolak dengan alasan jelas', () => {
  const v = validateActivity([{ lat: 0, lng: 0, t: 1 }], 60);
  assert.equal(v.isValid, false);
  assert.match(v.reason, /terlalu sedikit/);
});
