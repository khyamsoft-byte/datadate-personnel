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
