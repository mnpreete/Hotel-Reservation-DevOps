'use strict';
const test = require('node:test');
const assert = require('node:assert/strict');
const { hashPassword, verifyPassword, sign, verify } = require('../services/shared/auth');
const { overlap } = require('../services/booking-service/server');
const { rooms } = require('../services/hotel-service/server');

test('hotel inventory matches the original Aurelia room catalogue (20 rooms)', () => {
  assert.equal(rooms.reduce((sum, room) => sum + room.quantity, 0), 20);
});
test('passwords are salted and can be verified without storing plaintext', () => {
  const record = hashPassword('Example-Password-123');
  assert.notEqual(record.hash, 'Example-Password-123');
  assert.notEqual(record.salt, '');
  assert.equal(verifyPassword('Example-Password-123', record), true);
  assert.equal(verifyPassword('wrong-password', record), false);
});
test('signed access tokens verify and tampered tokens are rejected', () => {
  const token = sign({ sub: 'user-1', email: 'guest@example.com' });
  assert.equal(verify(token).sub, 'user-1');
  const [header, body, signature] = token.split('.');
  // Flip a significant signature character, guaranteed different on every run.
  const tampered = (signature[0] === 'A' ? 'B' : 'A') + signature.slice(1);
  assert.equal(verify([header, body, tampered].join('.')), null);
  // SHA-256 signatures have two unused final Base64URL bits; reject aliases too.
  const alphabet = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_';
  const alias = signature.slice(0, -1) + alphabet[alphabet.indexOf(signature.at(-1)) ^ 1];
  assert.deepEqual(Buffer.from(alias, 'base64url'), Buffer.from(signature, 'base64url'));
  assert.equal(verify([header, body, alias].join('.')), null);
});
test('date overlap logic detects intersecting stays but permits back-to-back stays', () => {
  assert.equal(overlap('2026-12-01', '2026-12-05', '2026-12-04', '2026-12-08'), true);
  assert.equal(overlap('2026-12-01', '2026-12-05', '2026-12-05', '2026-12-08'), false);
});
