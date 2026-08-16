-- ============================================================================
-- TrekLink — Skema Basis Data
-- PostgreSQL 15+ dengan ekstensi PostGIS
--
-- Skema ini memperbaiki kekurangan ERD pada Dokumen CD-3 (temuan audit A5):
--   · posts.user_id       — relasi "mengunggah" digambar tanpa foreign key
--   · tabel likes         — KF04 mensyaratkan like, tidak ada di ERD
--   · tabel comments      — KF04 mensyaratkan komentar, tidak ada di ERD
--   · tabel follows       — feed "pengguna yang diikuti" mustahil tanpa ini
--   · users.role          — KF01 login berbasis peran, KF07 admin
--   · created_at          — urutan feed dan progress mingguan
--   · activities.type     — batasan menyebut lari/jalan/gym
--   · gps_logs NULLABLE   — sesi gym tidak menghasilkan koordinat
--
-- Kolom password_aes diganti password_hash (temuan audit A1).
-- AES bersifat dua arah sehingga tidak layak untuk kredensial.
-- ============================================================================

CREATE EXTENSION IF NOT EXISTS postgis;
CREATE EXTENSION IF NOT EXISTS "pgcrypto";

DROP TABLE IF EXISTS login_attempts, messages, threads, follows,
                     comments, likes, posts, activities, users CASCADE;
DROP TYPE  IF EXISTS user_role, activity_type CASCADE;

CREATE TYPE user_role     AS ENUM ('pengguna', 'pelatih', 'admin');
CREATE TYPE activity_type AS ENUM ('lari', 'jalan', 'gym');

-- ---------------------------------------------------------------- users -----
CREATE TABLE users (
  id             UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  name           VARCHAR(80)  NOT NULL,
  username       VARCHAR(32)  NOT NULL UNIQUE,
  email          VARCHAR(160) NOT NULL UNIQUE,

  -- Argon2id, bukan AES. Salt dan parameter tertanam di dalam string hash.
  password_hash  TEXT         NOT NULL,

  role           user_role    NOT NULL DEFAULT 'pengguna',
  bio            VARCHAR(200) DEFAULT '',
  avatar_color   CHAR(7)      DEFAULT '#0B6E75',
  suspended      BOOLEAN      NOT NULL DEFAULT FALSE,
  created_at     TIMESTAMPTZ  NOT NULL DEFAULT now(),
  updated_at     TIMESTAMPTZ  NOT NULL DEFAULT now(),

  CONSTRAINT username_format CHECK (username ~ '^[a-z0-9_]{3,32}$')
);

-- ----------------------------------------------------------- activities -----
CREATE TABLE activities (
  id             UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id        UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  activity_type  activity_type NOT NULL,

  -- NULL untuk gym. Geography agar ST_Length mengembalikan meter langsung.
  gps_logs       geography(LineString, 4326),

  distance_m     NUMERIC(10,2) NOT NULL DEFAULT 0,   -- lintasan terfilter
  raw_distance_m NUMERIC(10,2) NOT NULL DEFAULT 0,   -- lintasan mentah
  duration_s     INTEGER       NOT NULL,
  pace_min_km    NUMERIC(6,3)  NOT NULL DEFAULT 0,
  steps          INTEGER       NOT NULL DEFAULT 0,

  -- Rumus 3.1 dan metrik derau pendamping
  deviation_pct  NUMERIC(6,2)  NOT NULL DEFAULT 0,
  reversal_pct   NUMERIC(6,2)  NOT NULL DEFAULT 0,
  speed_jumps    INTEGER       NOT NULL DEFAULT 0,

  is_valid       BOOLEAN       NOT NULL DEFAULT FALSE,
  invalid_reason VARCHAR(200),
  created_at     TIMESTAMPTZ   NOT NULL DEFAULT now(),

  CONSTRAINT gym_has_no_track CHECK (activity_type <> 'gym' OR gps_logs IS NULL),
  CONSTRAINT gps_required     CHECK (activity_type =  'gym' OR gps_logs IS NOT NULL),
  CONSTRAINT duration_positive CHECK (duration_s > 0)
);

CREATE INDEX idx_act_user_time ON activities (user_id, created_at DESC);
CREATE INDEX idx_act_valid     ON activities (is_valid, created_at DESC);
CREATE INDEX idx_act_geom      ON activities USING GIST (gps_logs);

-- ---------------------------------------------------------------- posts -----
CREATE TABLE posts (
  id               UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id          UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  activity_id      UUID NOT NULL UNIQUE REFERENCES activities(id) ON DELETE CASCADE,
  content_text     VARCHAR(280) DEFAULT '',
  map_snapshot_url TEXT,
  deleted_at       TIMESTAMPTZ,          -- soft delete, menjaga jejak audit
  created_at       TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX idx_post_feed ON posts (created_at DESC) WHERE deleted_at IS NULL;
CREATE INDEX idx_post_user ON posts (user_id, created_at DESC);

-- ---------------------------------------------------------------- likes -----
CREATE TABLE likes (
  id         UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  post_id    UUID NOT NULL REFERENCES posts(id) ON DELETE CASCADE,
  user_id    UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE (post_id, user_id)
);
CREATE INDEX idx_like_post ON likes (post_id);

-- ------------------------------------------------------------- comments -----
CREATE TABLE comments (
  id         UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  post_id    UUID NOT NULL REFERENCES posts(id) ON DELETE CASCADE,
  user_id    UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  text       VARCHAR(240) NOT NULL,
  deleted_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX idx_cmt_post ON comments (post_id, created_at);

-- -------------------------------------------------------------- follows -----
CREATE TABLE follows (
  follower_id  UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  following_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  created_at   TIMESTAMPTZ NOT NULL DEFAULT now(),
  PRIMARY KEY (follower_id, following_id),
  CONSTRAINT no_self_follow CHECK (follower_id <> following_id)
);
CREATE INDEX idx_follow_following ON follows (following_id);

-- -------------------------------------------------------------- threads -----
-- user_a selalu UUID yang lebih kecil agar pasangan percakapan unik.
CREATE TABLE threads (
  id         UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_a     UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  user_b     UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE (user_a, user_b),
  CONSTRAINT ordered_pair CHECK (user_a < user_b)
);

-- ------------------------------------------------------------- messages -----
-- Isi pesan disimpan sebagai ciphertext AES-256-GCM. Di sini AES memang
-- tepat, karena pesan harus bisa dibaca kembali. Password tidak.
CREATE TABLE messages (
  id          UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  thread_id   UUID NOT NULL REFERENCES threads(id) ON DELETE CASCADE,
  sender_id   UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  receiver_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  text_cipher BYTEA NOT NULL,
  text_iv     BYTEA NOT NULL,
  text_tag    BYTEA NOT NULL,
  read_at     TIMESTAMPTZ,
  created_at  TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX idx_msg_thread ON messages (thread_id, created_at);

-- ------------------------------------------------------- login_attempts -----
-- Mendukung pengujian KNF06: kunci akun setelah 5 percobaan gagal.
CREATE TABLE login_attempts (
  id         BIGSERIAL PRIMARY KEY,
  username   VARCHAR(32) NOT NULL,
  ip         INET,
  success    BOOLEAN NOT NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX idx_attempt_lookup ON login_attempts (username, created_at DESC);

-- ================================================================ views =====

-- Feed siap pakai: satu baris per postingan lengkap dengan hitungan.
CREATE OR REPLACE VIEW v_feed AS
SELECT
  p.id            AS post_id,
  p.content_text,
  p.map_snapshot_url,
  p.created_at,
  u.id            AS user_id,
  u.name, u.username, u.role, u.avatar_color,
  a.id            AS activity_id,
  a.activity_type,
  a.distance_m, a.duration_s, a.pace_min_km,
  a.deviation_pct, a.is_valid, a.steps,
  ST_AsGeoJSON(a.gps_logs)::json AS route,
  (SELECT count(*) FROM likes    l WHERE l.post_id = p.id) AS like_count,
  (SELECT count(*) FROM comments c WHERE c.post_id = p.id
                                     AND c.deleted_at IS NULL) AS comment_count
FROM posts p
JOIN users      u ON u.id = p.user_id
JOIN activities a ON a.id = p.activity_id
WHERE p.deleted_at IS NULL AND u.suspended = FALSE;

-- Papan peringkat mingguan — Rumus 3.3 dengan normalisasi (temuan audit A4).
-- Rumus asli memberi bobot 0,4 pada pace, tetapi karena jarak bersatuan
-- puluhan km dan 1/pace bernilai sekitar 0,2, kontribusi pace hanya 1,3%.
-- Normalisasi terhadap populasi minggu berjalan membuat bobot benar berlaku.
CREATE OR REPLACE VIEW v_weekly_leaderboard AS
WITH win AS (
  SELECT * FROM activities
  WHERE is_valid AND activity_type <> 'gym'
    AND created_at >= now() - INTERVAL '7 days'
), bounds AS (
  SELECT GREATEST(max(distance_m), 1)          AS d_max,
         GREATEST(max(1.0 / NULLIF(pace_min_km,0)), 0.01) AS spd_max
  FROM win
)
SELECT u.id AS user_id, u.name, u.username, u.avatar_color,
       count(w.id)                                   AS sessions,
       round(sum(w.distance_m) / 1000.0, 2)          AS total_km,
       round(sum(
         0.6 * (w.distance_m / b.d_max) +
         0.4 * ((1.0 / NULLIF(w.pace_min_km, 0)) / b.spd_max)
       )::numeric * 100, 1)                          AS score
FROM win w
CROSS JOIN bounds b
JOIN users u ON u.id = w.user_id
WHERE u.suspended = FALSE
GROUP BY u.id, u.name, u.username, u.avatar_color
ORDER BY score DESC;

-- ============================================================= triggers =====
CREATE OR REPLACE FUNCTION touch_updated_at() RETURNS trigger AS $$
BEGIN NEW.updated_at = now(); RETURN NEW; END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_users_touch BEFORE UPDATE ON users
FOR EACH ROW EXECUTE FUNCTION touch_updated_at();
