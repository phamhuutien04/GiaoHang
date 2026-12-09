const crypto = require('node:crypto');
const db = require('../db');

const alphabet = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ234567';
const stepSeconds = 30;

function newSecret() {
  return crypto.randomBytes(20);
}

function base32(secret) {
  let bits = 0, value = 0, result = '';
  for (const byte of secret) {
    value = (value << 8) | byte;
    bits += 8;
    while (bits >= 5) {
      result += alphabet[(value >> (bits - 5)) & 31];
      bits -= 5;
    }
  }
  if (bits) result += alphabet[(value << (5 - bits)) & 31];
  return result;
}

function codeAt(secret, counter, digits = 6) {
  const message = Buffer.alloc(8);
  message.writeBigUInt64BE(BigInt(counter));
  const digest = crypto.createHmac('sha1', secret).update(message).digest();
  const offset = digest[19] & 15;
  const value = digest.readUInt32BE(offset) & 0x7fffffff;
  return String(value % (10 ** digits)).padStart(digits, '0');
}

function verifyCode(secret, value, lastCounter = null, time = Date.now()) {
  if (typeof value !== 'string' || !/^\d{6}$/.test(value)) return null;
  const counter = Math.floor(time / (stepSeconds * 1000));
  const submitted = Buffer.from(value);
  for (const offset of [0, -1, 1]) {
    const candidate = counter + offset;
    if (candidate >= 0 && (lastCounter == null || candidate > Number(lastCounter)) &&
        crypto.timingSafeEqual(submitted, Buffer.from(codeAt(secret, candidate)))) {
      return candidate;
    }
  }
  return null;
}

function encryptionKey() {
  const key = process.env.ADMIN_TOTP_KEY || process.env.JWT_SECRET;
  if (!key) throw new Error('Authenticator encryption key is missing.');
  return crypto.hkdfSync('sha256', Buffer.from(key), Buffer.alloc(0), Buffer.from('shipmatch-admin-totp-v1'), 32);
}

function encrypt(secret, userId) {
  const iv = crypto.randomBytes(12);
  const cipher = crypto.createCipheriv('aes-256-gcm', encryptionKey(), iv);
  cipher.setAAD(Buffer.from(String(userId)));
  const data = Buffer.concat([cipher.update(secret), cipher.final()]);
  return Buffer.concat([iv, cipher.getAuthTag(), data]).toString('base64url');
}

function decrypt(value, userId) {
  const payload = Buffer.from(value, 'base64url');
  const decipher = crypto.createDecipheriv('aes-256-gcm', encryptionKey(), payload.subarray(0, 12));
  decipher.setAAD(Buffer.from(String(userId)));
  decipher.setAuthTag(payload.subarray(12, 28));
  return Buffer.concat([decipher.update(payload.subarray(28)), decipher.final()]);
}

function provisioning(secret, email) {
  const issuer = 'ShipMatch Admin';
  const manualKey = base32(secret);
  const label = `${encodeURIComponent(issuer)}:${encodeURIComponent(email)}`;
  const params = new URLSearchParams({ secret: manualKey, issuer, algorithm: 'SHA1', digits: '6', period: String(stepSeconds) });
  const QRCode = require('qrcode-terminal/vendor/QRCode');
  const levels = require('qrcode-terminal/vendor/QRCode/QRErrorCorrectLevel');
  const qr = new QRCode(-1, levels.M);
  qr.addData(`otpauth://totp/${label}?${params.toString().replace(/\+/g, '%20')}`);
  qr.make();
  return { manualKey, qr: qr.modules };
}

async function withAdminLock(id, operation) {
  const connection = await db.getConnection();
  try {
    await connection.beginTransaction();
    const [[user]] = await connection.execute(
      "SELECT id, full_name, email, password_hash, role FROM users WHERE id=? AND status='active' AND role='admin' FOR UPDATE",
      [id],
    );
    if (!user) {
      await connection.rollback();
      return { status: 403, message: 'Tài khoản quản trị không còn hoạt động.' };
    }
    const [[factor]] = await connection.execute(
      'SELECT *, pending_expires_at > NOW() AS pending_valid FROM admin_totp WHERE user_id=?', [id],
    );
    const value = await operation(connection, user, factor);
    await connection.commit();
    return value;
  } catch (error) {
    await connection.rollback();
    throw error;
  } finally {
    connection.release();
  }
}

module.exports = { newSecret, encrypt, decrypt, codeAt, verifyCode, provisioning, withAdminLock };
