import argon2 from 'argon2';
import crypto from 'node:crypto';
import { config } from '../config.js';

/**
 * Password di-hash satu arah dengan Argon2id (temuan audit A1).
 *
 * Dokumen CD-3 menetapkan password dienkripsi AES-256. Itu keliru: AES
 * bersifat dua arah, sehingga kebocoran kunci membuka seluruh kredensial.
 * Argon2id memenangkan Password Hashing Competition dan tahan terhadap
 * serangan GPU maupun side-channel.
 */
const ARGON_OPTS = {
  type: argon2.argon2id,
  memoryCost: 65536,   // 64 MB
  timeCost: 3,
  parallelism: 4,
};

export const hashPassword = (plain) => argon2.hash(plain, ARGON_OPTS);

export async function verifyPassword(hash, plain) {
  try {
    return await argon2.verify(hash, plain);
  } catch {
    return false;
  }
}

/**
 * AES-256-GCM untuk isi pesan. Di sini enkripsi dua arah memang tepat,
 * karena pesan harus bisa dibaca kembali oleh penerimanya.
 *
 * Pada produksi, kunci sebaiknya dikelola KMS (AWS KMS / GCP KMS) dan
 * dirotasi berkala, bukan disimpan sebagai variabel lingkungan.
 */
export function encryptMessage(plaintext) {
  const iv = crypto.randomBytes(12);
  const cipher = crypto.createCipheriv('aes-256-gcm', config.messageKey, iv);
  const cipherText = Buffer.concat([cipher.update(plaintext, 'utf8'), cipher.final()]);
  return { cipherText, iv, tag: cipher.getAuthTag() };
}

export function decryptMessage(cipherText, iv, tag) {
  const decipher = crypto.createDecipheriv('aes-256-gcm', config.messageKey, iv);
  decipher.setAuthTag(tag);
  return Buffer.concat([decipher.update(cipherText), decipher.final()]).toString('utf8');
}
