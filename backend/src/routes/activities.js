import { Router } from 'express';
import { z } from 'zod';
import { query } from '../db.js';
import { requireAuth } from '../middleware/auth.js';
import { validateActivity, calcPace, toLineStringWKT, LIMITS } from '../services/validation.js';

export const activityRouter = Router();
activityRouter.use(requireAuth);

const pointSchema = z.object({
  lat: z.number().min(-90).max(90),
  lng: z.number().min(-180).max(180),
  t: z.number().int().positive(),
  acc: z.number().optional(),
});

const createSchema = z.object({
  activityType: z.enum(['lari', 'jalan', 'gym']),
  durationSec: z.number().int().positive().max(86400),
  steps: z.number().int().nonnegative().default(0),
  points: z.array(pointSchema).max(20000).optional(),
});

/**
 * POST /activities — menerima log mentah, memvalidasi di server.
 *
 * Validasi sengaja tidak dipercayakan ke klien. Klien menampilkan hasil
 * validasi lokal supaya responsif, tetapi angka yang tersimpan dan yang
 * masuk papan peringkat adalah hasil hitungan server.
 */
activityRouter.post('/', async (req, res, next) => {
  try {
    const body = createSchema.parse(req.body);
    const isGym = body.activityType === 'gym';

    if (!isGym && (!body.points || body.points.length < 3)) {
      return res.status(400).json({ error: 'Aktivitas lari dan jalan membutuhkan minimal 3 titik GPS.' });
    }

    const v = isGym
      ? { rawDistance: 0, distance: 0, deviation: 0, reversal: 0, speedJumps: 0, isValid: true, reason: null }
      : validateActivity(body.points, body.durationSec);

    const pace = isGym ? 0 : calcPace(body.durationSec, v.distance);

    // $3 selalu disertakan meski NULL. Menghilangkan placeholder untuk gym
    // menggeser penomoran parameter dan membuat PostgreSQL gagal menebak tipe.
    const { rows } = await query(
      `INSERT INTO activities
         (user_id, activity_type, gps_logs, distance_m, raw_distance_m, duration_s,
          pace_min_km, steps, deviation_pct, reversal_pct, speed_jumps,
          is_valid, invalid_reason)
       VALUES ($1,$2,
               CASE WHEN $3::text IS NULL THEN NULL ELSE ST_GeogFromText($3::text) END,
               $4,$5,$6,$7,$8,$9,$10,$11,$12,$13)
       RETURNING id, activity_type, distance_m, duration_s, pace_min_km, steps,
                 deviation_pct, reversal_pct, is_valid, invalid_reason, created_at`,
      [req.user.id, body.activityType,
       isGym ? null : toLineStringWKT(body.points),
       v.distance.toFixed(2), v.rawDistance.toFixed(2), body.durationSec,
       pace.toFixed(3), body.steps, v.deviation.toFixed(2), v.reversal.toFixed(2),
       v.speedJumps, v.isValid, v.reason]
    );

    res.status(201).json({ activity: rows[0], limits: LIMITS });
  } catch (err) { next(err); }
});

/** Perbandingan silang: ST_Length PostGIS terhadap hitungan haversine JS. */
activityRouter.get('/:id', async (req, res, next) => {
  try {
    const { rows } = await query(
      `SELECT a.*, ST_AsGeoJSON(a.gps_logs)::json AS route,
              ST_Length(a.gps_logs) AS postgis_length_m
       FROM activities a WHERE a.id = $1 AND a.user_id = $2`,
      [req.params.id, req.user.id]
    );
    if (!rows.length) return res.status(404).json({ error: 'Aktivitas tidak ditemukan.' });
    res.json({ activity: rows[0] });
  } catch (err) { next(err); }
});

activityRouter.get('/', async (req, res, next) => {
  try {
    const { rows } = await query(
      `SELECT id, activity_type, distance_m, duration_s, pace_min_km, steps,
              deviation_pct, is_valid, invalid_reason, created_at,
              ST_AsGeoJSON(ST_Simplify(gps_logs::geometry, 0.00003))::json AS route
       FROM activities WHERE user_id = $1 ORDER BY created_at DESC LIMIT 50`,
      [req.user.id]
    );
    res.json({ activities: rows });
  } catch (err) { next(err); }
});

/** KF06 — ringkasan progress mingguan. */
activityRouter.get('/stats/weekly', async (req, res, next) => {
  try {
    const [daily, totals, board] = await Promise.all([
      query(
        `SELECT date_trunc('day', created_at) AS day,
                sum(distance_m)/1000.0 AS km, count(*)::int AS sessions
         FROM activities
         WHERE user_id = $1 AND is_valid
           AND created_at >= date_trunc('week', now())
         GROUP BY 1 ORDER BY 1`, [req.user.id]),
      query(
        `SELECT coalesce(sum(distance_m),0)/1000.0 AS total_km,
                coalesce(sum(duration_s),0)/60.0   AS total_min,
                min(NULLIF(pace_min_km,0))         AS best_pace,
                count(*)::int                      AS total_sessions
         FROM activities WHERE user_id = $1 AND is_valid`, [req.user.id]),
      query('SELECT * FROM v_weekly_leaderboard LIMIT 20'),
    ]);
    res.json({ daily: daily.rows, totals: totals.rows[0], leaderboard: board.rows });
  } catch (err) { next(err); }
});
