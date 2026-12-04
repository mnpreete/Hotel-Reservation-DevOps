'use strict';
const test = require('node:test');
const assert = require('node:assert/strict');
const { spawn } = require('node:child_process');
const net = require('node:net');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');

const root = path.resolve(__dirname, '..');
const temp = fs.mkdtempSync(path.join(os.tmpdir(), 'aurelia-services-'));
const secret = 'integration-test-secret-do-not-use-in-production';
const children = [];
let ports = {};
function freePort() {
  return new Promise((resolve, reject) => {
    const server = net.createServer();
    server.once('error', reject);
    server.listen(0, '127.0.0.1', () => { const p = server.address().port; server.close(() => resolve(p)); });
  });
}
function start(name, port, extra = {}) {
  const child = spawn(process.execPath, [path.join(root, 'services', name, 'server.js')], {
    cwd: root,
    env: { ...process.env, PORT: String(port), NODE_ENV: 'test', JWT_SECRET: secret, DATA_FILE: path.join(temp, `${name}.json`), ...extra },
    stdio: 'ignore'
  });
  children.push(child);
  return child;
}
async function waitFor(url, child) {
  for (let i = 0; i < 50; i++) {
    if (child.exitCode !== null) throw new Error(`Service exited before ready: ${url}`);
    try { const r = await fetch(url); if (r.ok) return; } catch {}
    await new Promise(r => setTimeout(r, 100));
  }
  throw new Error(`Service did not become ready: ${url}`);
}
let token;
let bookingId;

test.before(async () => {
  ports = { user: await freePort(), hotel: await freePort(), booking: await freePort() };
  const user = start('user-service', ports.user);
  const booking = start('booking-service', ports.booking);
  const hotel = start('hotel-service', ports.hotel, { BOOKING_SERVICE_URL: `http://127.0.0.1:${ports.booking}` });
  await Promise.all([
    waitFor(`http://127.0.0.1:${ports.user}/health`, user),
    waitFor(`http://127.0.0.1:${ports.booking}/health`, booking),
    waitFor(`http://127.0.0.1:${ports.hotel}/health`, hotel)
  ]);
});
test.after(() => {
  for (const child of children) child.kill('SIGTERM');
  fs.rmSync(temp, { recursive: true, force: true });
});

test('user service registers a guest and issues an access token', async () => {
  const response = await fetch(`http://127.0.0.1:${ports.user}/api/users/register`, {
    method: 'POST', headers: { 'content-type': 'application/json' },
    body: JSON.stringify({ name: 'Integration Guest', email: 'integration@example.com', password: 'Example-Password-123', phone: '+447700900123' })
  });
  assert.equal(response.status, 201);
  const result = await response.json(); token = result.token;
  assert.ok(token); assert.equal(result.user.email, 'integration@example.com');
});
test('hotel service lists rooms and calculates live availability from booking service', async () => {
  const rooms = await fetch(`http://127.0.0.1:${ports.hotel}/api/hotels/rooms`).then(r => r.json());
  assert.equal(rooms.rooms.length, 4);
  const availability = await fetch(`http://127.0.0.1:${ports.hotel}/api/hotels/availability?room=standard&checkin=2027-02-01&checkout=2027-02-03`).then(r => r.json());
  assert.equal(availability.available, 6);
});
test('booking service creates a reservation and hotel service reflects reduced inventory', async () => {
  const response = await fetch(`http://127.0.0.1:${ports.booking}/api/bookings`, {
    method: 'POST', headers: { 'content-type': 'application/json', authorization: `Bearer ${token}` },
    body: JSON.stringify({ room: 'standard', checkin: '2027-02-01', checkout: '2027-02-03', guests: 2 })
  });
  assert.equal(response.status, 201);
  const result = await response.json(); bookingId = result.booking.id;
  assert.equal(result.booking.total, 178);
  const availability = await fetch(`http://127.0.0.1:${ports.hotel}/api/hotels/availability?room=standard&checkin=2027-02-01&checkout=2027-02-03`).then(r => r.json());
  assert.equal(availability.available, 5);
});
test('booking service restricts reservations to the authenticated guest', async () => {
  const response = await fetch(`http://127.0.0.1:${ports.booking}/api/bookings`, { headers: { authorization: `Bearer ${token}` } });
  const result = await response.json();
  assert.equal(response.status, 200);
  assert.equal(result.bookings.length, 1);
  assert.equal(result.bookings[0].id, bookingId);
});
