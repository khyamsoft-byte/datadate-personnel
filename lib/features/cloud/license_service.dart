import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/utils/fa_num.dart';
import 'supabase_config_store.dart';

/// وضعیت لایسنس ذخیره‌شده روی دستگاه.
class LicenseState {
  const LicenseState({
    required this.planCode,
    required this.planNameFa,
    required this.status,
    required this.features,
    required this.maxDevices,
    required this.deviceCount,
    this.expiresAt,
    this.activatedAt,
    this.businessId,
    this.maxPersonnel,
    this.maxBranches,
    this.lastValidatedAt,
  });

  final String planCode;
  final String planNameFa;

  /// ok | inactive | expired | device_limit | not_found | invalid_input
  final String status;
  final Map<String, dynamic> features;
  final int maxDevices;
  final int deviceCount;
  final DateTime? expiresAt;
  final DateTime? activatedAt;
  final String? businessId;
  final int? maxPersonnel;
  final int? maxBranches;
  final DateTime? lastValidatedAt;

  bool get isOk => status == 'ok';
  bool get isExpired =>
      status == 'expired' ||
      (expiresAt != null && expiresAt!.isBefore(DateTime.now()));

  /// روزهای باقی‌مانده تا انقضا (null = بدون انقضا).
  int? get daysRemaining {
    if (expiresAt == null) return null;
    return expiresAt!.difference(DateTime.now()).inDays;
  }

  /// هشدار نزدیک‌شدن انقضا (۷ روز یا کمتر).
  bool get expiryWarning {
    final d = daysRemaining;
    return d != null && d <= 7;
  }

  /// مهلت آفلاین: تا ۷ روز بعد از آخرین اعتبارسنجی موفق،
  /// لایسنس معتبر فرض می‌شود (اگر منقضی نشده باشد).
  bool get inOfflineGrace {
    if (!isOk || isExpired) return false;
    final last = lastValidatedAt;
    if (last == null) return false;
    return DateTime.now().difference(last) <= const Duration(days: 7);
  }

  bool hasFeature(String key) => features[key] == true;

  Map<String, dynamic> toJson() => {
    'planCode': planCode,
    'planNameFa': planNameFa,
    'status': status,
    'features': features,
    'maxDevices': maxDevices,
    'deviceCount': deviceCount,
    'expiresAt': expiresAt?.toIso8601String(),
    'activatedAt': activatedAt?.toIso8601String(),
    'businessId': businessId,
    'maxPersonnel': maxPersonnel,
    'maxBranches': maxBranches,
    'lastValidatedAt': lastValidatedAt?.toIso8601String(),
  };

  static LicenseState? fromJson(Map<String, dynamic> json) {
    try {
      return LicenseState(
        planCode: json['planCode']?.toString() ?? '',
        planNameFa: json['planNameFa']?.toString() ?? '',
        status: json['status']?.toString() ?? '',
        features:
            (json['features'] as Map?)?.cast<String, dynamic>() ?? const {},
        maxDevices: (json['maxDevices'] as num?)?.toInt() ?? 1,
        deviceCount: (json['deviceCount'] as num?)?.toInt() ?? 0,
        expiresAt: DateTime.tryParse(json['expiresAt']?.toString() ?? ''),
        activatedAt: DateTime.tryParse(json['activatedAt']?.toString() ?? ''),
        businessId: json['businessId']?.toString(),
        maxPersonnel: (json['maxPersonnel'] as num?)?.toInt(),
        maxBranches: (json['maxBranches'] as num?)?.toInt(),
        lastValidatedAt: DateTime.tryParse(
          json['lastValidatedAt']?.toString() ?? '',
        ),
      );
    } catch (_) {
      return null;
    }
  }

  LicenseState copyWith({DateTime? lastValidatedAt, String? status}) {
    return LicenseState(
      planCode: planCode,
      planNameFa: planNameFa,
      status: status ?? this.status,
      features: features,
      maxDevices: maxDevices,
      deviceCount: deviceCount,
      expiresAt: expiresAt,
      activatedAt: activatedAt,
      businessId: businessId,
      maxPersonnel: maxPersonnel,
      maxBranches: maxBranches,
      lastValidatedAt: lastValidatedAt ?? this.lastValidatedAt,
    );
  }
}

/// نتیجه فعال‌سازی/اعتبارسنجی لایسنس.
class LicenseResult {
  const LicenseResult({required this.ok, required this.messageFa, this.state});

  final bool ok;
  final String messageFa;
  final LicenseState? state;
}

/// سرویس لایسنس: فعال‌سازی با RPC امن `validate_license`،
/// اثرانگشت دستگاه (UUID پایدار در حافظه امن + پلتفرم)،
/// کش وضعیت و مهلت آفلاین ۷ روزه، و گیت‌کردن امکانات پلن.
class LicenseService extends ChangeNotifier {
  LicenseService._();

  static final LicenseService instance = LicenseService._();

  static const String _keyKey = 'cloud_license_key';
  static const String _stateKey = 'cloud_license_state';
  static const String _fingerprintKey = 'cloud_device_fingerprint';
  static const String _lastValidatedKey = 'cloud_license_last_validated';

  final FlutterSecureStorage _secure = const FlutterSecureStorage();
  final SupabaseConfigStore _store = SupabaseConfigStore.instance;

  LicenseState? _state;
  String? _licenseKey;
  bool _loaded = false;
  bool _busy = false;
  String? _lastErrorFa;

  LicenseState? get state => _state;
  bool get loaded => _loaded;
  bool get busy => _busy;
  String? get lastErrorFa => _lastErrorFa;
  bool get hasLicense => _state != null && (_licenseKey?.isNotEmpty ?? false);

  /// کلید ماسک‌شده برای نمایش.
  String get maskedKey {
    final k = _licenseKey ?? '';
    if (k.length <= 6) return k.isEmpty ? '—' : '••••';
    return '${k.substring(0, 3)}••••${k.substring(k.length - 3)}';
  }

  /// لایسنس قابل استفاده است؟ (معتبر و منقضی‌نشده؛ آفلاین تا ۷ روز)
  bool get isUsable {
    final s = _state;
    if (s == null || !s.isOk || s.isExpired) return false;
    final last = s.lastValidatedAt;
    if (last == null) return true;
    return DateTime.now().difference(last) <= const Duration(days: 7);
  }

  /// نیاز به اعتبارسنجی آنلاین دوباره (گذشت مهلت آفلاین).
  bool get needsRevalidation {
    final s = _state;
    if (s == null || !s.isOk) return false;
    final last = s.lastValidatedAt;
    if (last == null) return true;
    return DateTime.now().difference(last) > const Duration(days: 7);
  }

  // --- گیت امکانات پلن ---
  bool get canUseAi => isUsable && (_state?.hasFeature('ai') ?? false);
  bool get canUseReports =>
      isUsable && (_state?.hasFeature('reports') ?? false);
  bool get canUseMultiBranch =>
      isUsable && (_state?.hasFeature('multi_branch') ?? false);
  bool get canUseCloudSync =>
      isUsable && (_state?.hasFeature('cloud_sync') ?? true);
  bool hasFeature(String key) => isUsable && (_state?.hasFeature(key) ?? false);

  /// سقف پرسنل پلن (null = نامحدود یا بدون لایسنس).
  int? get maxPersonnel => _state?.maxPersonnel;

  int? get daysRemaining => _state?.daysRemaining;
  bool get expiryWarning => _state?.expiryWarning ?? false;

  Future<void> load() async {
    if (_loaded) return;
    try {
      _licenseKey = await _secure
          .read(key: _keyKey)
          .timeout(const Duration(seconds: 2));
      final raw = await _secure
          .read(key: _stateKey)
          .timeout(const Duration(seconds: 2));
      if (raw != null && raw.isNotEmpty) {
        _state = LicenseState.fromJson(
          (jsonDecode(raw) as Map).cast<String, dynamic>(),
        );
      }
    } catch (_) {
      _state = null;
    }
    final prefs = await SharedPreferences.getInstance();
    final last = DateTime.tryParse(prefs.getString(_lastValidatedKey) ?? '');
    if (_state != null && last != null && _state!.lastValidatedAt == null) {
      _state = _state!.copyWith(lastValidatedAt: last);
    }
    _loaded = true;
    notifyListeners();
  }

  /// اثرانگشت پایدار دستگاه: UUID تصادفی ذخیره‌شده در حافظه امن.
  Future<String> deviceFingerprint() async {
    try {
      final existing = await _secure
          .read(key: _fingerprintKey)
          .timeout(const Duration(seconds: 2));
      if (existing != null && existing.isNotEmpty) return existing;
    } catch (_) {
      /* ادامه با ساخت جدید */
    }
    final uuid = _newUuid();
    try {
      await _secure.write(key: _fingerprintKey, value: uuid);
    } catch (_) {
      /* اگر حافظه امن نبود، همین نشست استفاده می‌شود */
    }
    return uuid;
  }

  String get platformName => kIsWeb ? 'web' : defaultTargetPlatform.name;

  String _newUuid() {
    final rnd = Random.secure();
    final bytes = List<int>.generate(16, (_) => rnd.nextInt(256));
    bytes[6] = (bytes[6] & 0x0f) | 0x40; // version 4
    bytes[8] = (bytes[8] & 0x3f) | 0x80; // variant
    String hex(int start, int end) => bytes
        .sublist(start, end)
        .map((b) => b.toRadixString(16).padLeft(2, '0'))
        .join();
    return '${hex(0, 4)}-${hex(4, 6)}-${hex(6, 8)}-${hex(8, 10)}-${hex(10, 16)}';
  }

  /// اعتبارسنجی فارسی ورودی کلید؛ null یعنی معتبر.
  static String? validateKeyInput(String value) {
    final v = value.trim();
    if (v.isEmpty) return 'کلید لایسنس را وارد کنید.';
    if (v.length < 8) return 'کلید لایسنس کامل نیست؛ آن را دقیق کپی کنید.';
    if (v.contains(' ')) return 'کلید لایسنس نباید فاصله داشته باشد.';
    return null;
  }

  /// فعال‌سازی لایسنس روی همین دستگاه.
  Future<LicenseResult> activate(String key) async {
    final inputError = validateKeyInput(key);
    if (inputError != null) {
      return LicenseResult(ok: false, messageFa: inputError);
    }
    return _validate(key.trim(), saveKey: true);
  }

  /// اعتبارسنجی دوباره کلید ذخیره‌شده (مثلاً بعد از مهلت آفلاین).
  Future<LicenseResult> revalidate() async {
    await load();
    final key = _licenseKey;
    if (key == null || key.isEmpty) {
      return const LicenseResult(
        ok: false,
        messageFa: 'لایسنسی روی این دستگاه فعال نیست.',
      );
    }
    return _validate(key, saveKey: false);
  }

  Future<LicenseResult> _validate(String key, {required bool saveKey}) async {
    _busy = true;
    _lastErrorFa = null;
    notifyListeners();
    try {
      await _store.load();
      if (!_store.hasConfig) {
        _lastErrorFa =
            'ابتدا اتصال ابری را در تنظیمات ابری فعال کنید تا لایسنس بررسی شود.';
        return LicenseResult(ok: false, messageFa: _lastErrorFa!);
      }
      await _store.initializeIfConfigured();
      final client = _store.client;
      if (client == null) {
        _lastErrorFa =
            _store.lastErrorFa ??
            'اتصال به سرور برقرار نشد؛ اینترنت را بررسی و دوباره تلاش کنید.';
        return LicenseResult(ok: false, messageFa: _lastErrorFa!);
      }
      final fingerprint = await deviceFingerprint();
      final response = await client
          .rpc(
            'validate_license',
            params: {
              'p_key': key,
              'p_fingerprint': fingerprint,
              'p_device_name': null,
              'p_platform': platformName,
            },
          )
          .timeout(const Duration(seconds: 15));

      if (response is! Map) {
        _lastErrorFa = 'پاسخ سرور لایسنس نامعتبر بود؛ دوباره تلاش کنید.';
        return LicenseResult(ok: false, messageFa: _lastErrorFa!);
      }
      final data = response.cast<String, dynamic>();
      final status = data['status']?.toString() ?? '';
      final now = DateTime.now();
      final state = LicenseState(
        planCode: data['plan_code']?.toString() ?? '',
        planNameFa: data['plan_name_fa']?.toString() ?? '',
        status: status,
        features:
            (data['features'] as Map?)?.cast<String, dynamic>() ?? const {},
        maxDevices: (data['max_devices'] as num?)?.toInt() ?? 1,
        deviceCount: (data['device_count'] as num?)?.toInt() ?? 0,
        expiresAt: DateTime.tryParse(data['expires_at']?.toString() ?? ''),
        activatedAt: DateTime.tryParse(data['activated_at']?.toString() ?? ''),
        businessId: data['business_id']?.toString(),
        maxPersonnel: (data['max_personnel'] as num?)?.toInt(),
        maxBranches: (data['max_branches'] as num?)?.toInt(),
        lastValidatedAt: status == 'ok' ? now : _state?.lastValidatedAt,
      );

      final message = switch (status) {
        'ok' => 'لایسنس پلن «${state.planNameFa}» با موفقیت فعال شد.',
        'not_found' => 'این کلید لایسنس پیدا نشد؛ از درستی آن مطمئن شوید.',
        'inactive' =>
          'این لایسنس غیرفعال یا باطل شده است؛ با پشتیبانی تماس بگیرید.',
        'expired' => 'اعتبار این لایسنس تمام شده است؛ برای تمدید اقدام کنید.',
        'device_limit' =>
          'سقف دستگاه‌های این لایسنس پر شده است (${FaNum.ofInt(state.deviceCount)} از ${FaNum.ofInt(state.maxDevices)}). روی دستگاه دیگری غیرفعال کنید یا پلن را ارتقا دهید.',
        _ => 'کلید لایسنس معتبر نیست.',
      };

      if (status == 'ok') {
        _state = state;
        if (saveKey) _licenseKey = key;
        await _persist(now);
        return LicenseResult(ok: true, messageFa: message, state: state);
      }
      // وضعیت نامعتبر را هم کش می‌کنیم تا صفحه لایسنس دلیل را نشان دهد،
      // ولی کلید نامعتبر ذخیره نمی‌شود.
      if (!saveKey || status == 'expired' || status == 'inactive') {
        _state = state;
        if (saveKey) _licenseKey = key;
        await _persist(null);
      }
      _lastErrorFa = message;
      return LicenseResult(ok: false, messageFa: message, state: state);
    } catch (e) {
      _lastErrorFa = cloudErrorFa(e);
      // آفلاین: اگر کش معتبر و داخل مهلت ۷ روزه هستیم، ادامه می‌دهیم.
      if (_state != null && _state!.inOfflineGrace) {
        return LicenseResult(
          ok: true,
          messageFa:
              'اتصال برقرار نشد؛ لایسنس کش‌شده تا پایان مهلت آفلاین معتبر است.',
          state: _state,
        );
      }
      return LicenseResult(ok: false, messageFa: _lastErrorFa!);
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  Future<void> _persist(DateTime? validatedAt) async {
    try {
      if (_licenseKey != null) {
        await _secure.write(key: _keyKey, value: _licenseKey!);
      }
      if (_state != null) {
        await _secure.write(
          key: _stateKey,
          value: jsonEncode(_state!.toJson()),
        );
      }
    } catch (_) {
      /* کش اختیاری است */
    }
    if (validatedAt != null) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_lastValidatedKey, validatedAt.toIso8601String());
    }
  }

  /// حذف لایسنس از این دستگاه (سمت سرور دستگاه همچنان ثبت است؛
  /// برای آزادسازی ظرفیت با پشتیبانی/ادمین هماهنگ شود).
  Future<void> clearLocal() async {
    _state = null;
    _licenseKey = null;
    _lastErrorFa = null;
    try {
      await _secure.delete(key: _keyKey);
      await _secure.delete(key: _stateKey);
    } catch (_) {
      /* نادیده */
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_lastValidatedKey);
    notifyListeners();
  }
}
