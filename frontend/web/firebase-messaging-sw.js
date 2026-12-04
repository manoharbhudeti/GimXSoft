/* GIMXSOFT Firebase Cloud Messaging Service Worker
 * Handles background web push notifications and deep-link click routing.
 * Public Firebase Web SDK configuration is resolved at runtime from /api/notifications/client-config
 * or URL query parameters — never embed service account credentials here.
 */
importScripts('https://www.gstatic.com/firebasejs/10.14.1/firebase-app-compat.js');
importScripts('https://www.gstatic.com/firebasejs/10.14.1/firebase-messaging-compat.js');

let messagingInitialized = false;

async function ensureMessagingInitialized() {
  if (messagingInitialized) return;
  try {
    const url = new URL(self.location.href);
    let config = null;

    const encodedConfig = url.searchParams.get('config');
    if (encodedConfig) {
      config = JSON.parse(decodeURIComponent(encodedConfig));
    } else {
      const resp = await fetch('/api/notifications/client-config', { cache: 'no-store' });
      if (resp.ok) {
        const data = await resp.json();
        if (data && data.isConfigured && data.apiKey && data.projectId && data.messagingSenderId && data.appId) {
          config = {
            apiKey: data.apiKey,
            authDomain: data.authDomain || `${data.projectId}.firebaseapp.com`,
            projectId: data.projectId,
            storageBucket: data.storageBucket || `${data.projectId}.firebasestorage.app`,
            messagingSenderId: data.messagingSenderId,
            appId: data.appId,
          };
        }
      }
    }

    if (config && firebase.apps.length === 0) {
      firebase.initializeApp(config);
      const messaging = firebase.messaging();
      messaging.onBackgroundMessage((payload) => {
        const title = payload.notification?.title || payload.data?.title || 'GIMXSOFT Notification';
        const body = payload.notification?.body || payload.data?.body || '';
        const deepLink = payload.data?.deepLink || '/member/notifications';
        const options = {
          body: body,
          icon: payload.notification?.image || '/icons/Icon-192.png',
          badge: '/icons/Icon-192.png',
          data: {
            deepLink: deepLink,
            notificationId: payload.data?.notificationId || '',
            category: payload.data?.category || 'CustomNotification',
          },
        };
        return self.registration.showNotification(title, options);
      });
      messagingInitialized = true;
    }
  } catch (err) {
    // Non-fatal: web app can still operate while Firebase Web credentials await configuration.
    console.warn('[GIMXSOFT SW] Firebase initialization deferred:', err && err.message ? err.message : err);
  }
}

self.addEventListener('activate', (event) => {
  event.waitUntil(ensureMessagingInitialized());
});

self.addEventListener('message', (event) => {
  if (event.data && event.data.type === 'GIMXSOFT_INIT_FIREBASE' && event.data.config) {
    try {
      if (firebase.apps.length === 0) {
        firebase.initializeApp(event.data.config);
        firebase.messaging();
        messagingInitialized = true;
      }
    } catch (_) {}
  }
});

self.addEventListener('notificationclick', (event) => {
  event.notification.close();
  const deepLink = (event.notification.data && event.notification.data.deepLink) || '/member/notifications';
  const safePath = typeof deepLink === 'string' && deepLink.startsWith('/') ? deepLink : '/member/notifications';
  event.waitUntil(
    clients.matchAll({ type: 'window', includeUncontrolled: true }).then((windowClients) => {
      for (const client of windowClients) {
        if ('focus' in client) {
          client.navigate(safePath);
          return client.focus();
        }
      }
      if (clients.openWindow) {
        return clients.openWindow(safePath);
      }
    })
  );
});
