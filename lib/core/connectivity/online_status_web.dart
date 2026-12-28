import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:flutter/foundation.dart';

/// وضعیت اتصال اینترنت در وب: `navigator.onLine` و رویدادهای
/// online/offline مرورگر؛ بدون هیچ درخواست شبکه‌ای اضافه.
class OnlineStatus {
  const OnlineStatus._();

  static final ValueNotifier<bool> isOnline = ValueNotifier<bool>(_read());
  static bool _listening = false;

  static bool _read() {
    try {
      final navigator = globalContext.getProperty('navigator'.toJS) as JSObject;
      return (navigator.getProperty('onLine'.toJS) as JSBoolean).toDart;
    } catch (_) {
      return true;
    }
  }

  static void ensureListening() {
    if (_listening) return;
    _listening = true;
    isOnline.value = _read();
    void update(JSAny? _) => isOnline.value = _read();
    globalContext.callMethodVarArgs('addEventListener'.toJS, [
      'online'.toJS,
      update.toJS,
    ]);
    globalContext.callMethodVarArgs('addEventListener'.toJS, [
      'offline'.toJS,
      update.toJS,
    ]);
  }
}
