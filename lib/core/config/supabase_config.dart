import 'dart:convert';

/// تنظیمات اتصال ابری Supabase (اختیاری؛ برنامه بدون آن آفلاین کار می‌کند).
class SupabaseConfig {
  SupabaseConfig._();

  // ==========================================================================
  //  امیر، برای فعال‌کردن Supabase فقط همین دو مقدار زیر را پر کن:
  //
  //  ۱) hardcodedUrl: آدرس پروژه از داشبورد Supabase
  //     (دکمهٔ Connect یا Settings > API)، شبیه این نمونه:
  //         https://xxxxxxxxxxxx.supabase.co
  //
  //  ۲) hardcodedAnonKey: کلید «عمومی» پروژه از همان بخش
  //     (Project API keys): یا کلید publishable که با sb_publishable_
  //     شروع می‌شود، یا کلید anon قدیمی.
  //
  //  ⚠️ هشدار مهم: هرگز کلید service_role یا کلیدی که با sb_secret_
  //     شروع می‌شود را اینجا نگذار! آن‌ها کلید محرمانهٔ سرورند و اگر
  //     داخل برنامه باشند هر کسی می‌تواند به همهٔ داده‌ها دسترسی پیدا
  //     کند. چنین کلیدی عمداً رد می‌شود و اتصال ابری فعال نمی‌شود.
  //     کلید anon/publishable عمومی است و امنیت داده‌ها با قوانین
  //     Row Level Security (RLS) در خود Supabase تأمین می‌شود.
  //
  //  تا وقتی هر دو مقدار خالی ('') باشند، isConfigured برابر false است
  //  و برنامه بدون هیچ اتصال ابری، در حالت آفلاین بالا می‌آید.
  // ==========================================================================
  static const String hardcodedUrl = '';
  static const String hardcodedAnonKey = '';

  // مقادیر محیطی با --dart-define بر مقادیر بالا اولویت دارند؛ نمونه:
  //   flutter run --dart-define=SUPABASE_ENABLED=true \
  //     --dart-define=SUPABASE_URL=https://xxxx.supabase.co \
  //     --dart-define=SUPABASE_PUBLISHABLE_KEY=sb_publishable_...
  // (به‌جای SUPABASE_PUBLISHABLE_KEY می‌توان SUPABASE_ANON_KEY هم داد.)
  static const bool _enabledFromEnv = bool.fromEnvironment(
    'SUPABASE_ENABLED',
    defaultValue: false,
  );
  static const String _urlFromEnv = String.fromEnvironment('SUPABASE_URL');
  static const String _publishableKeyFromEnv = String.fromEnvironment(
    'SUPABASE_PUBLISHABLE_KEY',
  );
  static const String _anonKeyFromEnv = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
  );

  /// پرکردن هر دو مقدار hardcoded یعنی فعال‌کردن اتصال ابری؛
  /// در حالت محیطی (dart-define) باید SUPABASE_ENABLED=true هم داده شود.
  static bool get enabled =>
      _enabledFromEnv ||
      (hardcodedUrl.trim().isNotEmpty && hardcodedAnonKey.trim().isNotEmpty);

  /// آدرس مؤثر پروژه: اول dart-define، وگرنه مقدار hardcoded بالا.
  static String get url {
    final fromEnv = _urlFromEnv.trim();
    return fromEnv.isNotEmpty ? fromEnv : hardcodedUrl.trim();
  }

  /// کلید عمومی مؤثر (anon/publishable): اول dart-define، وگرنه hardcoded.
  static String get publishableKey {
    final fromEnv = _publishableKeyFromEnv.trim().isNotEmpty
        ? _publishableKeyFromEnv.trim()
        : _anonKeyFromEnv.trim();
    return fromEnv.isNotEmpty ? fromEnv : hardcodedAnonKey.trim();
  }

  /// نام دیگر [publishableKey] برای خوانایی (همان کلید عمومی anon).
  static String get anonKey => publishableKey;

  /// آیا اصلاً مقداری وارد شده است؟ (برای پیام خطای دقیق‌تر در سرویس)
  static bool get hasValues => url.isNotEmpty || publishableKey.isNotEmpty;

  /// فقط وقتی true است که اتصال فعال باشد، آدرس https معتبر باشد و
  /// کلید واقعاً از نوع عمومی anon/publishable باشد. با placeholderهای
  /// خالی همیشه false است؛ هیچ «موفقیت ساختگی» وجود ندارد.
  static bool get isConfigured =>
      enabled && isValidUrl(url) && isAnonOrPublishableKey(publishableKey);

  /// آدرس معتبر یعنی https با میزبان مشخص و بدون نام کاربری/رمز در خود آدرس.
  static bool isValidUrl(String value) {
    final parsed = Uri.tryParse(value.trim());
    return parsed != null &&
        parsed.scheme == 'https' &&
        parsed.host.isNotEmpty &&
        parsed.userInfo.isEmpty;
  }

  /// فقط کلید عمومی پذیرفته می‌شود:
  /// - publishable جدید با پیشوند sb_publishable_، یا
  /// - anon قدیمی (JWT با role برابر anon).
  /// کلیدهای sb_secret_ و service_role (حتی به شکل JWT) صریحاً رد می‌شوند.
  static bool isAnonOrPublishableKey(String value) {
    final key = value.trim();
    if (key.isEmpty) return false;

    final lower = key.toLowerCase();
    if (lower.startsWith('sb_secret_') ||
        lower.contains('sb_secret') ||
        lower.contains('service_role')) {
      return false;
    }

    if (key.startsWith('sb_publishable_')) {
      return key.length > 'sb_publishable_'.length;
    }

    // کلید anon قدیمی یک JWT سه‌بخشی است؛ نقش داخل بخش میانی (payload)
    // نوشته شده و برای service_role هم همین‌طور است، پس باید خوانده شود.
    final parts = key.split('.');
    if (parts.length != 3 || parts.any((part) => part.isEmpty)) return false;
    try {
      final payload = utf8.decode(
        base64Url.decode(base64Url.normalize(parts[1])),
      );
      final decoded = jsonDecode(payload);
      return decoded is Map && decoded['role'] == 'anon';
    } catch (_) {
      return false;
    }
  }
}
