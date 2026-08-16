import 'dotenv/config';

const required = (key) => {
  const v = process.env[key];
  if (!v) throw new Error(`Variabel lingkungan ${key} belum diisi. Salin .env.example menjadi .env.`);
  return v;
};

export const config = {
  port: Number(process.env.PORT ?? 4000),
  env: process.env.NODE_ENV ?? 'development',
  databaseUrl: required('DATABASE_URL'),
  jwtSecret: required('JWT_SECRET'),
  jwtExpires: process.env.JWT_EXPIRES ?? '7d',
  messageKey: Buffer.from(required('MESSAGE_KEY'), 'hex'),
  login: {
    maxAttempts: Number(process.env.LOGIN_MAX_ATTEMPTS ?? 5),
    lockMinutes: Number(process.env.LOGIN_LOCK_MINUTES ?? 15),
  },
};

if (config.messageKey.length !== 32) {
  throw new Error('MESSAGE_KEY harus 32 byte (64 karakter hex). Hasilkan dengan: openssl rand -hex 32');
}
