(function () {
  'use strict';

  function result(supported, permission, messageFa, subscriptionJson) {
    return JSON.stringify({
      supported: supported,
      permission: permission,
      messageFa: messageFa,
      subscriptionJson: subscriptionJson || null,
    });
  }

  function supported() {
    return 'Notification' in window && 'serviceWorker' in navigator && 'PushManager' in window;
  }

  function permission() {
    return supported() ? Notification.permission : 'unsupported';
  }

  async function registration() {
    return navigator.serviceWorker.register('datadate-push-sw.js', { scope: './' });
  }

  function urlBase64ToUint8Array(base64String) {
    var padding = '='.repeat((4 - (base64String.length % 4)) % 4);
    var base64 = (base64String + padding).replace(/-/g, '+').replace(/_/g, '/');
    var rawData = window.atob(base64);
    var outputArray = new Uint8Array(rawData.length);
    for (var i = 0; i < rawData.length; ++i) {
      outputArray[i] = rawData.charCodeAt(i);
    }
    return outputArray;
  }

  async function currentSubscriptionJson() {
    if (!supported() || Notification.permission !== 'granted') return null;
    try {
      var reg = await registration();
      var sub = await reg.pushManager.getSubscription();
      return sub ? JSON.stringify(sub.toJSON()) : null;
    } catch (e) {
      return null;
    }
  }

  window.DataDatePush = {
    status: async function () {
      if (!supported()) {
        return result(false, 'unsupported', 'این مرورگر اعلان فشاری وب را پشتیبانی نمی‌کند؛ اعلان‌های داخل برنامه فعال‌اند.');
      }
      var sub = await currentSubscriptionJson();
      var p = permission();
      return result(
        true,
        p,
        p === 'granted'
          ? (sub ? 'مجوز داده شده و این مرورگر برای پوش ثبت شده است.' : 'مجوز داده شده؛ برای ثبت پوش، کلید عمومی VAPID لازم است.')
          : p === 'denied'
            ? 'مجوز اعلان در مرورگر رد شده است؛ از تنظیمات سایت مرورگر آن را فعال کنید.'
            : 'هنوز مجوز اعلان گرفته نشده است.',
        sub
      );
    },

    requestPermission: async function (vapidPublicKey) {
      if (!supported()) {
        return result(false, 'unsupported', 'این مرورگر اعلان فشاری وب را پشتیبانی نمی‌کند.');
      }
      var p = await Notification.requestPermission();
      if (p !== 'granted') {
        return result(true, p, p === 'denied'
          ? 'مجوز اعلان رد شد؛ از تنظیمات سایت مرورگر می‌توانید آن را فعال کنید.'
          : 'مجوز اعلان هنوز داده نشده است.');
      }
      var reg = await registration();
      if (!vapidPublicKey) {
        return result(true, p, 'مجوز اعلان داده شد؛ اعلان آزمایشی محلی کار می‌کند، اما برای پوش سروری کلید عمومی VAPID باید در بیلد تنظیم شود.');
      }
      try {
        var existing = await reg.pushManager.getSubscription();
        var sub = existing || await reg.pushManager.subscribe({
          userVisibleOnly: true,
          applicationServerKey: urlBase64ToUint8Array(vapidPublicKey),
        });
        return result(true, p, 'این مرورگر برای اعلان فشاری ثبت شد.', JSON.stringify(sub.toJSON()));
      } catch (e) {
        return result(true, p, 'مجوز داده شد، اما ثبت اشتراک پوش ممکن نشد؛ کلید VAPID و HTTPS را بررسی کنید.');
      }
    },

    showLocal: async function (title, body, route) {
      if (!supported() || Notification.permission !== 'granted') {
        return result(supported(), permission(), 'مجوز اعلان فعال نیست.');
      }
      var reg = await registration();
      await reg.showNotification(title, {
        body: body,
        icon: 'icons/Icon-192.png',
        badge: 'favicon.png',
        dir: 'rtl',
        lang: 'fa',
        data: { route: route || '/dashboard' },
      });
      return result(true, 'granted', 'اعلان آزمایشی فرستاده شد.');
    },
  };
})();
