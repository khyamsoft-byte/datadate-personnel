/* DataDate Web Push service worker.
   Payload contract from the server:
   { "title": "...", "body": "...", "route": "/checks", "tag": "check-123" }
   The private VAPID key stays on the server (Supabase Edge Function). */
'use strict';

self.addEventListener('install', function (event) {
  event.waitUntil(self.skipWaiting());
});

self.addEventListener('activate', function (event) {
  event.waitUntil(self.clients.claim());
});

self.addEventListener('push', function (event) {
  var payload = {};
  try {
    payload = event.data ? event.data.json() : {};
  } catch (e) {
    payload = { body: event.data ? event.data.text() : '' };
  }
  var title = payload.title || 'دیتادیت';
  var options = {
    body: payload.body || 'یک اعلان تازه دارید.',
    icon: 'icons/Icon-192.png',
    badge: 'favicon.png',
    dir: 'rtl',
    lang: 'fa',
    tag: payload.tag || 'datadate',
    renotify: Boolean(payload.tag),
    data: { route: payload.route || '/dashboard' },
  };
  event.waitUntil(self.registration.showNotification(title, options));
});

self.addEventListener('notificationclick', function (event) {
  event.notification.close();
  var route = (event.notification.data && event.notification.data.route) || '/dashboard';
  var target = new URL(route.replace(/^\//, ''), self.registration.scope).href;
  event.waitUntil(
    self.clients.matchAll({ type: 'window', includeUncontrolled: true }).then(function (clients) {
      for (var i = 0; i < clients.length; i++) {
        var client = clients[i];
        if ('focus' in client) {
          if ('navigate' in client) client.navigate(target);
          return client.focus();
        }
      }
      return self.clients.openWindow(target);
    })
  );
});

/* DataDate PWA offline cache (same worker as push, one registration).
   First online load caches the app shell and runtime assets; later
   loads work offline. version.json stays network-only so update
   checks are never masked by the cache. */
var PWA_CACHE = 'datadate-pwa-v4';
var PWA_SHELL = [
  './',
  'index.html',
  'manifest.json',
  'favicon.png',
  'icons/Icon-192.png',
  'icons/Icon-512.png',
  'push-bridge.js',
  'tinyasr-bridge.js',
];

self.addEventListener('install', function (event) {
  event.waitUntil(
    caches.open(PWA_CACHE).then(function (cache) {
      return cache.addAll(PWA_SHELL).catch(function () {});
    })
  );
});

self.addEventListener('activate', function (event) {
  event.waitUntil(
    caches.keys().then(function (keys) {
      return Promise.all(keys.map(function (key) {
        return key.indexOf('datadate-pwa-') === 0 && key !== PWA_CACHE
          ? caches.delete(key)
          : Promise.resolve(false);
      }));
    })
  );
});

self.addEventListener('fetch', function (event) {
  var request = event.request;
  if (request.method !== 'GET') return;
  var url = new URL(request.url);
  if (url.origin !== self.location.origin) return;
  if (url.pathname.endsWith('version.json')) return; // network-only

  function refresh() {
    return fetch(request).then(function (response) {
      if (response && response.ok) {
        var copy = response.clone();
        caches.open(PWA_CACHE).then(function (cache) {
          cache.put(request.mode === 'navigate' ? 'index.html' : request, copy);
        });
      }
      return response;
    });
  }

  if (request.mode === 'navigate') {
    // Repeat loads open instantly from the cached shell and refresh it
    // in the background; version.json (network-only) still decides
    // which build's bootstrap/main to load, so updates are not masked.
    event.respondWith(
      caches.match('index.html', { ignoreSearch: true }).then(function (cached) {
        var network = refresh().catch(function () { return cached; });
        return cached || network;
      })
    );
    return;
  }

  // Engine/icon assets never change under the same URL: serve from
  // cache with NO background network fetch. Versioned app files
  // (flutter_bootstrap.js / main.dart.js with ?v=) are NOT immutable:
  // the build id can stay the same across deploys, so they are served
  // instantly from cache and revalidated in the background (the
  // browser sends a conditional request, so an unchanged file costs
  // a tiny 304) and the next load always gets the freshest deploy.
  var immutable =
    url.pathname.indexOf('/canvaskit/') !== -1 ||
    url.pathname.indexOf('/icons/') !== -1 ||
    url.pathname.endsWith('favicon.png');

  event.respondWith(
    caches.match(request, { ignoreSearch: false }).then(function (cached) {
      if (cached && immutable) return cached;
      var network = refresh().catch(function () { return cached; });
      return cached || network;
    })
  );
});
