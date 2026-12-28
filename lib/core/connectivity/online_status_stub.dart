import 'package:flutter/foundation.dart';

/// وضعیت اتصال اینترنت؛ در وب از رویدادهای مرورگر خوانده می‌شود و
/// در بقیهٔ پلتفرم‌ها آنلاین فرض می‌شود تا بنر آفلاین جعلی نیاید.
class OnlineStatus {
  const OnlineStatus._();

  static final ValueNotifier<bool> isOnline = ValueNotifier<bool>(true);

  static void ensureListening() {}
}
