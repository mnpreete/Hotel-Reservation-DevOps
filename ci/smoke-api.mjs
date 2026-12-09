// Staging-only API lifecycle. No credentials or tokens are logged.
import assert from 'node:assert/strict';
import { randomUUID } from 'node:crypto';
if (process.env.SMOKE_TEST_ALLOW_WRITE !== '1') throw new Error('Use a disposable authorised environment.');
const base = process.env.SMOKE_BASE_URL?.replace(/\/$/, '');
if (!base) throw new Error('Set SMOKE_BASE_URL');
let token, bookingId;
const email = 'ci-'+randomUUID()+'@example.com';
const password = 'CI-'+randomUUID()+'-a1';
const date = offset => new Date(Date.now() + offset * 86400000).toISOString().slice(0,10);
async function api(path, method='GET', body) {
  const res = await fetch(base+path, { method, signal: AbortSignal.timeout(15000),
    headers: {'Content-Type':'application/json', ...(token ? {Authorization:'Bearer '+token} : {})},
    ...(body ? {body:JSON.stringify(body)} : {}) });
  if (!res.ok) throw new Error(method+' '+path+': HTTP '+res.status);
  const raw = await res.text();
  return raw ? JSON.parse(raw) : {};
}
function records(response) {
  const list = Array.isArray(response) ? response : response.bookings;
  assert.ok(Array.isArray(list), 'Expected booking list'); return list;
}
try {
  const catalogue = await api('/api/hotels/rooms');
  assert.ok(Array.isArray(catalogue) || Array.isArray(catalogue.rooms), 'Expected catalogue');
  await api('/api/users/register','POST',{name:'CI Guest',email,password,phone:'+447700900123'});
  token=(await api('/api/users/login','POST',{email,password})).token;
  assert.ok(token,'Missing access token');
  await api('/api/users/me');
  await api('/api/hotels/availability?room=standard&checkin='+date(30)+'&checkout='+date(32));
  const created=await api('/api/bookings','POST',{room:'standard',checkin:date(30),checkout:date(32),guests:2,requests:'CI smoke test'});
  bookingId=created.booking?.id;
  assert.ok(bookingId,'Missing booking ID');
  assert.ok(records(await api('/api/bookings')).some(b=>b.id===bookingId));
  await api('/api/bookings/'+encodeURIComponent(bookingId),'PUT',{guests:1,checkin:date(31),checkout:date(33)});
  assert.equal(Number(records(await api('/api/bookings')).find(b=>b.id===bookingId)?.guests),1);
  await api('/api/bookings/'+encodeURIComponent(bookingId),'DELETE');
  const cancelled=records(await api('/api/bookings')).find(b=>b.id===bookingId);
  assert.ok(cancelled && String(cancelled.status).toLowerCase()==='cancelled','Cancellation not verified');
  bookingId=undefined;
  console.log('API lifecycle checks passed: catalogue, register, login, create, read, update, cancel');
} finally {
  // Test accounts require periodic staging cleanup.
  if (bookingId) await api('/api/bookings/'+encodeURIComponent(bookingId),'DELETE').catch(()=>console.error('Cleanup requires operator review'));
}
