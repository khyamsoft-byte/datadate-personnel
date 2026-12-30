import 'dart:async';

/// جلوگیری از اجرای هم‌زمان درخواست‌های یکسان و اعمال پاسخ‌های قدیمی.
///
/// - اگر درخواستی با همان [key] در حال اجراست، همان Future برگردانده
///   می‌شود و کار دوباره شروع نمی‌شود.
/// - درخواست با کلید متفاوت، نسل قبلی را باطل می‌کند؛ پاسخ دیررسیدهٔ
///   نسل قبلی با [isCurrent] رد می‌شود و نباید وضعیت را بازنویسی کند.
/// - [invalidate] برای تغییر داده/حذف Provider است تا نتیجهٔ در حال
///   اجرا دیگر معتبر شمرده نشود و درخواست بعدی واقعاً اجرا شود.
class AsyncLoadGuard {
  int _generation = 0;
  Object? _inFlightKey;
  Future<void>? _inFlight;
  bool _disposed = false;

  int get generation => _generation;
  bool get isDisposed => _disposed;

  bool isCurrent(int generation) => !_disposed && generation == _generation;

  /// اجرای [task] با یکی‌کردن درخواست هم‌کلید در حال اجرا.
  ///
  /// [force] برای بعد از تغییر داده است: درخواست قبلی باطل و کار
  /// تازه شروع می‌شود، حتی اگر کلید یکی باشد.
  Future<void> run(
    Object key,
    Future<void> Function(int generation) task, {
    bool force = false,
  }) {
    if (_disposed) return Future<void>.value();
    final inFlight = _inFlight;
    if (!force && inFlight != null && _inFlightKey == key) {
      return inFlight;
    }
    final generation = ++_generation;
    late final Future<void> future;
    future = Future<void>.sync(() => task(generation)).whenComplete(() {
      if (identical(_inFlight, future)) {
        _inFlight = null;
        _inFlightKey = null;
      }
    });
    _inFlightKey = key;
    _inFlight = future;
    return future;
  }

  /// باطل‌کردن پاسخ در حال اجرا بدون شروع درخواست تازه.
  void invalidate() {
    _generation++;
    _inFlight = null;
    _inFlightKey = null;
  }

  void dispose() {
    _disposed = true;
    invalidate();
  }
}
