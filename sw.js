// Compatibility shim: remove an obsolete service-worker registration.
// This file does not register a worker or enable offline caching.
self.addEventListener('install', () => {
  self.skipWaiting();
});

self.addEventListener('activate', event => {
  event.waitUntil(self.registration.unregister());
});
