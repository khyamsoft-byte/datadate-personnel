import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../config/supabase_config.dart';

/// Optional Supabase client lifecycle. The app remains usable when disabled
/// or when Supabase cannot be initialized.
class SupabaseService {
  SupabaseService._();

  static bool _initialized = false;

  static bool get isInitialized => _initialized;

  static SupabaseClient? get client =>
      _initialized ? Supabase.instance.client : null;

  /// مقداردهی کلاینت Supabase. اگر تنظیمات کامل و معتبر نباشد
  /// (از جمله وقتی placeholderهای hardcoded هنوز خالی‌اند یا کلید
  /// محرمانهٔ service_role/sb_secret_ وارد شده باشد) بدون هیچ تلاشی
  /// برای اتصال، false برمی‌گرداند و برنامه آفلاین ادامه می‌دهد.
  static Future<bool> initialize() async {
    if (_initialized) return true;

    if (!SupabaseConfig.isConfigured) {
      debugPrint(
        SupabaseConfig.hasValues
            ? '[DataDate] Supabase config is incomplete or rejected '
                  '(https URL + anon/publishable key only; never '
                  'service_role/sb_secret_); using local دیتادیت data.'
            : '[DataDate] Supabase not configured; using local دیتادیت data.',
      );
      return false;
    }

    try {
      await Supabase.initialize(
        url: SupabaseConfig.url,
        publishableKey: SupabaseConfig.publishableKey,
      );
      _initialized = true;
      debugPrint('[DataDate] Supabase client initialized (network is lazy).');
      return true;
    } catch (error, stackTrace) {
      // اگر جای دیگری (مثلاً SupabaseConfigStore) زودتر مقداردهی کرده
      // باشد، همان کلاینت موجود معتبر است.
      try {
        Supabase.instance.client;
        _initialized = true;
        return true;
      } catch (_) {
        _initialized = false;
        debugPrint(
          '[DataDate] Supabase initialization failed; offline mode stays active: $error',
        );
        debugPrintStack(stackTrace: stackTrace);
        return false;
      }
    }
  }
}
