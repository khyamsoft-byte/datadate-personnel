import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:hugeicons/hugeicons.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../app/theme/app_palette.dart';
import '../../app/theme/app_tokens.dart';
import '../../core/utils/fa_num.dart';

/// وضعیت اتصال ابری.
enum CloudConnectionStatus {
  /// هنوز URL/کلید وارد نشده است.
  notConfigured,

  /// تنظیمات ذخیره شده ولی تست اتصال انجام نشده است.
  configured,

  /// کلاینت مقداردهی و سرور پاسخ‌گو است.
  connected,

  /// خطا در اتصال یا مقداردهی.
  error,
}

extension CloudConnectionStatusFa on CloudConnectionStatus {
  String get labelFa => switch (this) {
    CloudConnectionStatus.notConfigured => 'تنظیم نشده',
    CloudConnectionStatus.configured => 'ذخیره شده، تست نشده',
    CloudConnectionStatus.connected => 'متصل',
    CloudConnectionStatus.error => 'خطای اتصال',
  };
}

/// ذخیره و مدیریت تنظیمات Supabase (URL در SharedPreferences،
/// کلید anon/publishable در حافظه امن دستگاه).
///
/// استفاده بدون نیاز به سیم‌کشی Provider:
/// `SupabaseConfigStore.instance` — یا می‌توان همین نمونه را در
/// MultiProvider هم ثبت کرد.
class SupabaseConfigStore extends ChangeNotifier {
  SupabaseConfigStore._();

  static final SupabaseConfigStore instance = SupabaseConfigStore._();

  static const String _urlKey = 'cloud_supabase_url';
  static const String _anonKeyKey = 'cloud_supabase_anon_key';
  static const String _updateEndpointKey = 'cloud_update_endpoint_url';

  final FlutterSecureStorage _secure = const FlutterSecureStorage();

  String _url = '';
  String _anonKey = '';
  String _updateEndpointUrl = '';
  bool _loaded = false;
  bool _initialized = false;
  bool _needsRestart = false;
  CloudConnectionStatus _status = CloudConnectionStatus.notConfigured;
  String? _lastErrorFa;
  DateTime? _lastCheckedAt;

  String get url => _url;
  String get updateEndpointUrl => _updateEndpointUrl;
  bool get loaded => _loaded;
  bool get isInitialized => _initialized;

  /// اگر تنظیمات بعد از مقداردهی اولیه عوض شود، Supabase فقط با
  /// راه‌اندازی مجدد اپ با تنظیمات جدید بالا می‌آید.
  bool get needsRestart => _needsRestart;
  CloudConnectionStatus get status => _status;
  String? get lastErrorFa => _lastErrorFa;
  DateTime? get lastCheckedAt => _lastCheckedAt;

  bool get hasConfig => _url.isNotEmpty && _anonKey.isNotEmpty;

  /// کلید ماسک‌شده برای نمایش (هرگز کلید کامل نمایش داده نمی‌شود).
  String get maskedKey {
    if (_anonKey.length <= 8) return _anonKey.isEmpty ? '—' : '••••';
    return '${_anonKey.substring(0, 6)}••••${_anonKey.substring(_anonKey.length - 4)}';
  }

  /// کلاینت فعال Supabase یا null اگر مقداردهی نشده باشد.
  SupabaseClient? get client {
    if (!_initialized) return null;
    try {
      return Supabase.instance.client;
    } catch (_) {
      return null;
    }
  }

  bool get isSignedIn => client?.auth.currentUser != null;
  String? get currentUserEmail => client?.auth.currentUser?.email;
  String? get currentUserId => client?.auth.currentUser?.id;

  /// خواندن تنظیمات ذخیره‌شده (یک‌بار در شروع صفحه‌های ابری صدا زده شود).
  Future<void> load() async {
    if (_loaded) return;
    final prefs = await SharedPreferences.getInstance();
    _url = prefs.getString(_urlKey) ?? '';
    _updateEndpointUrl = prefs.getString(_updateEndpointKey) ?? '';
    try {
      _anonKey =
          await _secure
              .read(key: _anonKeyKey)
              .timeout(const Duration(seconds: 2)) ??
          '';
    } catch (_) {
      _anonKey = '';
    }
    _loaded = true;
    if (hasConfig && _status == CloudConnectionStatus.notConfigured) {
      _status = CloudConnectionStatus.configured;
    }
    notifyListeners();
  }

  /// اعتبارسنجی فارسی ورودی‌ها؛ null یعنی معتبر.
  static String? validateUrl(String value) {
    final v = value.trim();
    if (v.isEmpty) return 'آدرس سرور را وارد کنید.';
    final uri = Uri.tryParse(v);
    if (uri == null || uri.host.isEmpty) {
      return 'آدرس سرور معتبر نیست. نمونه: https://xxxx.supabase.co';
    }
    if (uri.scheme != 'https') return 'آدرس سرور باید با https شروع شود.';
    return null;
  }

  static String? validateAnonKey(String value) {
    final v = value.trim();
    if (v.isEmpty) return 'کلید عمومی (anon / publishable) را وارد کنید.';
    if (v.length < 20) {
      return 'کلید واردشده خیلی کوتاه است؛ کلید کامل را کپی کنید.';
    }
    if (v.contains('service_role') || v.startsWith('sb_secret_')) {
      return 'این کلید محرمانه سرور است! فقط کلید عمومی anon/publishable را وارد کنید.';
    }
    return null;
  }

  /// ذخیره تنظیمات و تلاش برای مقداردهی کلاینت.
  /// خروجی: پیام فارسی نتیجه (موفق یا خطا).
  Future<String> save({
    required String url,
    required String anonKey,
    String updateEndpointUrl = '',
  }) async {
    final cleanUrl = url.trim().replaceAll(RegExp(r'/+$'), '');
    final cleanKey = anonKey.trim();
    final urlError = validateUrl(cleanUrl);
    if (urlError != null) return urlError;
    final keyError = validateAnonKey(cleanKey);
    if (keyError != null) return keyError;

    final changed = cleanUrl != _url || cleanKey != _anonKey;
    _url = cleanUrl;
    _anonKey = cleanKey;
    _updateEndpointUrl = updateEndpointUrl.trim();

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_urlKey, _url);
    await prefs.setString(_updateEndpointKey, _updateEndpointUrl);
    await _secure.write(key: _anonKeyKey, value: _anonKey);

    if (_initialized && changed) {
      _needsRestart = true;
      _status = CloudConnectionStatus.configured;
      notifyListeners();
      return 'تنظیمات ذخیره شد. برای اعمال سرور جدید، برنامه را یک‌بار ببندید و دوباره باز کنید.';
    }
    final ok = await initializeIfConfigured();
    return ok
        ? 'تنظیمات ذخیره و اتصال ابری برقرار شد.'
        : (_lastErrorFa ?? 'تنظیمات ذخیره شد ولی اتصال برقرار نشد.');
  }

  /// پاک‌کردن تنظیمات ابری از دستگاه.
  Future<void> clear() async {
    _url = '';
    _anonKey = '';
    _updateEndpointUrl = '';
    _status = CloudConnectionStatus.notConfigured;
    _lastErrorFa = null;
    if (_initialized) _needsRestart = true;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_urlKey);
    await prefs.remove(_updateEndpointKey);
    try {
      await _secure.delete(key: _anonKeyKey);
    } catch (_) {
      /* حافظه امن در دسترس نیست */
    }
    notifyListeners();
  }

  /// مقداردهی Supabase اگر تنظیمات موجود باشد. فقط یک‌بار در عمر اپ.
  Future<bool> initializeIfConfigured() async {
    await load();
    if (!hasConfig) {
      _status = CloudConnectionStatus.notConfigured;
      notifyListeners();
      return false;
    }
    if (_initialized) return true;
    try {
      await Supabase.initialize(url: _url, publishableKey: _anonKey);
      _initialized = true;
      _status = CloudConnectionStatus.configured;
      _lastErrorFa = null;
      notifyListeners();
      return true;
    } catch (e) {
      // اگر قبلاً (مثلاً در main) مقداردهی شده باشد، کلاینت موجود معتبر است.
      try {
        Supabase.instance.client;
        _initialized = true;
        _status = CloudConnectionStatus.configured;
        notifyListeners();
        return true;
      } catch (_) {
        _status = CloudConnectionStatus.error;
        _lastErrorFa = cloudErrorFa(e);
        notifyListeners();
        return false;
      }
    }
  }

  /// تست زنده اتصال به سرور (بدون نیاز به ورود کاربر).
  /// خروجی: (موفق؟، پیام فارسی)
  Future<(bool, String)> testConnection() async {
    await load();
    if (!hasConfig) {
      return (false, 'ابتدا آدرس سرور و کلید عمومی را وارد و ذخیره کنید.');
    }
    try {
      final uri = Uri.parse('$_url/auth/v1/health');
      final res = await http
          .get(
            uri,
            headers: {'apikey': _anonKey, 'Authorization': 'Bearer $_anonKey'},
          )
          .timeout(const Duration(seconds: 12));
      _lastCheckedAt = DateTime.now();
      if (res.statusCode >= 200 && res.statusCode < 300) {
        await initializeIfConfigured();
        _status = CloudConnectionStatus.connected;
        _lastErrorFa = null;
        notifyListeners();
        return (true, 'اتصال به سرور ابری برقرار است.');
      }
      if (res.statusCode == 401 || res.statusCode == 403) {
        _status = CloudConnectionStatus.error;
        _lastErrorFa =
            'کلید عمومی پذیرفته نشد؛ کلید anon/publishable پروژه را بررسی کنید.';
        notifyListeners();
        return (false, _lastErrorFa!);
      }
      _status = CloudConnectionStatus.error;
      _lastErrorFa =
          'سرور پاسخ نامعتبر داد (کد ${res.statusCode}). آدرس پروژه را بررسی کنید.';
      notifyListeners();
      return (false, _lastErrorFa!);
    } on TimeoutException {
      _status = CloudConnectionStatus.error;
      _lastErrorFa =
          'سرور در زمان مناسب پاسخ نداد؛ اینترنت را بررسی و دوباره تلاش کنید.';
      notifyListeners();
      return (false, _lastErrorFa!);
    } catch (e) {
      _status = CloudConnectionStatus.error;
      _lastErrorFa = cloudErrorFa(e);
      notifyListeners();
      return (false, _lastErrorFa!);
    }
  }
}

/// تبدیل خطاهای Supabase/شبکه به پیام فارسی دوستانه.
String cloudErrorFa(Object error) {
  if (error is TimeoutException) {
    return 'پاسخی از سرور نیامد؛ اینترنت را بررسی و دوباره تلاش کنید.';
  }
  if (error is AuthException) {
    final m = error.message.toLowerCase();
    if (m.contains('invalid login credentials')) {
      return 'ایمیل یا رمز عبور اشتباه است.';
    }
    if (m.contains('email not confirmed')) {
      return 'ایمیل هنوز تأیید نشده است؛ صندوق ورودی را بررسی کنید.';
    }
    if (m.contains('user already registered')) {
      return 'با این ایمیل قبلاً حساب ساخته شده است؛ وارد شوید.';
    }
    if (m.contains('password should be at least')) {
      return 'رمز عبور باید دست‌کم ۶ نویسه باشد.';
    }
    if (m.contains('token has expired') || m.contains('otp_expired')) {
      return 'کد یک‌بارمصرف منقضی شده است؛ کد جدید بگیرید.';
    }
    if (m.contains('invalid token') || m.contains('otp')) {
      return 'کد واردشده درست نیست؛ دوباره بررسی کنید.';
    }
    if (m.contains('rate limit') || m.contains('too many')) {
      return 'تلاش‌های زیادی انجام شده است؛ کمی صبر کنید و دوباره تلاش کنید.';
    }
    if (m.contains('network') || m.contains('failed to fetch')) {
      return 'ارتباط با سرور قطع شد؛ اینترنت را بررسی کنید.';
    }
    return 'خطای ورود: ${error.message}';
  }
  if (error is PostgrestException) {
    final m = error.message.toLowerCase();
    if (error.code == '42P01' || m.contains('does not exist')) {
      return 'جدول‌های ابری هنوز ساخته نشده‌اند؛ فایل schema.sql را در Supabase اجرا کنید.';
    }
    if (error.code == '42501' || m.contains('row-level security')) {
      return 'دسترسی به این داده مجاز نیست؛ عضویت شما در کسب‌وکار بررسی شود.';
    }
    if (error.code == '23505' || m.contains('duplicate')) {
      return 'این رکورد قبلاً ثبت شده است.';
    }
    if (m.contains('jwt') || m.contains('unauthorized')) {
      return 'نشست شما منقضی شده است؛ دوباره وارد شوید.';
    }
    return 'خطای سرور: ${error.message}';
  }
  final s = error.toString().toLowerCase();
  if (s.contains('socket') ||
      s.contains('failed host lookup') ||
      s.contains('connection') ||
      s.contains('failed to fetch')) {
    return 'اتصال اینترنت برقرار نیست؛ بعد از وصل‌شدن دوباره تلاش کنید.';
  }
  if (s.contains('not initialized') || s.contains('supabase')) {
    return 'اتصال ابری هنوز تنظیم نشده است؛ از تنظیمات ابری آن را فعال کنید.';
  }
  return 'خطای پیش‌بینی‌نشده رخ داد؛ دوباره تلاش کنید.';
}

// ---------------------------------------------------------------------------
// ویجت‌های مشترک صفحات ابری (بنر آفلاین، اسکلتون، خطا با تلاش مجدد، وضعیت)
// ---------------------------------------------------------------------------

/// بنر وضعیت آفلاین/آنلاین بالای صفحه‌های ابری.
class CloudOfflineBanner extends StatelessWidget {
  const CloudOfflineBanner({
    super.key,
    required this.store,
    this.queueCount = 0,
  });

  final SupabaseConfigStore store;
  final int queueCount;

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final (icon, text, color) = switch (store.status) {
      CloudConnectionStatus.connected => (
        HugeIcons.strokeRoundedWifi01,
        queueCount > 0
            ? 'آنلاین — ${FaNum.ofInt(queueCount)} تغییر در صف همگام‌سازی است.'
            : 'آنلاین — همه‌چیز همگام است.',
        pal.success,
      ),
      CloudConnectionStatus.error => (
        HugeIcons.strokeRoundedWifiOff01,
        'آفلاین — تغییرات روی دستگاه ذخیره و بعداً همگام می‌شوند.',
        pal.warning,
      ),
      CloudConnectionStatus.configured => (
        HugeIcons.strokeRoundedCloud,
        'اتصال ابری ذخیره شده؛ برای اطمینان «تست اتصال» را بزنید.',
        pal.info,
      ),
      CloudConnectionStatus.notConfigured => (
        HugeIcons.strokeRoundedCloudOff,
        'حالت آفلاین — اتصال ابری تنظیم نشده و داده‌ها فقط روی همین دستگاه‌اند.',
        pal.textMuted,
      ),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          HugeIcon(icon: icon, size: 18, color: color),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: pal.textPrimary,
                height: 1.6,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// اسکلتون بارگذاری ساده هم‌سبک با کارت‌های برنامه.
class CloudSkeleton extends StatelessWidget {
  const CloudSkeleton({super.key, this.rows = 3});

  final int rows;

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    Widget bar(double w, double h) => Container(
      width: w,
      height: h,
      decoration: BoxDecoration(
        color: pal.surfaceAlt,
        borderRadius: BorderRadius.circular(AppRadius.sm),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < rows; i++) ...[
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: pal.surface,
              borderRadius: BorderRadius.circular(AppRadius.lg),
              border: Border.all(color: pal.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                bar(140, 14),
                const SizedBox(height: 10),
                bar(double.infinity, 11),
                const SizedBox(height: 8),
                bar(200, 11),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],
      ],
    );
  }
}

/// نمایش خطای فارسی با دکمه تلاش مجدد.
class CloudErrorView extends StatelessWidget {
  const CloudErrorView({super.key, required this.message, this.onRetry});

  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: pal.dangerSoft,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: pal.danger.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              HugeIcon(
                icon: HugeIcons.strokeRoundedAlertCircle,
                size: 20,
                color: pal.danger,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  message,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: pal.textPrimary,
                    height: 1.7,
                  ),
                ),
              ),
            ],
          ),
          if (onRetry != null) ...[
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: onRetry,
              icon: HugeIcon(
                icon: HugeIcons.strokeRoundedRefresh,
                size: 16,
                color: pal.textPrimary,
              ),
              label: const Text('تلاش مجدد'),
            ),
          ],
        ],
      ),
    );
  }
}

/// چیپ وضعیت اتصال.
class CloudStatusChip extends StatelessWidget {
  const CloudStatusChip({super.key, required this.status});

  final CloudConnectionStatus status;

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final color = switch (status) {
      CloudConnectionStatus.connected => pal.success,
      CloudConnectionStatus.error => pal.danger,
      CloudConnectionStatus.configured => pal.info,
      CloudConnectionStatus.notConfigured => pal.textMuted,
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(AppRadius.pill),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Text(
            status.labelFa,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

/// ورود پلکانی (staggered) کارت‌ها: محو + لغزش ملایم رو به بالا.
/// با فعال‌بودن «کاهش حرکت» در سیستم (disableAnimations) بدون انیمیشن است.
class CloudEntrance extends StatelessWidget {
  const CloudEntrance({super.key, required this.index, required this.child});

  final int index;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    final delay = (index.clamp(0, 8)) * 60;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: 420 + delay),
      curve: Curves.easeOutCubic,
      builder: (context, t, child) {
        // بخش اول بازه، تأخیر پلکانی است.
        final start = delay / (420 + delay);
        final local = ((t - start) / (1 - start)).clamp(0.0, 1.0);
        return Opacity(
          opacity: local,
          child: Transform.translate(
            offset: Offset(0, 14 * (1 - local)),
            child: child,
          ),
        );
      },
      child: child,
    );
  }
}

/// بازخورد فشردن (press feedback): کوچک‌شدن ملایم هنگام لمس.
/// در حالت کاهش حرکت، فقط ضربه ثبت می‌شود و مقیاس ثابت می‌ماند.
class CloudPressable extends StatefulWidget {
  const CloudPressable({super.key, required this.child, this.onTap});

  final Widget child;
  final VoidCallback? onTap;

  @override
  State<CloudPressable> createState() => _CloudPressableState();
}

class _CloudPressableState extends State<CloudPressable> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return GestureDetector(
      onTap: widget.onTap,
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) => setState(() => _pressed = false),
      onTapCancel: () => setState(() => _pressed = false),
      child: AnimatedScale(
        scale: (_pressed && !reduceMotion) ? 0.97 : 1,
        duration: const Duration(milliseconds: 120),
        curve: Curves.easeOut,
        child: widget.child,
      ),
    );
  }
}
