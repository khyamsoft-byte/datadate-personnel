import 'dart:js_interop';

@JS('window.open')
external void _windowOpen(JSString url, JSString target);

@JS('window.location.reload')
external void _locationReload();

/// در وب لینک دانلود در همان زبانه باز می‌شود تا نسخه جدید بارگذاری شود.
Future<bool> openExternalUrl(String url) async {
  _windowOpen(url.toJS, '_self'.toJS);
  return true;
}

/// بارگذاری مجدد صفحه وب برای گرفتن نسخه تازه.
void reloadPage() => _locationReload();
