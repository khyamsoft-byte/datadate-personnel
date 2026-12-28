import 'dart:convert';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'push_platform_stub.dart';

export 'push_platform_stub.dart' show PushPlatformStatus;

/// پل وب به `window.DataDatePush` در web/push-bridge.js.
/// مجوز مرورگر، ثبت سرویس‌ورکر و اشتراک Web Push با کلید عمومی
/// VAPID انجام می‌شود؛ کلید خصوصی هرگز وارد کلاینت نمی‌شود.
class PushPlatform {
  const PushPlatform._();

  static JSObject? get _bridge {
    if (!globalContext.hasProperty('DataDatePush'.toJS).toDart) return null;
    return globalContext.getProperty('DataDatePush'.toJS) as JSObject?;
  }

  static Future<PushPlatformStatus> _call(
    String method, [
    List<JSAny?> args = const [],
  ]) async {
    final bridge = _bridge;
    if (bridge == null) {
      return const PushPlatformStatus(
        supported: false,
        permission: 'unsupported',
        messageFa: 'پل اعلان مرورگر بارگذاری نشده است؛ صفحه را تازه‌سازی کنید.',
      );
    }
    try {
      final promise =
          bridge.callMethodVarArgs(method.toJS, args) as JSPromise<JSString>;
      final raw = (await promise.toDart).toDart;
      final json = jsonDecode(raw) as Map<String, dynamic>;
      return PushPlatformStatus(
        supported: json['supported'] == true,
        permission: json['permission']?.toString() ?? 'unsupported',
        messageFa: json['messageFa']?.toString() ?? '',
        subscriptionJson: json['subscriptionJson']?.toString(),
      );
    } catch (_) {
      return const PushPlatformStatus(
        supported: false,
        permission: 'unsupported',
        messageFa:
            'بررسی اعلان مرورگر ممکن نشد؛ مرورگر یا تنظیمات حریم خصوصی را بررسی کنید.',
      );
    }
  }

  static Future<PushPlatformStatus> status() => _call('status');

  static Future<PushPlatformStatus> requestPermission({
    required String vapidPublicKey,
  }) => _call('requestPermission', [vapidPublicKey.toJS]);

  static Future<bool> showLocal({
    required String title,
    required String body,
    String route = '/dashboard',
  }) async {
    final result = await _call('showLocal', [
      title.toJS,
      body.toJS,
      route.toJS,
    ]);
    return result.granted;
  }
}
