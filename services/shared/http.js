'use strict';
const http = require('node:http');
const fs = require('node:fs');
const path = require('node:path');

function send(res, status, body) {
  const payload = JSON.stringify(body);
  res.writeHead(status, {
    'content-type': 'application/json; charset=utf-8',
    'content-length': Buffer.byteLength(payload),
    'access-control-allow-origin': process.env.CORS_ORIGIN || '*',
    'access-control-allow-headers': 'content-type, authorization',
    'access-control-allow-methods': 'GET,POST,PUT,PATCH,DELETE,OPTIONS'
  });
  res.end(payload);
}
function readJson(req) {
  return new Promise((resolve, reject) => {
    let raw = '';
    req.on('data', chunk => { raw += chunk; if (raw.length > 1_000_000) reject(new Error('Request body too large')); });
    req.on('end', () => {
      if (!raw) return resolve({});
      try { resolve(JSON.parse(raw)); } catch { reject(new Error('Invalid JSON body')); }
    });
    req.on('error', reject);
  });
}
function createServer(handler) {
  return http.createServer(async (req, res) => {
    if (req.method === 'OPTIONS') return send(res, 204, {});
    try { await handler(req, res, new URL(req.url, 'http://localhost')); }
    catch (error) { send(res, 500, { error: 'Internal server error', message: process.env.NODE_ENV === 'production' ? 'Request failed' : error.message }); }
  });
}
function openStore(file, fallback) {
  const full = path.resolve(file);
  fs.mkdirSync(path.dirname(full), { recursive: true });
  if (!fs.existsSync(full)) fs.writeFileSync(full, JSON.stringify(fallback, null, 2));
  return {
    read() { try { return JSON.parse(fs.readFileSync(full, 'utf8')); } catch { return fallback; } },
    write(value) { const temp = `${full}.tmp`; fs.writeFileSync(temp, JSON.stringify(value, null, 2)); fs.renameSync(temp, full); }
  };
}
function bearer(req) { const h = req.headers.authorization || ''; return h.startsWith('Bearer ') ? h.slice(7) : null; }
module.exports = { send, readJson, createServer, openStore, bearer };
