'use strict';
const { send, createServer } = require('../shared/http');
const rooms = [
  { id: 'standard', name: 'Standard Room', price: 89, quantity: 6, capacity: 2 },
  { id: 'deluxe', name: 'Deluxe Room', price: 139, quantity: 5, capacity: 3 },
  { id: 'suite', name: 'Suite', price: 219, quantity: 5, capacity: 4 },
  { id: 'executive', name: 'Executive Room', price: 179, quantity: 4, capacity: 3 }
];
async function handler(req, res, url) {
  if (req.method === 'GET' && (url.pathname === '/health' || url.pathname === '/api/hotels/health')) return send(res, 200, { status: 'ok', service: 'hotel-service' });
  if (req.method === 'GET' && url.pathname === '/api/hotels/rooms') return send(res, 200, { rooms });
  if (req.method === 'GET' && url.pathname === '/api/hotels/availability') {
    const room = rooms.find(r => r.id === url.searchParams.get('room'));
    const checkin = url.searchParams.get('checkin'); const checkout = url.searchParams.get('checkout');
    if (!room || !checkin || !checkout || !(new Date(checkout) > new Date(checkin))) return send(res, 400, { error: 'Valid room, check-in and check-out dates are required' });
    try {
      const bookingUrl = process.env.BOOKING_SERVICE_URL || 'http://booking-service:3000';
      const response = await fetch(`${bookingUrl}/internal/availability?room=${encodeURIComponent(room.id)}&checkin=${encodeURIComponent(checkin)}&checkout=${encodeURIComponent(checkout)}`);
      if (!response.ok) throw new Error('Booking service unavailable');
      const result = await response.json();
      return send(res, 200, { room: room.id, inventory: room.quantity, available: result.available });
    } catch {
      return send(res, 503, { error: 'Availability service temporarily unavailable' });
    }
  }
  return send(res, 404, { error: 'Route not found' });
}
if (require.main === module) createServer(handler).listen(Number(process.env.PORT || 3002), '0.0.0.0', () => console.log('hotel-service listening'));
module.exports = { handler, rooms };
