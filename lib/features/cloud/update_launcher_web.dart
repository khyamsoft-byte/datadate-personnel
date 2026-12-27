import 'dart:js_interop';

@JS('window.open')
external void _windowOpen(JSString url, JSString target);

@JS('window.location.href')
external set _locationHref(JSString url);

@JS('window.location.href')
external JSString get _locationHrefGet;

/// در وب لینک دانلود در همان زبانه باز می‌شود تا نسخه جدید بارگذاری شود.
Future<bool> openExternalUrl(String url) async {
  _windowOpen(url.toJS, '_self'.toJS);
  return true;
}

/// بارگذاری مجدد با پارامتر نسخه برای دورزدن کش مرورگر و GitHub Pages.
void reloadPage([String? version]) {
  final current = Uri.parse(_locationHrefGet.toDart);
  final params = Map<String, String>.from(current.queryParameters);
  params['v'] = version ?? DateTime.now().millisecondsSinceEpoch.toString();
  _locationHref = current.replace(queryParameters: params).toString().toJS;
}
