/*
 * Aurelia API client.
 * The existing coursework UI is retained in localStorage demo mode so its
 * appearance and current interactions remain unchanged. These methods are
 * the supported HTTP interface for the backend integration phase.
 */
(function (global) {
  'use strict';
  const baseUrl = '/api';
  async function request(path, options = {}) {
    const token = global.localStorage && global.localStorage.getItem('aureliaApiToken');
    const response = await fetch(`${baseUrl}${path}`, {
      ...options,
      headers: {
        'content-type': 'application/json',
        ...(token ? { authorization: `Bearer ${token}` } : {}),
        ...(options.headers || {})
      }
    });
    const data = response.status === 204 ? {} : await response.json();
    if (!response.ok) throw new Error(data.error || `API request failed (${response.status})`);
    return data;
  }
  const api = {
    health: async () => {
      const checks = await Promise.all([request('/users/health'), request('/hotels/health'), request('/bookings/health')]);
      return { status: 'ok', services: checks };
    },
    register: async (user) => {
      const result = await request('/users/register', { method: 'POST', body: JSON.stringify(user) });
      global.localStorage.setItem('aureliaApiToken', result.token);
      return result.user;
    },
    login: async (credentials) => {
      const result = await request('/users/login', { method: 'POST', body: JSON.stringify(credentials) });
      global.localStorage.setItem('aureliaApiToken', result.token);
      return result.user;
    },
    logout: () => global.localStorage.removeItem('aureliaApiToken'),
    me: () => request('/users/me'),
    rooms: () => request('/hotels/rooms'),
    availability: (room, checkin, checkout) => request(`/hotels/availability?room=${encodeURIComponent(room)}&checkin=${encodeURIComponent(checkin)}&checkout=${encodeURIComponent(checkout)}`),
    bookings: () => request('/bookings'),
    createBooking: (booking) => request('/bookings', { method: 'POST', body: JSON.stringify(booking) }),
    updateBooking: (id, changes) => request(`/bookings/${encodeURIComponent(id)}`, { method: 'PUT', body: JSON.stringify(changes) }),
    cancelBooking: (id) => request(`/bookings/${encodeURIComponent(id)}`, { method: 'DELETE' })
  };
  global.AureliaAPI = api;
  global.addEventListener('DOMContentLoaded', () => {
    api.health().then(() => { document.documentElement.dataset.apiStatus = 'available'; })
      .catch(() => { document.documentElement.dataset.apiStatus = 'unavailable'; });
  });
})(window);
