'use strict';
const crypto = require('node:crypto');
const SECRET = process.env.JWT_SECRET || 'local-development-only-change-this-secret';
if (process.env.NODE_ENV === 'production' && (!process.env.JWT_SECRET || process.env.JWT_SECRET.length < 32)) {
  throw new Error('A JWT_SECRET of at least 32 characters must be configured in production');
}
function b64(value) { return Buffer.from(value).toString('base64url'); }
function sign(payload) {
  const header = b64(JSON.stringify({ alg: 'HS256', typ: 'JWT' }));
  const body = b64(JSON.stringify({ ...payload, iat: Math.floor(Date.now()/1000), exp: Math.floor(Date.now()/1000) + 60*60*8 }));
  const input = `${header}.${body}`;
  const signature = crypto.createHmac('sha256', SECRET).update(input).digest('base64url');
  return `${input}.${signature}`;
}
function verify(token) {
  if (!token) return null;
  const parts = token.split('.');
  // Reject non-canonical encodings, including changes to unused Base64URL pad bits.
  if (parts.length !== 3 || parts.some(part =>
    !/^[A-Za-z0-9_-]+$/.test(part) || Buffer.from(part, 'base64url').toString('base64url') !== part
  )) return null;
  const input = `${parts[0]}.${parts[1]}`;
  const expected = crypto.createHmac('sha256', SECRET).update(input).digest();
  let actual;
  try { actual = Buffer.from(parts[2], 'base64url'); } catch { return null; }
  if (actual.length !== expected.length || !crypto.timingSafeEqual(actual, expected)) return null;
  try { const p = JSON.parse(Buffer.from(parts[1], 'base64url').toString()); return p.exp > Date.now()/1000 ? p : null; } catch { return null; }
}
function hashPassword(password, salt = crypto.randomBytes(16).toString('hex')) {
  const hash = crypto.scryptSync(password, salt, 64).toString('hex');
  return { salt, hash };
}
function verifyPassword(password, record) {
  const candidate = crypto.scryptSync(password, record.salt, 64);
  const expected = Buffer.from(record.hash, 'hex');
  return candidate.length === expected.length && crypto.timingSafeEqual(candidate, expected);
}
module.exports = { sign, verify, hashPassword, verifyPassword };
