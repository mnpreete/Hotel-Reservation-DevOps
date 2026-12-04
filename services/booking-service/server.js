'use strict';
const crypto = require('node:crypto');
const { send, readJson, createServer, openStore, bearer } = require('../shared/http');
const { verify } = require('../shared/auth');
const { rooms } = require('../hotel-service/server');
const store = openStore(process.env.DATA_FILE || `${__dirname}/data/bookings.json`, []);
function overlap(aStart, aEnd, bStart, bEnd) { return new Date(aStart) < new Date(bEnd) && new Date(aEnd) > new Date(bStart); }
function auth(req) { return verify(bearer(req)); }
async function handler(req, res, url) {
  if (req.method === 'GET' && (url.pathname === '/health' || url.pathname === '/api/bookings/health')) return send(res, 200, { status: 'ok', service: 'booking-service' });
  if (req.method === 'GET' && url.pathname === '/internal/availability') {
    const room = rooms.find(r => r.id === url.searchParams.get('room'));
    const checkin = url.searchParams.get('checkin'); const checkout = url.searchParams.get('checkout');
    if (!room || !checkin || !checkout || !(new Date(checkout) > new Date(checkin))) return send(res, 400, { error: 'Invalid room or dates' });
    const used = store.read().filter(b => b.room === room.id && b.status !== 'Cancelled' && overlap(checkin, checkout, b.checkin, b.checkout)).length;
    return send(res, 200, { available: Math.max(0, room.quantity - used) });
  }
  if (url.pathname.startsWith('/api/bookings')) {
    const user = auth(req); if (!user) return send(res, 401, { error: 'Authentication required' });
    if (req.method === 'GET' && url.pathname === '/api/bookings') return send(res, 200, { bookings: store.read().filter(b => b.userId === user.sub) });
    if (req.method === 'POST' && url.pathname === '/api/bookings') {
      const body = await readJson(req);
      const room = rooms.find(r => r.id === body.room);
      const checkin = String(body.checkin || ''); const checkout = String(body.checkout || '');
      const guests = Number(body.guests || 1);
      if (!room || !/^\d{4}-\d{2}-\d{2}$/.test(checkin) || !/^\d{4}-\d{2}-\d{2}$/.test(checkout) || !(new Date(checkout) > new Date(checkin)) || guests < 1 || guests > room.capacity) return send(res, 400, { error: 'Invalid room, dates or guest count' });
      const records = store.read();
      const overlapping = records.filter(b => b.room === room.id && b.status !== 'Cancelled' && overlap(checkin, checkout, b.checkin, b.checkout));
      if (overlapping.length >= room.quantity) return send(res, 409, { error: 'No rooms available for the selected dates' });
      const nights = Math.round((new Date(checkout) - new Date(checkin)) / 86400000);
      const booking = { id: crypto.randomUUID(), userId: user.sub, email: user.email, room: room.id, checkin, checkout, guests, requests: String(body.requests || '').slice(0, 1000), nights, total: nights * room.price, status: 'Confirmed', createdAt: new Date().toISOString() };
      records.push(booking); store.write(records); return send(res, 201, { booking });
    }
    const match = url.pathname.match(/^\/api\/bookings\/([\w-]+)$/);
    if (match) {
      const records = store.read(); const index = records.findIndex(b => b.id === match[1] && b.userId === user.sub);
      if (index < 0) return send(res, 404, { error: 'Booking not found' });
      if (req.method === 'DELETE') { records[index].status = 'Cancelled'; store.write(records); return send(res, 200, { booking: records[index] }); }
      if (req.method === 'PUT' || req.method === 'PATCH') {
        const body = await readJson(req); const old = records[index];
        const room = rooms.find(r => r.id === (body.room || old.room));
        const checkin = body.checkin || old.checkin; const checkout = body.checkout || old.checkout;
        const guests = Number(body.guests ?? old.guests);
        if (!room || !(new Date(checkout) > new Date(checkin)) || !Number.isInteger(guests) || guests < 1 || guests > room.capacity) return send(res, 400, { error: 'Invalid room, date range or guest count' });
        const conflicts = records.filter((b,i) => i !== index && b.room === room.id && b.status !== 'Cancelled' && overlap(checkin, checkout, b.checkin, b.checkout));
        if (conflicts.length >= room.quantity) return send(res, 409, { error: 'No rooms available for the selected dates' });
        const nights = Math.round((new Date(checkout) - new Date(checkin)) / 86400000);
        records[index] = { ...old, room: room.id, checkin, checkout, guests, nights, total: nights * room.price };
        store.write(records); return send(res, 200, { booking: records[index] });
      }
    }
  }
  return send(res, 404, { error: 'Route not found' });
}
if (require.main === module) createServer(handler).listen(Number(process.env.PORT || 3003), '0.0.0.0', () => console.log('booking-service listening'));
module.exports = { handler, overlap };
