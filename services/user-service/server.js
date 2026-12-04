'use strict';
const crypto = require('node:crypto');
const { send, readJson, createServer, openStore, bearer } = require('../shared/http');
const { sign, verify, hashPassword, verifyPassword } = require('../shared/auth');
const store = openStore(process.env.DATA_FILE || `${__dirname}/data/users.json`, []);

async function handler(req, res, url) {
  if (req.method === 'GET' && (url.pathname === '/health' || url.pathname === '/api/users/health')) return send(res, 200, { status: 'ok', service: 'user-service' });
  if (req.method === 'POST' && url.pathname === '/api/users/register') {
    const body = await readJson(req);
    const name = String(body.name || '').trim();
    const email = String(body.email || '').trim().toLowerCase();
    const password = String(body.password || '');
    const phone = String(body.phone || '').trim();
    if (!name || !/^\S+@\S+\.\S+$/.test(email) || password.length < 8) return send(res, 400, { error: 'Name, valid email and password (minimum 8 characters) are required' });
    const users = store.read();
    if (users.some(u => u.email === email)) return send(res, 409, { error: 'An account with this email already exists' });
    const credentials = hashPassword(password);
    const user = { id: crypto.randomUUID(), name, email, phone, password: credentials, createdAt: new Date().toISOString() };
    users.push(user); store.write(users);
    const token = sign({ sub: user.id, email: user.email, name: user.name });
    return send(res, 201, { token, user: { id: user.id, name, email, phone } });
  }
  if (req.method === 'POST' && url.pathname === '/api/users/login') {
    const body = await readJson(req);
    const email = String(body.email || '').trim().toLowerCase();
    const user = store.read().find(u => u.email === email);
    if (!user || !verifyPassword(String(body.password || ''), user.password)) return send(res, 401, { error: 'Invalid email or password' });
    return send(res, 200, { token: sign({ sub: user.id, email: user.email, name: user.name }), user: { id: user.id, name: user.name, email: user.email, phone: user.phone } });
  }
  if (req.method === 'GET' && url.pathname === '/api/users/me') {
    const payload = verify(bearer(req));
    if (!payload) return send(res, 401, { error: 'Authentication required' });
    return send(res, 200, { id: payload.sub, name: payload.name, email: payload.email });
  }
  return send(res, 404, { error: 'Route not found' });
}
if (require.main === module) createServer(handler).listen(Number(process.env.PORT || 3001), '0.0.0.0', () => console.log('user-service listening'));
module.exports = { handler };
