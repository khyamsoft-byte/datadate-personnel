import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

/// پنل مدیریت لایسنس دیتادیت — مشکی #141416 / لیمویی #BFE35C، فارسی RTL.
/// بدون داده نمونه: همه‌چیز از Supabase می‌آید؛ اگر پیکربندی نباشد، صفحه راه‌اندازی.
void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const LicenseAdminApp());
}

// ───────────────────────── پالت و تم ─────────────────────────
abstract final class C {
  static const bg = Color(0xFF141416);
  static const bgAlt = Color(0xFF0E0E10);
  static const surface = Color(0xFF1B1B1F);
  static const surfaceAlt = Color(0xFF232329);
  static const surfaceHigh = Color(0xFF2C2C33);
  static const border = Color(0xFF33333B);
  static const borderStrong = Color(0xFF4A4A55);
  static const lime = Color(0xFFBFE35C);
  static const limeBright = Color(0xFFD2F47E);
  static const limeDeep = Color(0xFF8FB83A);
  static const text = Color(0xFFF4F4F1);
  static const text2 = Color(0xFFC9C9D1);
  static const muted = Color(0xFF8E8E99);
  static const danger = Color(0xFFD96C5F);
  static const warning = Color(0xFFE8A33D);
  static const info = Color(0xFF6B9BD1);
  static const hero = [Color(0xFF141416), Color(0xFF1B2410), Color(0xFF33451A)];
}

ThemeData buildTheme() {
  final base = ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    fontFamily: 'Vazirmatn',
    scaffoldBackgroundColor: C.bg,
    colorScheme: const ColorScheme.dark(
      primary: C.lime,
      onPrimary: C.bg,
      secondary: C.limeBright,
      surface: C.surface,
      onSurface: C.text,
      error: C.danger,
    ),
    dividerColor: C.border,
    snackBarTheme: SnackBarThemeData(
      backgroundColor: C.surfaceHigh,
      contentTextStyle: const TextStyle(fontFamily: 'Vazirmatn', color: C.text),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: C.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      titleTextStyle: const TextStyle(
          fontFamily: 'Vazirmatn', fontSize: 17, fontWeight: FontWeight.w700, color: C.text),
      contentTextStyle:
          const TextStyle(fontFamily: 'Vazirmatn', fontSize: 13.5, color: C.text2, height: 1.7),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: C.surfaceAlt,
      hintStyle: const TextStyle(color: C.muted, fontSize: 13),
      labelStyle: const TextStyle(color: C.text2, fontSize: 13),
      errorStyle: const TextStyle(color: C.danger, fontSize: 11.5),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: C.border)),
      enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: C.border)),
      focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: C.lime, width: 1.4)),
      errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: C.danger)),
      focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: C.danger, width: 1.4)),
    ),
  );
  return base;
}

TextStyle display(double size, {Color color = C.text}) => TextStyle(
    fontFamily: 'Lalezar', fontSize: size, color: color, height: 1.25, fontWeight: FontWeight.w400);

// ───────────────────────── ابزار فارسی ─────────────────────────
String faNum(Object? v) {
  const fa = '۰۱۲۳۴۵۶۷۸۹';
  return '$v'.replaceAllMapped(RegExp(r'[0-9]'), (m) => fa[int.parse(m.group(0)!)]);
}

String faMoney(num v) {
  final s = v.round().abs().toString();
  final buf = StringBuffer(v < 0 ? '-' : '');
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) buf.write('٬');
    buf.write(s[i]);
  }
  return faNum(buf.toString());
}

int parseFaInt(String s) {
  const fa = '۰۱۲۳۴۵۶۷۸۹';
  var out = '';
  for (final ch in s.split('')) {
    final i = fa.indexOf(ch);
    if (i >= 0) {
      out += '$i';
    } else if (RegExp(r'[0-9]').hasMatch(ch)) {
      out += ch;
    }
  }
  return int.tryParse(out) ?? 0;
}

/// تبدیل میلادی به جلالی (الگوریتم استاندارد jalaali).
({int y, int m, int d}) toJalali(DateTime dt) {
  var gy = dt.year;
  final gm = dt.month, gd = dt.day;
  const gdm = [0, 31, 59, 90, 120, 151, 181, 212, 243, 273, 304, 334];
  int jy;
  if (gy > 1600) {
    jy = 979;
    gy -= 1600;
  } else {
    jy = 0;
    gy -= 621;
  }
  final gy2 = gm > 2 ? gy + 1 : gy;
  var days = 365 * gy + (gy2 + 3) ~/ 4 - (gy2 + 99) ~/ 100 + (gy2 + 399) ~/ 400 - 80 + gd + gdm[gm - 1];
  jy += 33 * (days ~/ 12053);
  days %= 12053;
  jy += 4 * (days ~/ 1461);
  days %= 1461;
  if (days > 365) {
    jy += (days - 1) ~/ 365;
    days = (days - 1) % 365;
  }
  final jm = days < 186 ? 1 + days ~/ 31 : 7 + (days - 186) ~/ 30;
  final jd = 1 + (days < 186 ? days % 31 : (days - 186) % 30);
  return (y: jy, m: jm, d: jd);
}

String faDate(DateTime? dt) {
  if (dt == null) return '—';
  final j = toJalali(dt.toLocal());
  return faNum('${j.y}/${j.m.toString().padLeft(2, '0')}/${j.d.toString().padLeft(2, '0')}');
}

String faDateTime(DateTime? dt) {
  if (dt == null) return '—';
  final l = dt.toLocal();
  return '${faDate(l)} • ${faNum('${l.hour.toString().padLeft(2, '0')}:${l.minute.toString().padLeft(2, '0')}')}';
}

String faAgo(DateTime? dt) {
  if (dt == null) return '—';
  final diff = DateTime.now().difference(dt);
  if (diff.inMinutes < 1) return 'همین حالا';
  if (diff.inMinutes < 60) return '${faNum(diff.inMinutes)} دقیقه پیش';
  if (diff.inHours < 24) return '${faNum(diff.inHours)} ساعت پیش';
  if (diff.inDays < 30) return '${faNum(diff.inDays)} روز پیش';
  return faDate(dt);
}

String generateLicenseKey() {
  const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  final r = Random.secure();
  String part() => List.generate(4, (_) => chars[r.nextInt(chars.length)]).join();
  return 'DD-${part()}-${part()}-${part()}';
}

/// خطای دوستانه فارسی با جزئیات فنی کوچک.
String faError(Object e) {
  if (e is AuthException) {
    final m = e.message.toLowerCase();
    if (m.contains('invalid login') || m.contains('invalid credentials')) {
      return 'ایمیل یا رمز عبور اشتباه است. دوباره بررسی کنید.';
    }
    if (m.contains('email not confirmed')) return 'ایمیل این حساب هنوز تأیید نشده است.';
    if (m.contains('rate limit') || m.contains('too many')) {
      return 'تلاش‌های ورود زیاد شده؛ کمی صبر کنید و دوباره امتحان کنید.';
    }
    return 'خطا در ورود: ${e.message}';
  }
  if (e is PostgrestException) {
    final m = e.message.toLowerCase();
    if (e.code == '42P01' || e.code == 'PGRST205' || m.contains('does not exist') || m.contains('could not find the table')) {
      return 'جدول موردنیاز در پایگاه داده پیدا نشد. اسکریپت supabase/license_schema.sql را در Supabase اجرا کنید.';
    }
    if (e.code == '42501' || m.contains('row-level security') || m.contains('permission denied')) {
      return 'دسترسی به این داده مجاز نیست (RLS). مطمئن شوید حساب شما مدیر است و سیاست‌های دسترسی جدول‌ها درست تنظیم شده‌اند.';
    }
    if (e.code == '23505' || m.contains('duplicate')) {
      return 'این مقدار قبلاً ثبت شده است (مثلاً کلید لایسنس تکراری است).';
    }
    if (e.code == '23503') return 'رکورد مرتبط پیدا نشد؛ ارتباط با کسب‌وکار را بررسی کنید.';
    if (m.contains('column') && m.contains('does not exist')) {
      return 'ستونی از جدول با ساختار مورد انتظار نمی‌خواند: ${e.message}';
    }
    return 'خطای پایگاه داده: ${e.message}';
  }
  final s = '$e'.toLowerCase();
  if (s.contains('socket') || s.contains('failed host lookup') || s.contains('network') || s.contains('connection')) {
    return 'اتصال اینترنت برقرار نیست یا سرور پاسخ نمی‌دهد. اتصال را بررسی و دوباره تلاش کنید.';
  }
  if (s.contains('timeout')) return 'پاسخ سرور طول کشید؛ دوباره تلاش کنید.';
  return 'مشکلی پیش آمد: $e';
}

bool isMissingTable(Object e) {
  if (e is! PostgrestException) return false;
  final m = e.message.toLowerCase();
  return e.code == '42P01' ||
      e.code == 'PGRST205' ||
      m.contains('does not exist') ||
      m.contains('could not find the table');
}

// اعتبارسنجی فارسی فرم‌ها
String? vRequired(String? v, String label) =>
    (v == null || v.trim().isEmpty) ? '$label را وارد کنید.' : null;
String? vEmail(String? v) {
  if (v == null || v.trim().isEmpty) return 'ایمیل را وارد کنید.';
  if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(v.trim())) {
    return 'قالب ایمیل درست نیست؛ مثل name@example.com';
  }
  return null;
}

String? vPositiveInt(String? v, String label, {int min = 1, int? max}) {
  if (v == null || v.trim().isEmpty) return '$label را وارد کنید.';
  final n = parseFaInt(v);
  if (n < min) return '$label باید دست‌کم ${faNum(min)} باشد.';
  if (max != null && n > max) return '$label نمی‌تواند بیشتر از ${faNum(max)} باشد.';
  return null;
}

String? vMoney(String? v, String label) {
  if (v == null || v.trim().isEmpty) return '$label را وارد کنید (برای رایگان، ۰).';
  return null;
}

// ───────────────────────── مدل‌ها ─────────────────────────
const planNames = ['پایه', 'حرفه‌ای', 'سازمانی'];

enum LicStatus { active, expired, suspended }

extension LicStatusX on LicStatus {
  String get label => switch (this) {
        LicStatus.active => 'فعال',
        LicStatus.expired => 'منقضی',
        LicStatus.suspended => 'معلق',
      };
  Color get color => switch (this) {
        LicStatus.active => C.lime,
        LicStatus.expired => C.warning,
        LicStatus.suspended => C.danger,
      };
}

DateTime? _dt(Object? v) => v == null ? null : DateTime.tryParse('$v');
num _num(Object? v) => v is num ? v : num.tryParse('$v') ?? 0;
int _int(Object? v) => v is num ? v.toInt() : int.tryParse('$v') ?? 0;

class License {
  License(this.raw);
  final Map<String, dynamic> raw;
  String get id => '${raw['id'] ?? ''}';
  String get key => '${raw['key'] ?? ''}';
  String get plan => '${raw['plan'] ?? '—'}';
  String get rawStatus => '${raw['status'] ?? 'active'}';
  DateTime? get startsAt => _dt(raw['starts_at']);
  DateTime? get expiresAt => _dt(raw['expires_at']);
  int get maxDevices => _int(raw['max_devices']);
  int get maxUsers => _int(raw['max_users']);
  String? get businessId => raw['business_id']?.toString();
  String get businessName => '${raw['business_name'] ?? '—'}';
  String get contactEmail => '${raw['contact_email'] ?? ''}';
  num get price => _num(raw['price']);
  DateTime? get createdAt => _dt(raw['created_at']);

  LicStatus get status {
    final s = rawStatus.toLowerCase();
    if (s == 'suspended' || s == 'معلق' || s == 'disabled' || s == 'revoked') {
      return LicStatus.suspended;
    }
    if (s == 'expired' || s == 'منقضی') return LicStatus.expired;
    final exp = expiresAt;
    if (exp != null && exp.isBefore(DateTime.now())) return LicStatus.expired;
    return LicStatus.active;
  }

  int? get daysLeft => expiresAt?.difference(DateTime.now()).inDays;
}

class Business {
  Business(this.raw);
  final Map<String, dynamic> raw;
  String get id => '${raw['id'] ?? ''}';
  String get name => '${raw['name'] ?? raw['title'] ?? raw['business_name'] ?? 'بدون نام'}';
  String get email => '${raw['email'] ?? raw['contact_email'] ?? ''}';
  String get phone => '${raw['phone'] ?? raw['mobile'] ?? ''}';
  DateTime? get createdAt => _dt(raw['created_at']);
}

class DeviceRow {
  DeviceRow(this.raw);
  final Map<String, dynamic> raw;
  String get id => '${raw['id'] ?? ''}';
  String get licenseId => '${raw['license_id'] ?? ''}';
  String get fingerprint => '${raw['device_fingerprint'] ?? ''}';
  String get deviceName => '${raw['device_name'] ?? 'دستگاه بدون نام'}';
  DateTime? get activatedAt => _dt(raw['activated_at'] ?? raw['created_at']);
  DateTime? get lastSeenAt => _dt(raw['last_seen_at']);
}

class PlanDef {
  PlanDef({
    this.id,
    required this.name,
    this.price = 0,
    this.durationDays = 30,
    this.maxDevices = 1,
    this.maxUsers = 3,
    this.description = '',
    this.isActive = true,
  });
  String? id;
  String name;
  num price;
  int durationDays;
  int maxDevices;
  int maxUsers;
  String description;
  bool isActive;

  factory PlanDef.fromMap(Map<String, dynamic> m) => PlanDef(
        id: m['id']?.toString(),
        name: '${m['name'] ?? m['title'] ?? 'پلن'}',
        price: _num(m['price']),
        durationDays: _int(m['duration_days'] ?? m['durationDays'] ?? 30),
        maxDevices: _int(m['max_devices'] ?? m['maxDevices'] ?? 1),
        maxUsers: _int(m['max_users'] ?? m['maxUsers'] ?? 3),
        description: '${m['description'] ?? ''}',
        isActive: m['is_active'] != false && m['isActive'] != false,
      );

  Map<String, dynamic> toRow() => {
        if (id != null && id!.isNotEmpty) 'id': id,
        'name': name,
        'price': price,
        'duration_days': durationDays,
        'max_devices': maxDevices,
        'max_users': maxUsers,
        'description': description,
        'is_active': isActive,
      };

  Map<String, dynamic> toJson() => toRow();

  PlanDef copy() => PlanDef(
      id: id,
      name: name,
      price: price,
      durationDays: durationDays,
      maxDevices: maxDevices,
      maxUsers: maxUsers,
      description: description,
      isActive: isActive);

  static List<PlanDef> defaults() => [
        PlanDef(name: 'پایه', durationDays: 30, maxDevices: 1, maxUsers: 3),
        PlanDef(name: 'حرفه‌ای', durationDays: 90, maxDevices: 3, maxUsers: 10),
        PlanDef(name: 'سازمانی', durationDays: 365, maxDevices: 10, maxUsers: 50),
      ];
}

enum PlanSource { plansTable, settingsTable, localOnly }

extension PlanSourceX on PlanSource {
  String get label => switch (this) {
        PlanSource.plansTable => 'جدول plans',
        PlanSource.settingsTable => 'جدول settings',
        PlanSource.localOnly => 'فقط روی همین دستگاه (جدول plans/settings پیدا نشد)',
      };
}

// ───────────────────────── پیکربندی Supabase ─────────────────────────
class AppConfig {
  AppConfig({required this.url, required this.anonKey, required this.fromDefine});
  final String url;
  final String anonKey;
  final bool fromDefine;
  bool get isValid {
    final u = Uri.tryParse(url.trim());
    return u != null && u.scheme == 'https' && u.host.isNotEmpty && anonKey.trim().length > 20;
  }
}

abstract final class ConfigStore {
  static const _urlKey = 'license_admin_supabase_url';
  static const _keyKey = 'license_admin_supabase_anon_key';
  static bool supabaseReady = false;
  static String? activeUrl;

  static Future<AppConfig?> load() async {
    const defineUrl = String.fromEnvironment('SUPABASE_URL');
    const defineKey = String.fromEnvironment('SUPABASE_ANON_KEY');
    const definePub = String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');
    final key = defineKey.isNotEmpty ? defineKey : definePub;
    if (defineUrl.isNotEmpty && key.isNotEmpty) {
      return AppConfig(url: defineUrl, anonKey: key, fromDefine: true);
    }
    final prefs = await SharedPreferences.getInstance();
    final url = prefs.getString(_urlKey) ?? '';
    final k = prefs.getString(_keyKey) ?? '';
    if (url.isEmpty || k.isEmpty) return null;
    return AppConfig(url: url, anonKey: k, fromDefine: false);
  }

  static Future<void> save(String url, String key) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_urlKey, url.trim());
    await prefs.setString(_keyKey, key.trim());
  }

  /// Supabase فقط یک‌بار در هر اجرا مقداردهی می‌شود؛ تغییر آدرس نیازمند راه‌اندازی دوباره است.
  static Future<void> ensureInitialized(AppConfig cfg) async {
    if (supabaseReady) {
      if (activeUrl == cfg.url.trim()) return;
      throw StateError('آدرس Supabase تغییر کرده است؛ برنامه را ببندید و دوباره باز کنید تا اتصال جدید برقرار شود.');
    }
    await Supabase.initialize(url: cfg.url.trim(), publishableKey: cfg.anonKey.trim());
    supabaseReady = true;
    activeUrl = cfg.url.trim();
  }
}

// ───────────────────────── مخزن داده ─────────────────────────
class AdminRepo {
  SupabaseClient get db => Supabase.instance.client;

  Future<List<License>> licenses() async {
    final rows = await db.from('licenses').select().order('created_at', ascending: false);
    return rows.map((e) => License(Map<String, dynamic>.from(e))).toList();
  }

  Future<List<Business>> businesses() async {
    final rows = await db.from('businesses').select().order('created_at', ascending: false);
    return rows.map((e) => Business(Map<String, dynamic>.from(e))).toList();
  }

  Future<List<DeviceRow>> devices() async {
    final rows = await db.from('license_devices').select().order('activated_at', ascending: false);
    return rows.map((e) => DeviceRow(Map<String, dynamic>.from(e))).toList();
  }

  Future<void> insertLicense(Map<String, dynamic> row) => db.from('licenses').insert(row);
  Future<void> updateLicense(String id, Map<String, dynamic> patch) =>
      db.from('licenses').update(patch).eq('id', id);
  Future<void> deleteLicense(String id) => db.from('licenses').delete().eq('id', id);
  Future<void> deleteDevice(String id) => db.from('license_devices').delete().eq('id', id);

  /// پلن‌ها: اول جدول plans، بعد settings (کلید license_plans)، بعد ذخیره محلی.
  Future<({List<PlanDef> plans, PlanSource source})> loadPlans() async {
    try {
      final rows = await db.from('plans').select().order('price', ascending: true);
      final plans = rows.map((e) => PlanDef.fromMap(Map<String, dynamic>.from(e))).toList();
      if (plans.isNotEmpty) return (plans: plans, source: PlanSource.plansTable);
      // جدول هست ولی خالی است: پیش‌فرض‌ها برای ویرایش/ذخیره پیشنهاد می‌شوند.
      return (plans: PlanDef.defaults(), source: PlanSource.plansTable);
    } catch (e) {
      if (!isMissingTable(e)) rethrow;
    }
    try {
      final row = await db.from('settings').select().eq('key', 'license_plans').maybeSingle();
      final v = row?['value'];
      final list = _decodePlanList(v);
      if (list != null && list.isNotEmpty) return (plans: list, source: PlanSource.settingsTable);
      return (plans: PlanDef.defaults(), source: PlanSource.settingsTable);
    } catch (e) {
      if (!isMissingTable(e)) {
        // ستون‌های settings ممکن است متفاوت باشند؛ به ذخیره محلی برگرد.
      }
    }
    final prefs = await SharedPreferences.getInstance();
    final local = _decodePlanList(prefs.getString('license_admin_plans'));
    return (plans: (local == null || local.isEmpty) ? PlanDef.defaults() : local, source: PlanSource.localOnly);
  }

  List<PlanDef>? _decodePlanList(Object? v) {
    try {
      final decoded = v is String ? jsonDecode(v) : v;
      if (decoded is List) {
        return decoded
            .whereType<Map>()
            .map((e) => PlanDef.fromMap(Map<String, dynamic>.from(e)))
            .toList();
      }
    } catch (_) {
      return null;
    }
    return null;
  }

  Future<PlanSource> savePlans(List<PlanDef> plans, PlanSource source) async {
    if (source == PlanSource.plansTable) {
      for (final p in plans) {
        if (p.id != null && p.id!.isNotEmpty) {
          await db.from('plans').update(p.toRow()..remove('id')).eq('id', p.id!);
        } else {
          await db.from('plans').insert(p.toRow()..remove('id'));
        }
      }
      return source;
    }
    if (source == PlanSource.settingsTable) {
      try {
        await db.from('settings').upsert({
          'key': 'license_plans',
          'value': plans.map((p) => p.toJson()).toList(),
        }, onConflict: 'key');
        return source;
      } catch (_) {
        // اگر ساختار settings متفاوت بود، محلی ذخیره کن و به کاربر بگو.
      }
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('license_admin_plans', jsonEncode(plans.map((p) => p.toJson()).toList()));
    return PlanSource.localOnly;
  }

  Future<void> deletePlan(PlanDef p, PlanSource source) async {
    if (source == PlanSource.plansTable && p.id != null && p.id!.isNotEmpty) {
      await db.from('plans').delete().eq('id', p.id!);
    }
  }

  /// بررسی مدیر بودن: app_metadata یا profiles.role == 'admin'.
  Future<({bool isAdmin, String reason})> checkAdmin(User user) async {
    final meta = user.appMetadata;
    if (meta['role'] == 'admin' || meta['is_admin'] == true) {
      return (isAdmin: true, reason: '');
    }
    try {
      final row = await db.from('profiles').select('role').eq('id', user.id).maybeSingle();
      if (row == null) {
        return (isAdmin: false, reason: 'برای این حساب پروفایلی در جدول profiles پیدا نشد و نقش مدیر هم ثبت نشده است.');
      }
      if ('${row['role']}' == 'admin') return (isAdmin: true, reason: '');
      return (isAdmin: false, reason: 'نقش این حساب «${row['role']}» است، نه مدیر.');
    } catch (e) {
      if (isMissingTable(e)) {
        return (isAdmin: false, reason: 'جدول profiles وجود ندارد و در app_metadata هم نقش مدیر ثبت نشده است.');
      }
      return (isAdmin: false, reason: faError(e));
    }
  }
}

// ───────────────────────── نسخه اپ و به‌روزرسانی ─────────────────────────
const appVersion = '1.0.0';
const appBuild = 1;
const appSlug = 'license-admin';

List<int> _verParts(String v) {
  final core = v.trim().split('+').first.split('-').first;
  return core.split('.').map((e) => int.tryParse(e.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0).toList();
}

/// مقایسه نسخه: منفی یعنی a قدیمی‌تر از b.
int compareVersion(String a, int aBuild, String b, int bBuild) {
  final pa = _verParts(a), pb = _verParts(b);
  for (var i = 0; i < max(pa.length, pb.length); i++) {
    final x = i < pa.length ? pa[i] : 0;
    final y = i < pb.length ? pb[i] : 0;
    if (x != y) return x.compareTo(y);
  }
  return aBuild.compareTo(bBuild);
}

class AppVersionRow {
  AppVersionRow(this.raw);
  final Map<String, dynamic> raw;
  String get id => '${raw['id'] ?? ''}';
  String get app => '${raw['app'] ?? ''}';
  String get appLabel => app == 'license-admin' ? 'پنل لایسنس' : app == 'personnel' ? 'اپ پرسنلی' : app;
  String get version => '${raw['version'] ?? ''}';
  int get build => _int(raw['build']);
  String get minSupported => '${raw['min_supported'] ?? ''}';
  String get changelog => '${raw['changelog_fa'] ?? raw['changelog'] ?? ''}';
  String get downloadUrl => '${raw['download_url'] ?? ''}';
  bool get forceUpdate => raw['force_update'] == true;
  DateTime? get createdAt => _dt(raw['created_at']);
  bool get isNewerThanCurrent => compareVersion(appVersion, appBuild, version, build) < 0;
  bool get currentBelowMin =>
      minSupported.isNotEmpty && compareVersion(appVersion, appBuild, minSupported, 0) < 0;
}

extension VersionRepo on AdminRepo {
  Future<List<AppVersionRow>> appVersions() async {
    final rows = await db.from('app_versions').select().order('created_at', ascending: false);
    return rows.map((e) => AppVersionRow(Map<String, dynamic>.from(e))).toList();
  }

  Future<AppVersionRow?> latestVersion(String app) async {
    final rows = await db
        .from('app_versions')
        .select()
        .eq('app', app)
        .order('created_at', ascending: false)
        .limit(20);
    final list = rows.map((e) => AppVersionRow(Map<String, dynamic>.from(e))).toList();
    if (list.isEmpty) return null;
    list.sort((a, b) => compareVersion(b.version, b.build, a.version, a.build));
    return list.first;
  }

  Future<void> insertVersion(Map<String, dynamic> row) => db.from('app_versions').insert(row);
  Future<void> updateVersion(String id, Map<String, dynamic> patch) =>
      db.from('app_versions').update(patch).eq('id', id);
  Future<void> deleteVersion(String id) => db.from('app_versions').delete().eq('id', id);
}

// ───────────────────────── ویجت‌های مشترک ─────────────────────────
class FadeSlideIn extends StatelessWidget {
  const FadeSlideIn({super.key, required this.child, this.index = 0});
  final Widget child;
  final int index;
  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: 420 + min(index, 8) * 55),
      curve: Curves.easeOutCubic,
      builder: (_, t, c) => Opacity(
        opacity: t.clamp(0, 1),
        child: Transform.translate(offset: Offset(0, 14 * (1 - t)), child: c),
      ),
      child: child,
    );
  }
}

class GlassCard extends StatelessWidget {
  const GlassCard({super.key, required this.child, this.padding = const EdgeInsets.all(18), this.onTap, this.radius = 24});
  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final double radius;
  @override
  Widget build(BuildContext context) {
    final inner = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: C.surface.withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: Colors.white.withValues(alpha: 0.10)),
      ),
      child: child,
    );
    return GlassContainer(
      useOwnLayer: true,
      shape: LiquidRoundedSuperellipse(borderRadius: radius),
      child: onTap == null
          ? inner
          : Material(
              color: Colors.transparent,
              child: InkWell(borderRadius: BorderRadius.circular(radius), onTap: onTap, child: inner),
            ),
    );
  }
}

class LimeButton extends StatefulWidget {
  const LimeButton({super.key, required this.label, required this.onPressed, this.icon, this.loading = false, this.expand = false, this.danger = false});
  final String label;
  final VoidCallback? onPressed;
  final List<List<dynamic>>? icon;
  final bool loading;
  final bool expand;
  final bool danger;
  @override
  State<LimeButton> createState() => _LimeButtonState();
}

class _LimeButtonState extends State<LimeButton> {
  bool _down = false;
  @override
  Widget build(BuildContext context) {
    final enabled = widget.onPressed != null && !widget.loading;
    final btn = AnimatedScale(
      scale: _down ? 0.97 : 1,
      duration: const Duration(milliseconds: 140),
      curve: Curves.easeOutCubic,
      child: GestureDetector(
        onTapDown: enabled ? (_) => setState(() => _down = true) : null,
        onTapUp: enabled ? (_) => setState(() => _down = false) : null,
        onTapCancel: () => setState(() => _down = false),
        onTap: enabled ? widget.onPressed : null,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
          decoration: BoxDecoration(
            color: widget.danger ? C.danger : C.lime,
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                  color: (widget.danger ? C.danger : C.lime).withValues(alpha: enabled ? 0.28 : 0.05),
                  blurRadius: 18,
                  offset: const Offset(0, 6)),
            ],
          ),
          child: Row(
            mainAxisSize: widget.expand ? MainAxisSize.max : MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (widget.loading)
                const SizedBox(
                    width: 18, height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2.2, color: C.bg))
              else if (widget.icon != null)
                HugeIcon(icon: widget.icon!, size: 18, color: C.bg),
              if (widget.loading || widget.icon != null) const SizedBox(width: 8),
              Text(widget.label,
                  style: const TextStyle(color: C.bg, fontWeight: FontWeight.w700, fontSize: 14)),
            ],
          ),
        ),
      ),
    );
    return Opacity(opacity: enabled ? 1 : 0.55, child: btn);
  }
}

class GhostButton extends StatelessWidget {
  const GhostButton({super.key, required this.label, required this.onPressed, this.icon, this.color = C.text2});
  final String label;
  final VoidCallback? onPressed;
  final List<List<dynamic>>? icon;
  final Color color;
  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onPressed,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: C.surfaceAlt.withValues(alpha: 0.7),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: C.border),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            if (icon != null) ...[HugeIcon(icon: icon!, size: 17, color: color), const SizedBox(width: 7)],
            Text(label, style: TextStyle(color: color, fontWeight: FontWeight.w600, fontSize: 13.5)),
          ]),
        ),
      ),
    );
  }
}

class IconBtn extends StatelessWidget {
  const IconBtn({super.key, required this.icon, required this.onTap, this.color = C.text2, this.tooltip});
  final List<List<dynamic>> icon;
  final VoidCallback? onTap;
  final Color color;
  final String? tooltip;
  @override
  Widget build(BuildContext context) {
    final w = Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(13),
        onTap: onTap,
        child: Container(
          width: 38, height: 38,
          decoration: BoxDecoration(
            color: C.surfaceAlt.withValues(alpha: 0.7),
            borderRadius: BorderRadius.circular(13),
            border: Border.all(color: C.border),
          ),
          child: Center(child: HugeIcon(icon: icon, size: 18, color: color)),
        ),
      ),
    );
    return tooltip == null ? w : Tooltip(message: tooltip!, child: w);
  }
}

/// حالت خالی طراحی‌شده: آیکون سه‌بعدی + عنوان/توضیح فارسی + اقدام.
class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.icon3d, required this.title, required this.subtitle, this.actionLabel, this.onAction});
  final String icon3d;
  final String title;
  final String subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;
  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0.85, end: 1),
            duration: const Duration(milliseconds: 550),
            curve: Curves.easeOutBack,
            builder: (_, t, c) => Transform.scale(scale: t, child: c),
            child: Image.asset('assets/icons3d/$icon3d.png', width: 118, height: 118),
          ),
          const SizedBox(height: 14),
          Text(title, style: display(21), textAlign: TextAlign.center),
          const SizedBox(height: 6),
          Text(subtitle,
              style: const TextStyle(color: C.muted, fontSize: 13, height: 1.8),
              textAlign: TextAlign.center),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: 18),
            LimeButton(label: actionLabel!, icon: HugeIcons.strokeRoundedAdd01, onPressed: onAction),
          ],
        ]),
      ),
    );
  }
}

/// اسکلتون بارگذاری (شیمر ملایم).
class SkeletonList extends StatefulWidget {
  const SkeletonList({super.key, this.count = 5, this.height = 92});
  final int count;
  final double height;
  @override
  State<SkeletonList> createState() => _SkeletonListState();
}

class _SkeletonListState extends State<SkeletonList> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1100))..repeat(reverse: true);
  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (_, _) {
        final a = 0.35 + 0.35 * _c.value;
        return Column(
          children: [
            for (var i = 0; i < widget.count; i++)
              Container(
                height: widget.height,
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: C.surface.withValues(alpha: a),
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: C.border.withValues(alpha: a)),
                ),
                child: Row(children: [
                  Container(
                      width: 46, height: 46,
                      decoration: BoxDecoration(
                          color: C.surfaceHigh.withValues(alpha: a + 0.2),
                          borderRadius: BorderRadius.circular(14))),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Container(height: 13, width: 150, decoration: BoxDecoration(color: C.surfaceHigh.withValues(alpha: a + 0.2), borderRadius: BorderRadius.circular(7))),
                      const SizedBox(height: 10),
                      Container(height: 11, width: 220, decoration: BoxDecoration(color: C.surfaceHigh.withValues(alpha: a), borderRadius: BorderRadius.circular(6))),
                      const SizedBox(height: 8),
                      Container(height: 11, width: 110, decoration: BoxDecoration(color: C.surfaceHigh.withValues(alpha: a), borderRadius: BorderRadius.circular(6))),
                    ]),
                  ),
                ]),
              ),
          ],
        );
      },
    );
  }
}

/// خطای فارسی دوستانه با تلاش مجدد.
class ErrorState extends StatelessWidget {
  const ErrorState({super.key, required this.message, required this.onRetry});
  final String message;
  final VoidCallback onRetry;
  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          SvgPicture.string(_emptySvg, width: 110, height: 110),
          const SizedBox(height: 14),
          Text('بارگذاری نشد', style: display(21)),
          const SizedBox(height: 6),
          Text(message,
              style: const TextStyle(color: C.muted, fontSize: 13, height: 1.8),
              textAlign: TextAlign.center),
          const SizedBox(height: 18),
          LimeButton(label: 'تلاش دوباره', icon: HugeIcons.strokeRoundedRefresh, onPressed: onRetry),
        ]),
      ),
    );
  }
}

const _emptySvg = '''
<svg viewBox="0 0 120 120" xmlns="http://www.w3.org/2000/svg">
  <circle cx="60" cy="60" r="52" fill="#1B2410"/>
  <circle cx="60" cy="60" r="52" fill="none" stroke="#BFE35C" stroke-opacity="0.35" stroke-width="2"/>
  <rect x="38" y="42" width="44" height="34" rx="10" fill="none" stroke="#BFE35C" stroke-width="3"/>
  <path d="M48 59h24M60 49v20" stroke="#BFE35C" stroke-width="3" stroke-linecap="round"/>
  <circle cx="86" cy="82" r="13" fill="#141416" stroke="#E8A33D" stroke-width="3"/>
  <path d="M86 76v7M86 87v.5" stroke="#E8A33D" stroke-width="3" stroke-linecap="round"/>
</svg>''';

/// بنر آفلاین سراسری.
class OfflineBanner extends StatelessWidget {
  const OfflineBanner({super.key, required this.offline});
  final bool offline;
  @override
  Widget build(BuildContext context) {
    return AnimatedSlide(
      offset: offline ? Offset.zero : const Offset(0, -1.4),
      duration: const Duration(milliseconds: 380),
      curve: Curves.easeOutCubic,
      child: AnimatedOpacity(
        opacity: offline ? 1 : 0,
        duration: const Duration(milliseconds: 300),
        child: Container(
          margin: const EdgeInsets.fromLTRB(14, 10, 14, 0),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: C.warning.withValues(alpha: 0.16),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: C.warning.withValues(alpha: 0.45)),
          ),
          child: const Row(children: [
            HugeIcon(icon: HugeIcons.strokeRoundedCloudOff, size: 18, color: C.warning),
            SizedBox(width: 9),
            Expanded(
              child: Text('اتصال اینترنت قطع است؛ داده‌ها ممکن است به‌روز نباشند.',
                  style: TextStyle(color: C.warning, fontSize: 12.5, fontWeight: FontWeight.w600)),
            ),
          ]),
        ),
      ),
    );
  }
}

/// شمارنده افزایشی (counter-up).
class CounterUp extends StatelessWidget {
  const CounterUp({super.key, required this.value, this.money = false, this.style});
  final num value;
  final bool money;
  final TextStyle? style;
  @override
  Widget build(BuildContext context) {
    final textStyle =
        style ?? const TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: C.text);
    if (MediaQuery.disableAnimationsOf(context)) {
      return Text(money ? faMoney(value) : faNum(value.round()),
          style: textStyle, maxLines: 1, overflow: TextOverflow.ellipsis);
    }
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: value.toDouble()),
      duration: const Duration(milliseconds: 900),
      curve: Curves.easeOutCubic,
      builder: (_, v, _) => Text(money ? faMoney(v) : faNum(v.round()),
          style: style ?? const TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: C.text),
          maxLines: 1, overflow: TextOverflow.ellipsis),
    );
  }
}

class StatusPill extends StatelessWidget {
  const StatusPill({super.key, required this.status});
  final LicStatus status;
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: status.color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: status.color.withValues(alpha: 0.4)),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Container(width: 7, height: 7, decoration: BoxDecoration(color: status.color, shape: BoxShape.circle)),
        const SizedBox(width: 6),
        Text(status.label, style: TextStyle(color: status.color, fontSize: 11.5, fontWeight: FontWeight.w700)),
      ]),
    );
  }
}

class FilterChipFa extends StatelessWidget {
  const FilterChipFa({super.key, required this.label, required this.selected, required this.onTap});
  final String label;
  final bool selected;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 240),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 9),
          decoration: BoxDecoration(
            color: selected ? C.lime : C.surfaceAlt.withValues(alpha: 0.7),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: selected ? C.lime : C.border),
          ),
          child: Text(label,
              style: TextStyle(
                  color: selected ? C.bg : C.text2, fontSize: 12.5, fontWeight: FontWeight.w700)),
        ),
      ),
    );
  }
}

class SearchField extends StatelessWidget {
  const SearchField({super.key, required this.hint, required this.onChanged});
  final String hint;
  final ValueChanged<String> onChanged;
  @override
  Widget build(BuildContext context) {
    return TextField(
      onChanged: onChanged,
      style: const TextStyle(color: C.text, fontSize: 14),
      decoration: InputDecoration(
        hintText: hint,
        prefixIcon: const Padding(
          padding: EdgeInsets.all(13),
          child: HugeIcon(icon: HugeIcons.strokeRoundedSearch01, size: 19, color: C.muted),
        ),
      ),
    );
  }
}

void snack(BuildContext context, String msg, {bool error = false}) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
    content: Row(children: [
      HugeIcon(
          icon: error ? HugeIcons.strokeRoundedAlertCircle : HugeIcons.strokeRoundedCheckmarkCircle01,
          size: 19,
          color: error ? C.danger : C.lime),
      const SizedBox(width: 9),
      Expanded(child: Text(msg, style: const TextStyle(height: 1.6))),
    ]),
  ));
}

Future<bool> confirmDialog(BuildContext context,
    {required String title, required String body, String okLabel = 'تأیید', bool danger = false}) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(body),
      actions: [
        GhostButton(label: 'انصراف', onPressed: () => Navigator.pop(ctx, false)),
        LimeButton(
            label: okLabel, danger: danger, onPressed: () => Navigator.pop(ctx, true)),
      ],
    ),
  );
  return r ?? false;
}

class PageHeader extends StatelessWidget {
  const PageHeader({super.key, required this.title, this.subtitle, this.actions = const []});
  final String title;
  final String? subtitle;
  final List<Widget> actions;
  @override
  Widget build(BuildContext context) {
    final heading = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(title, style: display(30)),
      if (subtitle != null) ...[
        const SizedBox(height: 2),
        Text(subtitle!, style: const TextStyle(color: C.muted, fontSize: 12.5, height: 1.7)),
      ],
    ]);
    if (actions.isEmpty) return heading;
    return LayoutBuilder(builder: (context, cons) {
      if (cons.maxWidth < 560) {
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          heading,
          const SizedBox(height: 12),
          Wrap(spacing: 9, runSpacing: 9, children: actions),
        ]);
      }
      return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(child: heading),
        ...actions.expand((w) => [const SizedBox(width: 9), w]),
      ]);
    });
  }
}

// ───────────────────────── ریشه برنامه ─────────────────────────
enum _Stage { loading, setup, login, shell }

class LicenseAdminApp extends StatefulWidget {
  const LicenseAdminApp({super.key});
  @override
  State<LicenseAdminApp> createState() => _LicenseAdminAppState();
}

class _LicenseAdminAppState extends State<LicenseAdminApp> {
  _Stage _stage = _Stage.loading;
  AppConfig? _config;
  String? _bootError;
  String? _loginNotice;
  bool _offline = false;
  StreamSubscription<List<ConnectivityResult>>? _connSub;
  final _repo = AdminRepo();

  @override
  void initState() {
    super.initState();
    _watchConnectivity();
    _boot();
  }

  @override
  void dispose() {
    _connSub?.cancel();
    super.dispose();
  }

  Future<void> _watchConnectivity() async {
    bool isOff(List<ConnectivityResult> r) =>
        r.isEmpty || r.every((e) => e == ConnectivityResult.none);
    try {
      final first = await Connectivity().checkConnectivity();
      if (mounted) setState(() => _offline = isOff(first));
    } catch (_) {}
    _connSub = Connectivity().onConnectivityChanged.listen((r) {
      if (mounted) setState(() => _offline = isOff(r));
    }, onError: (_) {});
  }

  Future<void> _boot() async {
    setState(() {
      _stage = _Stage.loading;
      _bootError = null;
    });
    try {
      final cfg = await ConfigStore.load();
      if (cfg == null || !cfg.isValid) {
        if (mounted) {
          setState(() {
            _config = cfg;
            _stage = _Stage.setup;
          });
        }
        return;
      }
      await ConfigStore.ensureInitialized(cfg);
      _config = cfg;
      final user = Supabase.instance.client.auth.currentUser;
      if (user != null) {
        final check = await _repo.checkAdmin(user);
        if (check.isAdmin) {
          if (mounted) setState(() => _stage = _Stage.shell);
          return;
        }
        await Supabase.instance.client.auth.signOut();
        _loginNotice = 'دسترسی رد شد: این حساب مدیر نیست. ${check.reason}';
      }
      if (mounted) setState(() => _stage = _Stage.login);
    } catch (e) {
      if (mounted) {
        setState(() {
          _bootError = faError(e);
          _stage = _Stage.setup;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'مدیریت لایسنس دیتادیت',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      locale: const Locale('fa', 'IR'),
      supportedLocales: const [Locale('fa', 'IR'), Locale('en', 'US')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      builder: (context, child) => Directionality(
        textDirection: TextDirection.rtl,
        child: Stack(children: [
          Positioned.fill(child: child ?? const SizedBox.shrink()),
          Positioned(top: 0, left: 0, right: 0, child: SafeArea(bottom: false, child: OfflineBanner(offline: _offline))),
        ]),
      ),
      home: AnimatedSwitcher(
        duration: const Duration(milliseconds: 420),
        switchInCurve: Curves.easeOutCubic,
        switchOutCurve: Curves.easeInCubic,
        transitionBuilder: (child, anim) => FadeTransition(
          opacity: anim,
          child: SlideTransition(
              position: Tween(begin: const Offset(0, 0.025), end: Offset.zero).animate(anim),
              child: child),
        ),
        child: switch (_stage) {
          _Stage.loading => const _Splash(key: ValueKey('splash')),
          _Stage.setup => SetupPage(
              key: const ValueKey('setup'),
              initial: _config,
              bootError: _bootError,
              onDone: _boot,
            ),
          _Stage.login => LoginPage(
              key: const ValueKey('login'),
              repo: _repo,
              notice: _loginNotice,
              onLoggedIn: () => setState(() => _stage = _Stage.shell),
              onChangeConfig: () => setState(() => _stage = _Stage.setup),
            ),
          _Stage.shell => ShellPage(
              key: const ValueKey('shell'),
              repo: _repo,
              config: _config,
              onLogout: () => setState(() {
                _loginNotice = null;
                _stage = _Stage.login;
              }),
              onReconfigure: _boot,
            ),
        },
      ),
    );
  }
}

class _Splash extends StatelessWidget {
  const _Splash({super.key});
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: DecoratedBox(
        decoration: const BoxDecoration(
            gradient: LinearGradient(colors: C.hero, begin: Alignment.topRight, end: Alignment.bottomLeft)),
        child: Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Image.asset('assets/icons3d/license.png', width: 140, height: 140),
            const SizedBox(height: 10),
            Text('مدیریت لایسنس', style: display(34)),
            const SizedBox(height: 16),
            const SizedBox(
                width: 30, height: 30,
                child: CircularProgressIndicator(strokeWidth: 2.6, color: C.lime)),
            const SizedBox(height: 12),
            const Text('در حال آماده‌سازی پنل…', style: TextStyle(color: C.muted, fontSize: 12.5)),
          ]),
        ),
      ),
    );
  }
}

Widget authScaffold({required Widget child, required String icon3d}) {
  return Scaffold(
    body: DecoratedBox(
      decoration: const BoxDecoration(
          gradient: LinearGradient(colors: C.hero, begin: Alignment.topRight, end: Alignment.bottomLeft)),
      child: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: FadeSlideIn(child: child),
            ),
          ),
        ),
      ),
    ),
  );
}

// ───────────────────────── راه‌اندازی اتصال ─────────────────────────
class SetupPage extends StatefulWidget {
  const SetupPage({super.key, required this.initial, required this.onDone, this.bootError});
  final AppConfig? initial;
  final VoidCallback onDone;
  final String? bootError;
  @override
  State<SetupPage> createState() => _SetupPageState();
}

class _SetupPageState extends State<SetupPage> {
  final _form = GlobalKey<FormState>();
  late final _url = TextEditingController(text: widget.initial?.url ?? '');
  late final _key = TextEditingController(text: widget.initial?.anonKey ?? '');
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _url.dispose();
    _key.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final cfg = AppConfig(url: _url.text.trim(), anonKey: _key.text.trim(), fromDefine: false);
      if (!cfg.isValid) {
        throw const FormatException('آدرس یا کلید معتبر نیست.');
      }
      await ConfigStore.ensureInitialized(cfg);
      await ConfigStore.save(cfg.url, cfg.anonKey);
      widget.onDone();
    } catch (e) {
      if (mounted) {
        setState(() => _error = e is FormatException
            ? 'آدرس پروژه باید با https شروع شود و کلید anon/publishable کامل وارد شود.'
            : faError(e));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return authScaffold(
      icon3d: 'settings',
      child: GlassCard(
        padding: const EdgeInsets.all(26),
        radius: 30,
        child: Form(
          key: _form,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Center(child: Image.asset('assets/icons3d/settings.png', width: 104, height: 104)),
            const SizedBox(height: 8),
            Text('اتصال به Supabase', style: display(28), textAlign: TextAlign.center),
            const SizedBox(height: 6),
            const Text(
              'این پنل به همان پروژه Supabase اپ پرسنلی وصل می‌شود و هیچ داده نمونه‌ای ندارد. '
              'آدرس پروژه و کلید anon (یا publishable) را وارد کنید؛ یا هنگام ساخت با '
              '--dart-define=SUPABASE_URL و --dart-define=SUPABASE_ANON_KEY بدهید.',
              style: TextStyle(color: C.muted, fontSize: 12.5, height: 1.9),
              textAlign: TextAlign.center,
            ),
            if (widget.bootError != null || _error != null) ...[
              const SizedBox(height: 14),
              _Notice(text: _error ?? widget.bootError!, color: C.danger),
            ],
            const SizedBox(height: 20),
            TextFormField(
              controller: _url,
              keyboardType: TextInputType.url,
              textDirection: TextDirection.ltr,
              style: const TextStyle(color: C.text, fontSize: 13.5),
              decoration: const InputDecoration(
                labelText: 'آدرس پروژه (SUPABASE_URL)',
                hintText: 'https://xxxx.supabase.co',
                prefixIcon: Padding(
                    padding: EdgeInsets.all(13),
                    child: HugeIcon(icon: HugeIcons.strokeRoundedGlobe02, size: 19, color: C.muted)),
              ),
              validator: (v) {
                if (v == null || v.trim().isEmpty) return 'آدرس پروژه را وارد کنید.';
                final u = Uri.tryParse(v.trim());
                if (u == null || u.scheme != 'https' || u.host.isEmpty) {
                  return 'آدرس باید معتبر و با https شروع شود؛ مثل https://xxxx.supabase.co';
                }
                return null;
              },
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _key,
              textDirection: TextDirection.ltr,
              minLines: 2,
              maxLines: 3,
              style: const TextStyle(color: C.text, fontSize: 12),
              decoration: const InputDecoration(
                labelText: 'کلید anon / publishable',
                hintText: 'sb_publishable_… یا eyJ…',
                prefixIcon: Padding(
                    padding: EdgeInsets.all(13),
                    child: HugeIcon(icon: HugeIcons.strokeRoundedKey01, size: 19, color: C.muted)),
              ),
              validator: (v) {
                if (v == null || v.trim().isEmpty) return 'کلید anon/publishable را وارد کنید.';
                if (v.trim().length < 20) return 'کلید ناقص به نظر می‌رسد؛ کلید کامل را از داشبورد Supabase کپی کنید.';
                if (v.contains('service_role') || v.trim().startsWith('sb_secret_')) {
                  return 'کلید service_role/secret را هرگز در اپ وارد نکنید؛ فقط anon/publishable.';
                }
                return null;
              },
            ),
            const SizedBox(height: 20),
            LimeButton(
                label: 'ذخیره و اتصال',
                icon: HugeIcons.strokeRoundedLink01,
                loading: _saving,
                expand: true,
                onPressed: _save),
            const SizedBox(height: 14),
            const Text(
              'جدول‌های لازم: licenses، businesses، license_devices، profiles و app_versions. '
              'اسکریپت ساخت آن‌ها در supabase/license_schema.sql کنار پروژه است.',
              style: TextStyle(color: C.muted, fontSize: 11.5, height: 1.8),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text('نسخه ${faNum(appVersion)} (${faNum(appBuild)})',
                style: const TextStyle(color: C.muted, fontSize: 11), textAlign: TextAlign.center),
          ]),
        ),
      ),
    );
  }
}

class _Notice extends StatelessWidget {
  const _Notice({required this.text, required this.color});
  final String text;
  final Color color;
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.13),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.45)),
      ),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        HugeIcon(icon: HugeIcons.strokeRoundedAlertCircle, size: 18, color: color),
        const SizedBox(width: 9),
        Expanded(child: Text(text, style: TextStyle(color: color, fontSize: 12.5, height: 1.8))),
      ]),
    );
  }
}

// ───────────────────────── ورود مدیر ─────────────────────────
class LoginPage extends StatefulWidget {
  const LoginPage({super.key, required this.repo, required this.onLoggedIn, required this.onChangeConfig, this.notice});
  final AdminRepo repo;
  final VoidCallback onLoggedIn;
  final VoidCallback onChangeConfig;
  final String? notice;
  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _pass = TextEditingController();
  bool _loading = false;
  bool _showPass = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _pass.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await Supabase.instance.client.auth
          .signInWithPassword(email: _email.text.trim(), password: _pass.text);
      final user = res.user;
      if (user == null) throw const AuthException('ورود انجام نشد.');
      final check = await widget.repo.checkAdmin(user);
      if (!check.isAdmin) {
        await Supabase.instance.client.auth.signOut();
        if (mounted) {
          setState(() => _error =
              'دسترسی رد شد: این حساب مدیر نیست و اجازه ورود به پنل لایسنس را ندارد. ${check.reason}');
        }
        return;
      }
      widget.onLoggedIn();
    } catch (e) {
      if (mounted) setState(() => _error = faError(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return authScaffold(
      icon3d: 'license',
      child: GlassCard(
        padding: const EdgeInsets.all(26),
        radius: 30,
        child: Form(
          key: _form,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Center(child: Image.asset('assets/icons3d/license.png', width: 116, height: 116)),
            const SizedBox(height: 6),
            Text('پنل مدیریت لایسنس', style: display(30), textAlign: TextAlign.center),
            const SizedBox(height: 4),
            const Text('فقط مدیر سامانه می‌تواند وارد شود.',
                style: TextStyle(color: C.muted, fontSize: 12.5), textAlign: TextAlign.center),
            if (widget.notice != null || _error != null) ...[
              const SizedBox(height: 16),
              _Notice(text: _error ?? widget.notice!, color: C.danger),
            ],
            const SizedBox(height: 22),
            TextFormField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              textDirection: TextDirection.ltr,
              autofillHints: const [AutofillHints.email],
              style: const TextStyle(color: C.text, fontSize: 14),
              decoration: const InputDecoration(
                labelText: 'ایمیل مدیر',
                hintText: 'admin@example.com',
                prefixIcon: Padding(
                    padding: EdgeInsets.all(13),
                    child: HugeIcon(icon: HugeIcons.strokeRoundedMail01, size: 19, color: C.muted)),
              ),
              validator: vEmail,
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _pass,
              obscureText: !_showPass,
              textDirection: TextDirection.ltr,
              autofillHints: const [AutofillHints.password],
              onFieldSubmitted: (_) => _login(),
              style: const TextStyle(color: C.text, fontSize: 14),
              decoration: InputDecoration(
                labelText: 'رمز عبور',
                prefixIcon: const Padding(
                    padding: EdgeInsets.all(13),
                    child: HugeIcon(icon: HugeIcons.strokeRoundedLock, size: 19, color: C.muted)),
                suffixIcon: IconButton(
                  onPressed: () => setState(() => _showPass = !_showPass),
                  icon: HugeIcon(
                      icon: _showPass ? HugeIcons.strokeRoundedEyeOff : HugeIcons.strokeRoundedEye,
                      size: 19, color: C.muted),
                ),
              ),
              validator: (v) {
                if (v == null || v.isEmpty) return 'رمز عبور را وارد کنید.';
                if (v.length < 6) return 'رمز عبور دست‌کم ۶ نویسه است.';
                return null;
              },
            ),
            const SizedBox(height: 20),
            LimeButton(
                label: 'ورود به پنل',
                icon: HugeIcons.strokeRoundedLogin01,
                loading: _loading,
                expand: true,
                onPressed: _login),
            const SizedBox(height: 14),
            Center(
              child: TextButton(
                onPressed: widget.onChangeConfig,
                child: const Text('تغییر اتصال Supabase',
                    style: TextStyle(color: C.muted, fontSize: 12.5, fontFamily: 'Vazirmatn')),
              ),
            ),
            Text('نسخه ${faNum(appVersion)} (${faNum(appBuild)})',
                style: const TextStyle(color: C.muted, fontSize: 11), textAlign: TextAlign.center),
          ]),
        ),
      ),
    );
  }
}

// ───────────────────────── به‌روزرسانی درون‌برنامه‌ای ─────────────────────────
Future<void> openUpdate(BuildContext context, AppVersionRow v) async {
  // روی وب: بارگذاری دوباره صفحه، نسخه تازه را می‌آورد.
  const isWeb = kIsWeb;
  if (isWeb && v.downloadUrl.isEmpty) {
    final ok = await launchUrl(Uri.base, webOnlyWindowName: '_self');
    if (!ok && context.mounted) snack(context, 'بارگذاری دوباره انجام نشد؛ صفحه را دستی تازه کنید (Ctrl+R).', error: true);
    return;
  }
  if (v.downloadUrl.isNotEmpty) {
    final uri = Uri.tryParse(v.downloadUrl);
    if (uri != null && await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
      return;
    }
    await Clipboard.setData(ClipboardData(text: v.downloadUrl));
    if (context.mounted) snack(context, 'لینک دانلود کپی شد؛ در مرورگر بازش کنید.');
    return;
  }
  if (isWeb) {
    await launchUrl(Uri.base, webOnlyWindowName: '_self');
  } else if (context.mounted) {
    snack(context, 'لینک دانلودی برای این نسخه ثبت نشده است.', error: true);
  }
}

/// بررسی نسخه؛ خروجی: رکورد اجباری اگر باید صفحه اجباری نشان داده شود.
Future<AppVersionRow?> checkForUpdate(BuildContext context, AdminRepo repo,
    {bool manual = false}) async {
  AppVersionRow? latest;
  try {
    latest = await repo.latestVersion(appSlug);
  } catch (e) {
    if (manual && context.mounted) {
      snack(context, isMissingTable(e)
          ? 'جدول app_versions هنوز ساخته نشده است؛ اسکریپت supabase/license_schema.sql را اجرا کنید.'
          : faError(e), error: true);
    }
    return null;
  }
  if (latest == null || !latest.isNewerThanCurrent) {
    if (manual && context.mounted) {
      snack(context, 'نسخه شما به‌روز است (${faNum(appVersion)}).');
    }
    return null;
  }
  if (latest.currentBelowMin || latest.forceUpdate) return latest;
  if (context.mounted) {
    await showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        elevation: 0,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: GlassCard(
            radius: 30,
            padding: const EdgeInsets.all(24),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Center(child: Image.asset('assets/icons3d/subscription.png', width: 96, height: 96)),
              const SizedBox(height: 8),
              Text('نسخه تازه آماده است', style: display(26), textAlign: TextAlign.center),
              const SizedBox(height: 4),
              Text(
                'نسخه ${faNum(latest!.version)} (${faNum(latest.build)}) منتشر شده؛ نسخه فعلی شما ${faNum(appVersion)} (${faNum(appBuild)}) است.',
                style: const TextStyle(color: C.muted, fontSize: 12.5, height: 1.8),
                textAlign: TextAlign.center,
              ),
              if (latest.changelog.isNotEmpty) ...[
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                      color: C.surfaceAlt.withValues(alpha: 0.65),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: C.border)),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Text('تغییرات این نسخه',
                        style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: C.lime)),
                    const SizedBox(height: 6),
                    Text(latest.changelog,
                        style: const TextStyle(color: C.text2, fontSize: 12.5, height: 1.9)),
                  ]),
                ),
              ],
              const SizedBox(height: 20),
              Row(children: [
                Expanded(
                    child: GhostButton(label: 'بعداً', onPressed: () => Navigator.pop(ctx))),
                const SizedBox(width: 10),
                Expanded(
                  child: LimeButton(
                    label: 'به‌روزرسانی کن',
                    icon: HugeIcons.strokeRoundedDownload01,
                    expand: true,
                    onPressed: () {
                      Navigator.pop(ctx);
                      openUpdate(context, latest!);
                    },
                  ),
                ),
              ]),
            ]),
          ),
        ),
      ),
    );
  }
  return null;
}

class ForceUpdatePage extends StatelessWidget {
  const ForceUpdatePage({super.key, required this.version, required this.onLogout});
  final AppVersionRow version;
  final VoidCallback onLogout;
  @override
  Widget build(BuildContext context) {
    return authScaffold(
      icon3d: 'subscription',
      child: GlassCard(
        padding: const EdgeInsets.all(26),
        radius: 30,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Center(child: Image.asset('assets/icons3d/subscription.png', width: 120, height: 120)),
          const SizedBox(height: 8),
          Text('به‌روزرسانی اجباری', style: display(30), textAlign: TextAlign.center),
          const SizedBox(height: 8),
          Text(
            version.currentBelowMin
                ? 'نسخه فعلی شما (${faNum(appVersion)}) از حداقل نسخه پشتیبانی‌شده (${faNum(version.minSupported)}) قدیمی‌تر است و دیگر پشتیبانی نمی‌شود.'
                : 'برای ادامه کار با پنل، به‌روزرسانی به نسخه ${faNum(version.version)} الزامی است.',
            style: const TextStyle(color: C.muted, fontSize: 13, height: 1.9),
            textAlign: TextAlign.center,
          ),
          if (version.changelog.isNotEmpty) ...[
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                  color: C.surfaceAlt.withValues(alpha: 0.65),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: C.border)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('تغییرات نسخه تازه',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: C.lime)),
                const SizedBox(height: 6),
                Text(version.changelog, style: const TextStyle(color: C.text2, fontSize: 12.5, height: 1.9)),
              ]),
            ),
          ],
          const SizedBox(height: 22),
          LimeButton(
            label: 'به‌روزرسانی کن',
            icon: HugeIcons.strokeRoundedDownload01,
            expand: true,
            onPressed: () => openUpdate(context, version),
          ),
          const SizedBox(height: 12),
          Center(
            child: TextButton(
              onPressed: onLogout,
              child: const Text('خروج از حساب',
                  style: TextStyle(color: C.muted, fontSize: 12.5, fontFamily: 'Vazirmatn')),
            ),
          ),
          Text('نسخه فعلی ${faNum(appVersion)} (${faNum(appBuild)}) • نسخه تازه ${faNum(version.version)} (${faNum(version.build)})',
              style: const TextStyle(color: C.muted, fontSize: 11), textAlign: TextAlign.center),
        ]),
      ),
    );
  }
}

// ───────────────────────── پوسته و ناوبری ─────────────────────────
class _Dest {
  const _Dest(this.label, this.icon, this.icon3d);
  final String label;
  final List<List<dynamic>> icon;
  final String icon3d;
}

const _dests = [
  _Dest('داشبورد', HugeIcons.strokeRoundedDashboardSquare01, 'dashboard'),
  _Dest('لایسنس‌ها', HugeIcons.strokeRoundedKey01, 'license'),
  _Dest('کسب‌وکارها', HugeIcons.strokeRoundedStore01, 'personnel'),
  _Dest('پلن‌ها', HugeIcons.strokeRoundedTag01, 'subscription'),
  _Dest('دستگاه‌ها', HugeIcons.strokeRoundedSmartPhone01, 'attendance'),
  _Dest('نسخه‌های اپ', HugeIcons.strokeRoundedDownload01, 'backup'),
  _Dest('تنظیمات', HugeIcons.strokeRoundedSettings01, 'settings'),
];

class ShellPage extends StatefulWidget {
  const ShellPage({super.key, required this.repo, required this.onLogout, required this.onReconfigure, this.config});
  final AdminRepo repo;
  final VoidCallback onLogout;
  final VoidCallback onReconfigure;
  final AppConfig? config;
  @override
  State<ShellPage> createState() => _ShellPageState();
}

class _ShellPageState extends State<ShellPage> {
  int _index = 0;
  AppVersionRow? _forced;
  bool _updateChecked = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _checkUpdate());
  }

  Future<void> _checkUpdate() async {
    if (_updateChecked) return;
    _updateChecked = true;
    final forced = await checkForUpdate(context, widget.repo);
    if (mounted && forced != null) setState(() => _forced = forced);
  }

  Future<void> _logout() async {
    try {
      await Supabase.instance.client.auth.signOut();
    } catch (_) {}
    widget.onLogout();
  }

  @override
  Widget build(BuildContext context) {
    if (_forced != null) {
      return ForceUpdatePage(version: _forced!, onLogout: _logout);
    }
    final wide = MediaQuery.sizeOf(context).width >= 900;
    final pages = [
      DashboardPage(repo: widget.repo, onGoLicenses: () => setState(() => _index = 1)),
      LicensesPage(repo: widget.repo),
      BusinessesPage(repo: widget.repo),
      PlansPage(repo: widget.repo),
      DevicesPage(repo: widget.repo),
      VersionsPage(repo: widget.repo),
      SettingsPage(
        repo: widget.repo,
        config: widget.config,
        onLogout: _logout,
        onReconfigure: widget.onReconfigure,
        onForcedUpdate: (v) => setState(() => _forced = v),
      ),
    ];
    final body = AnimatedSwitcher(
      duration: const Duration(milliseconds: 380),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      transitionBuilder: (child, anim) => FadeTransition(
        opacity: anim,
        child: SlideTransition(
            position: Tween(begin: const Offset(-0.025, 0), end: Offset.zero).animate(anim),
            child: child),
      ),
      child: KeyedSubtree(key: ValueKey(_index), child: pages[_index]),
    );

    if (wide) {
      return Scaffold(
        body: Row(children: [
          _Sidebar(index: _index, onSelect: (i) => setState(() => _index = i), onLogout: _logout),
          Expanded(child: SafeArea(child: body)),
        ]),
      );
    }
    return Scaffold(
      body: SafeArea(bottom: false, child: body),
      bottomNavigationBar: _BottomNav(index: _index, onSelect: (i) => setState(() => _index = i)),
    );
  }
}

class _Sidebar extends StatelessWidget {
  const _Sidebar({required this.index, required this.onSelect, required this.onLogout});
  final int index;
  final ValueChanged<int> onSelect;
  final VoidCallback onLogout;
  @override
  Widget build(BuildContext context) {
    final email = Supabase.instance.client.auth.currentUser?.email ?? '';
    return Container(
      width: 252,
      margin: const EdgeInsets.all(14),
      child: GlassCard(
        radius: 28,
        padding: const EdgeInsets.fromLTRB(14, 20, 14, 14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Image.asset('assets/icons3d/license.png', width: 52, height: 52),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('مدیریت لایسنس', style: display(21)),
                const Text('پنل مدیر دیتادیت', style: TextStyle(color: C.muted, fontSize: 11)),
              ]),
            ),
          ]),
          const SizedBox(height: 22),
          for (var i = 0; i < _dests.length; i++) ...[
            _NavItem(dest: _dests[i], selected: i == index, onTap: () => onSelect(i)),
            const SizedBox(height: 6),
          ],
          const Spacer(),
          if (email.isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              child: Text(email,
                  style: const TextStyle(color: C.muted, fontSize: 11.5),
                  textDirection: TextDirection.ltr,
                  overflow: TextOverflow.ellipsis),
            ),
          _NavItem(
            dest: const _Dest('خروج', HugeIcons.strokeRoundedLogout01, 'settings'),
            selected: false,
            danger: true,
            onTap: onLogout,
          ),
          const SizedBox(height: 8),
          Text('نسخه ${faNum(appVersion)} (${faNum(appBuild)})',
              style: const TextStyle(color: C.muted, fontSize: 10.5), textAlign: TextAlign.center),
        ]),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({required this.dest, required this.selected, required this.onTap, this.danger = false});
  final _Dest dest;
  final bool selected;
  final VoidCallback onTap;
  final bool danger;
  @override
  Widget build(BuildContext context) {
    final fg = danger ? C.danger : selected ? C.bg : C.text2;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: selected ? C.lime : Colors.transparent,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(children: [
            HugeIcon(icon: dest.icon, size: 20, color: fg),
            const SizedBox(width: 11),
            Text(dest.label,
                style: TextStyle(color: fg, fontSize: 13.5, fontWeight: FontWeight.w700)),
          ]),
        ),
      ),
    );
  }
}

class _BottomNav extends StatelessWidget {
  const _BottomNav({required this.index, required this.onSelect});
  final int index;
  final ValueChanged<int> onSelect;
  @override
  Widget build(BuildContext context) {
    // چهار مقصد اصلی + «بیشتر» برای بقیه بخش‌ها.
    const mainIdx = [0, 1, 2, 6];
    final inMore = !mainIdx.contains(index);
    Widget item(int? i, String label, List<List<dynamic>> icon, VoidCallback onTap, bool selected) {
      return Expanded(
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: onTap,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 260),
              curve: Curves.easeOutCubic,
              padding: const EdgeInsets.symmetric(vertical: 8),
              decoration: BoxDecoration(
                color: selected ? C.lime.withValues(alpha: 0.18) : Colors.transparent,
                borderRadius: BorderRadius.circular(18),
              ),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                HugeIcon(icon: icon, size: 21, color: selected ? C.lime : C.muted),
                const SizedBox(height: 3),
                Text(label,
                    style: TextStyle(
                        color: selected ? C.lime : C.muted, fontSize: 10.5, fontWeight: FontWeight.w700)),
              ]),
            ),
          ),
        ),
      );
    }

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
        child: GlassCard(
          radius: 26,
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          child: Row(children: [
            for (final i in mainIdx)
              item(i, _dests[i].label, _dests[i].icon, () => onSelect(i), index == i),
            item(null, 'بیشتر', HugeIcons.strokeRoundedMenu01, () => _moreSheet(context), inMore),
          ]),
        ),
      ),
    );
  }

  void _moreSheet(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 8, 14, 14),
          child: GlassCard(
            radius: 28,
            padding: const EdgeInsets.all(16),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text('بخش‌های پنل', style: display(22)),
              const SizedBox(height: 12),
              for (final i in [3, 4, 5])
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(18),
                      onTap: () {
                        Navigator.pop(ctx);
                        onSelect(i);
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        decoration: BoxDecoration(
                          color: index == i ? C.lime.withValues(alpha: 0.16) : C.surfaceAlt.withValues(alpha: 0.6),
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: index == i ? C.lime.withValues(alpha: 0.5) : C.border),
                        ),
                        child: Row(children: [
                          Image.asset('assets/icons3d/${_dests[i].icon3d}.png', width: 40, height: 40),
                          const SizedBox(width: 12),
                          Text(_dests[i].label,
                              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: C.text)),
                          const Spacer(),
                          const HugeIcon(icon: HugeIcons.strokeRoundedArrowLeft01, size: 17, color: C.muted),
                        ]),
                      ),
                    ),
                  ),
                ),
            ]),
          ),
        ),
      ),
    );
  }
}

/// قاب صفحه با اسکرول و کشیدن برای تازه‌سازی.
class PageScaffold extends StatelessWidget {
  const PageScaffold({super.key, required this.child, this.onRefresh});
  final Widget child;
  final Future<void> Function()? onRefresh;
  @override
  Widget build(BuildContext context) {
    final scroll = SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(18, 20, 18, 110),
      child: Center(
        child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 1180), child: child),
      ),
    );
    if (onRefresh == null) return scroll;
    return RefreshIndicator(color: C.lime, backgroundColor: C.surface, onRefresh: onRefresh!, child: scroll);
  }
}

// ───────────────────────── داشبورد ─────────────────────────
class DashboardPage extends StatefulWidget {
  const DashboardPage({super.key, required this.repo, required this.onGoLicenses});
  final AdminRepo repo;
  final VoidCallback onGoLicenses;
  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  bool _loading = true;
  String? _error;
  List<License> _licenses = [];
  List<Business> _businesses = [];
  int _deviceCount = 0;
  bool _devicesMissing = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await Future.wait<dynamic>([
        widget.repo.licenses(),
        widget.repo.businesses().catchError((Object e) {
          if (isMissingTable(e)) return <Business>[];
          throw e;
        }),
      ]);
      var devices = 0;
      var missing = false;
      try {
        devices = (await widget.repo.devices()).length;
      } catch (e) {
        missing = isMissingTable(e);
        if (!missing) rethrow;
      }
      if (!mounted) return;
      setState(() {
        _licenses = results[0] as List<License>;
        _businesses = results[1] as List<Business>;
        _deviceCount = devices;
        _devicesMissing = missing;
        _loading = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = faError(e);
          _loading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final active = _licenses.where((l) => l.status == LicStatus.active).length;
    final expired = _licenses.where((l) => l.status == LicStatus.expired).length;
    final suspended = _licenses.where((l) => l.status == LicStatus.suspended).length;
    final revenue = _licenses.fold<num>(0, (s, l) => s + l.price);
    final cutoff = DateTime.now().subtract(const Duration(days: 30));
    final newBiz = _businesses.where((b) => b.createdAt != null && b.createdAt!.isAfter(cutoff)).length;
    final expiringSoon = _licenses
        .where((l) => l.status == LicStatus.active && (l.daysLeft ?? 999) <= 14)
        .toList()
      ..sort((a, b) => (a.daysLeft ?? 0).compareTo(b.daysLeft ?? 0));
    final revenueByPlan = <String, num>{for (final p in planNames) p: 0};
    for (final l in _licenses) {
      revenueByPlan[l.plan] = (revenueByPlan[l.plan] ?? 0) + l.price;
    }

    return PageScaffold(
      onRefresh: _load,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        PageHeader(
          title: 'داشبورد',
          subtitle: 'نمای کلی لایسنس‌ها، درآمد و کسب‌وکارها',
          actions: [IconBtn(icon: HugeIcons.strokeRoundedRefresh, tooltip: 'تازه‌سازی', onTap: _load)],
        ),
        const SizedBox(height: 18),
        if (_loading)
          const SkeletonList(count: 4, height: 110)
        else if (_error != null)
          SizedBox(height: 420, child: ErrorState(message: _error!, onRetry: _load))
        else if (_licenses.isEmpty && _businesses.isEmpty)
          SizedBox(
            height: 460,
            child: EmptyState(
              icon3d: 'dashboard',
              title: 'هنوز داده‌ای نیست',
              subtitle: 'اولین لایسنس را بسازید تا آمار داشبورد، درآمد و نمودارها اینجا زنده شوند.',
              actionLabel: 'رفتن به لایسنس‌ها',
              onAction: widget.onGoLicenses,
            ),
          )
        else ...[
          FadeSlideIn(child: _hero(active, revenue)),
          const SizedBox(height: 14),
          LayoutBuilder(builder: (context, cons) {
            final cols = cons.maxWidth >= 900 ? 4 : cons.maxWidth >= 560 ? 3 : 2;
            final tiles = <Widget>[
              _StatTile(icon3d: 'license', label: 'لایسنس فعال', value: active, color: C.lime),
              _StatTile(icon3d: 'subscription', label: 'منقضی‌شده', value: expired, color: C.warning),
              _StatTile(icon3d: 'backup', label: 'معلق', value: suspended, color: C.danger),
              _StatTile(icon3d: 'invoice', label: 'درآمد کل (تومان)', value: revenue, money: true, color: C.limeBright),
              _StatTile(icon3d: 'personnel', label: 'کسب‌وکار جدید (۳۰ روز)', value: newBiz, color: C.info),
              _StatTile(
                  icon3d: 'reports',
                  label: _devicesMissing ? 'دستگاه فعال (جدول نیست)' : 'دستگاه فعال',
                  value: _deviceCount,
                  color: C.lime),
            ];
            return GridView.count(
              crossAxisCount: cols,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: cons.maxWidth >= 560 ? 1.55 : 1.28,
              children: [
                for (var i = 0; i < tiles.length; i++) FadeSlideIn(index: i + 1, child: tiles[i]),
              ],
            );
          }),
          const SizedBox(height: 14),
          LayoutBuilder(builder: (context, cons) {
            final chart = _RevenueChart(data: revenueByPlan);
            final pie = _StatusPie(active: active, expired: expired, suspended: suspended);
            if (cons.maxWidth >= 900) {
              return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(flex: 3, child: FadeSlideIn(index: 3, child: chart)),
                const SizedBox(width: 14),
                Expanded(flex: 2, child: FadeSlideIn(index: 4, child: pie)),
              ]);
            }
            return Column(children: [
              FadeSlideIn(index: 3, child: chart),
              const SizedBox(height: 14),
              FadeSlideIn(index: 4, child: pie),
            ]);
          }),
          const SizedBox(height: 14),
          FadeSlideIn(
            index: 5,
            child: GlassCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [
                  Image.asset('assets/icons3d/reports.png', width: 44, height: 44),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      const Text('نزدیک به انقضا', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                      Text('لایسنس‌های فعالی که تا ۱۴ روز دیگر تمام می‌شوند',
                          style: const TextStyle(color: C.muted, fontSize: 11.5)),
                    ]),
                  ),
                  GhostButton(label: 'همه لایسنس‌ها', icon: HugeIcons.strokeRoundedArrowLeft01, onPressed: widget.onGoLicenses),
                ]),
                const SizedBox(height: 12),
                if (expiringSoon.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 18),
                    child: Column(children: [
                      HugeIcon(icon: HugeIcons.strokeRoundedCheckmarkCircle01, size: 30, color: C.lime),
                      SizedBox(height: 8),
                      Text('هیچ لایسنسی به‌زودی منقضی نمی‌شود.',
                          style: TextStyle(color: C.muted, fontSize: 13)),
                    ]),
                  )
                else
                  for (final l in expiringSoon.take(6))
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Row(children: [
                        const HugeIcon(icon: HugeIcons.strokeRoundedClock01, size: 18, color: C.warning),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(l.businessName,
                                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
                            Text('${l.plan} • ${l.key}',
                                style: const TextStyle(color: C.muted, fontSize: 11.5),
                                textDirection: TextDirection.ltr,
                                textAlign: TextAlign.right),
                          ]),
                        ),
                        Text(
                          (l.daysLeft ?? 0) <= 0 ? 'امروز تمام می‌شود' : '${faNum(l.daysLeft)} روز مانده',
                          style: const TextStyle(color: C.warning, fontWeight: FontWeight.w700, fontSize: 12),
                        ),
                      ]),
                    ),
              ]),
            ),
          ),
        ],
      ]),
    );
  }

  Widget _hero(int active, num revenue) {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: C.hero, begin: Alignment.centerRight, end: Alignment.centerLeft),
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: C.lime.withValues(alpha: 0.35)),
      ),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('لایسنس‌های فعال', style: TextStyle(color: C.lime.withValues(alpha: 0.9), fontSize: 12.5, fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            CounterUp(value: active, style: display(44, color: C.lime)),
            const SizedBox(height: 4),
            Text('درآمد ثبت‌شده: ${faMoney(revenue)} تومان',
                style: const TextStyle(color: C.text2, fontSize: 12.5)),
          ]),
        ),
        Image.asset('assets/icons3d/dashboard.png', width: 104, height: 104),
      ]),
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({required this.icon3d, required this.label, required this.value, required this.color, this.money = false});
  final String icon3d;
  final String label;
  final num value;
  final Color color;
  final bool money;
  @override
  Widget build(BuildContext context) {
    return GlassCard(
      padding: const EdgeInsets.all(15),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Image.asset('assets/icons3d/$icon3d.png', width: 42, height: 42),
          const Spacer(),
          Container(width: 8, height: 8, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
        ]),
        const Spacer(),
        CounterUp(value: value, money: money,
            style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w800, color: C.text)),
        const SizedBox(height: 3),
        Text(label, style: const TextStyle(color: C.muted, fontSize: 11.5), maxLines: 1, overflow: TextOverflow.ellipsis),
      ]),
    );
  }
}

class _RevenueChart extends StatelessWidget {
  const _RevenueChart({required this.data});
  final Map<String, num> data;
  @override
  Widget build(BuildContext context) {
    // ترتیب RTL نمودار: اولین پلن (پایه) سمت راست قرار می‌گیرد.
    final entries = data.entries.toList().reversed.toList();
    final maxY = entries.fold<num>(0, (m, e) => max(m, e.value)).toDouble();
    return GlassCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Image.asset('assets/icons3d/reports.png', width: 44, height: 44),
          const SizedBox(width: 10),
          const Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('درآمد بر اساس پلن', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
              Text('مجموع قیمت لایسنس‌های هر پلن (تومان)', style: TextStyle(color: C.muted, fontSize: 11.5)),
            ]),
          ),
        ]),
        const SizedBox(height: 18),
        if (maxY == 0)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 34),
            child: Column(children: [
              HugeIcon(icon: HugeIcons.strokeRoundedChartLineData01, size: 32, color: C.muted),
              SizedBox(height: 10),
              Text('هنوز درآمدی ثبت نشده است.', style: TextStyle(color: C.muted, fontSize: 13)),
              SizedBox(height: 4),
              Text('با ساخت اولین لایسنس پولی، نمودار اینجا رسم می‌شود.',
                  style: TextStyle(color: C.muted, fontSize: 11.5)),
            ]),
          )
        else
          SizedBox(
            height: 220,
            child: BarChart(
              BarChartData(
                maxY: maxY * 1.18,
                alignment: BarChartAlignment.spaceAround,
                borderData: FlBorderData(show: false),
                gridData: FlGridData(
                  show: true,
                  drawVerticalLine: false,
                  getDrawingHorizontalLine: (_) => FlLine(color: C.border.withValues(alpha: 0.55), strokeWidth: 1),
                ),
                titlesData: FlTitlesData(
                  topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 52,
                      getTitlesWidget: (v, _) => Text(
                        v >= 1000000 ? '${faNum((v / 1000000).toStringAsFixed(v % 1000000 == 0 ? 0 : 1))}م' : faMoney(v),
                        style: const TextStyle(color: C.muted, fontSize: 10, fontFamily: 'Vazirmatn'),
                      ),
                    ),
                  ),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 34,
                      getTitlesWidget: (v, _) {
                        final i = v.toInt();
                        if (i < 0 || i >= entries.length) return const SizedBox.shrink();
                        return Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Text(entries[i].key,
                              style: const TextStyle(color: C.text2, fontSize: 11.5, fontFamily: 'Vazirmatn', fontWeight: FontWeight.w600)),
                        );
                      },
                    ),
                  ),
                ),
                barTouchData: BarTouchData(
                  touchTooltipData: BarTouchTooltipData(
                    getTooltipColor: (_) => C.surfaceHigh,
                    getTooltipItem: (group, _, rod, _) => BarTooltipItem(
                      '${entries[group.x].key}\n${faMoney(rod.toY)} تومان',
                      const TextStyle(color: C.text, fontFamily: 'Vazirmatn', fontSize: 12, fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
                barGroups: [
                  for (var i = 0; i < entries.length; i++)
                    BarChartGroupData(x: i, barRods: [
                      BarChartRodData(
                        toY: entries[i].value.toDouble(),
                        width: 34,
                        borderRadius: const BorderRadius.vertical(top: Radius.circular(10)),
                        gradient: const LinearGradient(
                            colors: [C.limeDeep, C.lime], begin: Alignment.bottomCenter, end: Alignment.topCenter),
                        backDrawRodData: BackgroundBarChartRodData(
                            show: true, toY: maxY * 1.18, color: C.surfaceAlt.withValues(alpha: 0.55)),
                      ),
                    ]),
                ],
              ),
              duration: const Duration(milliseconds: 850),
              curve: Curves.easeOutCubic,
            ),
          ),
      ]),
    );
  }
}

class _StatusPie extends StatelessWidget {
  const _StatusPie({required this.active, required this.expired, required this.suspended});
  final int active;
  final int expired;
  final int suspended;
  @override
  Widget build(BuildContext context) {
    final total = active + expired + suspended;
    Widget legend(String label, int v, Color color) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: Row(children: [
            Container(width: 10, height: 10, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
            const SizedBox(width: 8),
            Expanded(child: Text(label, style: const TextStyle(fontSize: 12.5, color: C.text2))),
            Text(faNum(v), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
          ]),
        );
    return GlassCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Image.asset('assets/icons3d/subscription.png', width: 44, height: 44),
          const SizedBox(width: 10),
          const Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('وضعیت لایسنس‌ها', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
              Text('سهم هر وضعیت از کل', style: TextStyle(color: C.muted, fontSize: 11.5)),
            ]),
          ),
        ]),
        const SizedBox(height: 14),
        if (total == 0)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 30),
            child: Column(children: [
              HugeIcon(icon: HugeIcons.strokeRoundedKey01, size: 32, color: C.muted),
              SizedBox(height: 10),
              Text('لایسنسی برای نمایش وضعیت نیست.', style: TextStyle(color: C.muted, fontSize: 13)),
            ]),
          )
        else ...[
          SizedBox(
            height: 168,
            child: Stack(alignment: Alignment.center, children: [
              PieChart(
                PieChartData(
                  sectionsSpace: 3,
                  centerSpaceRadius: 52,
                  startDegreeOffset: -90,
                  sections: [
                    if (active > 0)
                      PieChartSectionData(value: active.toDouble(), color: C.lime, radius: 30, showTitle: false),
                    if (expired > 0)
                      PieChartSectionData(value: expired.toDouble(), color: C.warning, radius: 30, showTitle: false),
                    if (suspended > 0)
                      PieChartSectionData(value: suspended.toDouble(), color: C.danger, radius: 30, showTitle: false),
                  ],
                ),
                duration: const Duration(milliseconds: 850),
                curve: Curves.easeOutCubic,
              ),
              Column(mainAxisSize: MainAxisSize.min, children: [
                CounterUp(value: total, style: display(30)),
                const Text('کل لایسنس', style: TextStyle(color: C.muted, fontSize: 11)),
              ]),
            ]),
          ),
          const SizedBox(height: 8),
          legend('فعال', active, C.lime),
          legend('منقضی', expired, C.warning),
          legend('معلق', suspended, C.danger),
        ],
      ]),
    );
  }
}

// ───────────────────────── حرکت (iOS-soft) ─────────────────────────
bool reducedMotion(BuildContext context) => MediaQuery.disableAnimationsOf(context);

/// نمایش فرم/جزئیات با حرکت push ملایم RTL (فقط transform/opacity).
Future<T?> showAppSheet<T>(BuildContext context, Widget child) {
  final reduce = reducedMotion(context);
  return showGeneralDialog<T>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'بستن',
    barrierColor: Colors.black.withValues(alpha: 0.55),
    transitionDuration: reduce ? Duration.zero : const Duration(milliseconds: 380),
    pageBuilder: (_, _, _) => child,
    transitionBuilder: (ctx, anim, _, c) {
      final curved = CurvedAnimation(parent: anim, curve: Curves.easeOutCubic, reverseCurve: Curves.easeInCubic);
      return FadeTransition(
        opacity: curved,
        child: SlideTransition(
          // در RTL صفحه تازه از سمت چپ وارد می‌شود (push) با پارالاکس ملایم.
          position: Tween(begin: const Offset(-0.06, 0.035), end: Offset.zero).animate(curved),
          child: ScaleTransition(
            scale: Tween(begin: 0.975, end: 1.0).animate(curved),
            child: c,
          ),
        ),
      );
    },
  );
}

/// قاب فرم به‌صورت دیالوگ شیشه‌ای واکنش‌گرا.
class FormSheet extends StatelessWidget {
  const FormSheet({super.key, required this.title, required this.icon3d, required this.child});
  final String title;
  final String icon3d;
  final Widget child;
  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: GlassCard(
          radius: 30,
          padding: const EdgeInsets.all(22),
          child: SingleChildScrollView(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
              Row(children: [
                Image.asset('assets/icons3d/$icon3d.png', width: 48, height: 48),
                const SizedBox(width: 11),
                Expanded(child: Text(title, style: display(24))),
                IconBtn(
                    icon: HugeIcons.strokeRoundedCancel01,
                    tooltip: 'بستن',
                    onTap: () => Navigator.pop(context)),
              ]),
              const SizedBox(height: 18),
              child,
            ]),
          ),
        ),
      ),
    );
  }
}

Widget formField({
  required TextEditingController controller,
  required String label,
  String? hint,
  List<List<dynamic>>? icon,
  TextInputType? keyboard,
  bool ltr = false,
  int minLines = 1,
  int maxLines = 1,
  String? Function(String?)? validator,
  ValueChanged<String>? onChanged,
  bool readOnly = false,
  Widget? suffix,
}) {
  return Padding(
    padding: const EdgeInsets.only(bottom: 13),
    child: TextFormField(
      controller: controller,
      keyboardType: keyboard,
      textDirection: ltr ? TextDirection.ltr : null,
      minLines: minLines,
      maxLines: maxLines,
      readOnly: readOnly,
      onChanged: onChanged,
      validator: validator,
      style: const TextStyle(color: C.text, fontSize: 13.5),
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        prefixIcon: icon == null
            ? null
            : Padding(padding: const EdgeInsets.all(13), child: HugeIcon(icon: icon, size: 18, color: C.muted)),
        suffixIcon: suffix,
      ),
    ),
  );
}

Widget planDropdown({
  required String value,
  required List<String> options,
  required ValueChanged<String> onChanged,
  String label = 'پلن',
}) {
  return Padding(
    padding: const EdgeInsets.only(bottom: 13),
    child: DropdownButtonFormField<String>(
      initialValue: options.contains(value) ? value : options.first,
      dropdownColor: C.surfaceHigh,
      style: const TextStyle(color: C.text, fontFamily: 'Vazirmatn', fontSize: 13.5),
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: const Padding(
            padding: EdgeInsets.all(13),
            child: HugeIcon(icon: HugeIcons.strokeRoundedTag01, size: 18, color: C.muted)),
      ),
      icon: const HugeIcon(icon: HugeIcons.strokeRoundedArrowDown01, size: 18, color: C.muted),
      items: [for (final o in options) DropdownMenuItem(value: o, child: Text(o))],
      onChanged: (v) {
        if (v != null) onChanged(v);
      },
    ),
  );
}

// ───────────────────────── لایسنس‌ها ─────────────────────────
class LicensesPage extends StatefulWidget {
  const LicensesPage({super.key, required this.repo});
  final AdminRepo repo;
  @override
  State<LicensesPage> createState() => _LicensesPageState();
}

class _LicensesPageState extends State<LicensesPage> {
  bool _loading = true;
  String? _error;
  List<License> _all = [];
  List<PlanDef> _plans = PlanDef.defaults();
  String _query = '';
  LicStatus? _statusFilter;
  String? _planFilter;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final list = await widget.repo.licenses();
      try {
        _plans = (await widget.repo.loadPlans()).plans;
      } catch (_) {
        _plans = PlanDef.defaults();
      }
      if (mounted) {
        setState(() {
          _all = list;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = faError(e);
          _loading = false;
        });
      }
    }
  }

  List<License> get _filtered {
    final q = _query.trim().toLowerCase();
    return _all.where((l) {
      if (_statusFilter != null && l.status != _statusFilter) return false;
      if (_planFilter != null && l.plan != _planFilter) return false;
      if (q.isEmpty) return true;
      return l.key.toLowerCase().contains(q) ||
          l.businessName.toLowerCase().contains(q) ||
          l.contactEmail.toLowerCase().contains(q) ||
          l.plan.contains(q);
    }).toList();
  }

  Future<void> _createOrEdit([License? existing]) async {
    final saved = await showAppSheet<bool>(
      context,
      LicenseForm(repo: widget.repo, plans: _plans, existing: existing),
    );
    if (saved == true) {
      if (mounted) snack(context, existing == null ? 'لایسنس ساخته شد.' : 'تغییرات لایسنس ذخیره شد.');
      _load();
    }
  }

  Future<void> _extend(License l) async {
    final ctrl = TextEditingController(text: '۳۰');
    final ok = await showAppSheet<bool>(
      context,
      FormSheet(
        title: 'تمدید لایسنس',
        icon3d: 'subscription',
        child: _ExtendForm(controller: ctrl, license: l),
      ),
    );
    if (ok != true || !mounted) return;
    final days = parseFaInt(ctrl.text);
    if (days <= 0) {
      snack(context, 'تعداد روزهای تمدید باید بیشتر از صفر باشد.', error: true);
      return;
    }
    try {
      final base = (l.expiresAt != null && l.expiresAt!.isAfter(DateTime.now()))
          ? l.expiresAt!
          : DateTime.now();
      await widget.repo.updateLicense(l.id, {
        'expires_at': base.add(Duration(days: days)).toUtc().toIso8601String(),
        if (l.status == LicStatus.expired) 'status': 'active',
      });
      if (mounted) snack(context, 'لایسنس ${faNum(days)} روز تمدید شد.');
      _load();
    } catch (e) {
      if (mounted) snack(context, faError(e), error: true);
    }
  }

  Future<void> _toggleSuspend(License l) async {
    final suspend = l.status != LicStatus.suspended;
    final ok = await confirmDialog(
      context,
      title: suspend ? 'تعلیق لایسنس؟' : 'فعال‌سازی دوباره؟',
      body: suspend
          ? 'لایسنس «${l.businessName}» معلق می‌شود و تا فعال‌سازی دوباره قابل استفاده نیست.'
          : 'لایسنس «${l.businessName}» دوباره فعال می‌شود.',
      okLabel: suspend ? 'تعلیق کن' : 'فعال کن',
      danger: suspend,
    );
    if (!ok || !mounted) return;
    try {
      await widget.repo.updateLicense(l.id, {'status': suspend ? 'suspended' : 'active'});
      if (mounted) snack(context, suspend ? 'لایسنس معلق شد.' : 'لایسنس فعال شد.');
      _load();
    } catch (e) {
      if (mounted) snack(context, faError(e), error: true);
    }
  }

  Future<void> _delete(License l) async {
    final ok = await confirmDialog(
      context,
      title: 'حذف لایسنس؟',
      body: 'لایسنس «${l.businessName}» (${l.key}) برای همیشه حذف می‌شود. این کار برگشت‌پذیر نیست.',
      okLabel: 'حذف کن',
      danger: true,
    );
    if (!ok || !mounted) return;
    try {
      await widget.repo.deleteLicense(l.id);
      if (mounted) snack(context, 'لایسنس حذف شد.');
      _load();
    } catch (e) {
      if (mounted) snack(context, faError(e), error: true);
    }
  }

  Future<void> _exportCsv() async {
    final rows = _filtered;
    if (rows.isEmpty) {
      snack(context, 'برای خروجی گرفتن، لایسنسی در فهرست فعلی نیست.', error: true);
      return;
    }
    String esc(Object? v) => '"${'$v'.replaceAll('"', '""')}"';
    final buf = StringBuffer('\uFEFF');
    buf.writeln(['کلید', 'کسب‌وکار', 'ایمیل', 'پلن', 'وضعیت', 'شروع', 'انقضا', 'حداکثر دستگاه', 'حداکثر کاربر', 'قیمت'].map(esc).join(','));
    for (final l in rows) {
      buf.writeln([
        l.key, l.businessName, l.contactEmail, l.plan, l.status.label,
        faDate(l.startsAt), faDate(l.expiresAt), l.maxDevices, l.maxUsers, l.price,
      ].map(esc).join(','));
    }
    try {
      await Share.shareXFiles(
        [XFile.fromData(Uint8List.fromList(utf8.encode(buf.toString())), name: 'licenses.csv', mimeType: 'text/csv')],
        subject: 'خروجی لایسنس‌ها',
        text: 'فهرست لایسنس‌ها (${faNum(rows.length)} مورد)',
      );
    } catch (e) {
      if (mounted) snack(context, 'خروجی CSV انجام نشد: ${faError(e)}', error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final list = _filtered;
    return PageScaffold(
      onRefresh: _load,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        PageHeader(
          title: 'لایسنس‌ها',
          subtitle: _loading ? 'در حال بارگذاری…' : '${faNum(_all.length)} لایسنس ثبت شده',
          actions: [
            IconBtn(icon: HugeIcons.strokeRoundedDownload01, tooltip: 'خروجی CSV', onTap: _exportCsv),
            IconBtn(icon: HugeIcons.strokeRoundedRefresh, tooltip: 'تازه‌سازی', onTap: _load),
            LimeButton(label: 'لایسنس تازه', icon: HugeIcons.strokeRoundedAdd01, onPressed: () => _createOrEdit()),
          ],
        ),
        const SizedBox(height: 16),
        SearchField(hint: 'جستجو با کلید، نام کسب‌وکار یا ایمیل…', onChanged: (v) => setState(() => _query = v)),
        const SizedBox(height: 12),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(children: [
            FilterChipFa(label: 'همه وضعیت‌ها', selected: _statusFilter == null, onTap: () => setState(() => _statusFilter = null)),
            const SizedBox(width: 8),
            for (final s in LicStatus.values) ...[
              FilterChipFa(label: s.label, selected: _statusFilter == s, onTap: () => setState(() => _statusFilter = s)),
              const SizedBox(width: 8),
            ],
            Container(width: 1, height: 22, color: C.border),
            const SizedBox(width: 8),
            FilterChipFa(label: 'همه پلن‌ها', selected: _planFilter == null, onTap: () => setState(() => _planFilter = null)),
            const SizedBox(width: 8),
            for (final p in planNames) ...[
              FilterChipFa(label: p, selected: _planFilter == p, onTap: () => setState(() => _planFilter = p)),
              const SizedBox(width: 8),
            ],
          ]),
        ),
        const SizedBox(height: 16),
        if (_loading)
          const SkeletonList(count: 5, height: 118)
        else if (_error != null)
          SizedBox(height: 420, child: ErrorState(message: _error!, onRetry: _load))
        else if (_all.isEmpty)
          SizedBox(
            height: 460,
            child: EmptyState(
              icon3d: 'license',
              title: 'هنوز لایسنسی ساخته نشده',
              subtitle: 'اولین لایسنس را برای یک کسب‌وکار بسازید؛ کلید DD-XXXX-XXXX-XXXX خودکار تولید می‌شود.',
              actionLabel: 'ساخت اولین لایسنس',
              onAction: () => _createOrEdit(),
            ),
          )
        else if (list.isEmpty)
          SizedBox(
            height: 420,
            child: EmptyState(
              icon3d: 'reports',
              title: 'چیزی پیدا نشد',
              subtitle: 'با این جستجو و فیلترها لایسنسی نیست؛ فیلترها را بردارید یا عبارت دیگری بنویسید.',
              actionLabel: 'پاک کردن فیلترها',
              onAction: () => setState(() {
                _query = '';
                _statusFilter = null;
                _planFilter = null;
              }),
            ),
          )
        else
          LayoutBuilder(builder: (context, cons) {
            final cols = cons.maxWidth >= 980 ? 2 : 1;
            if (cols == 1) {
              return Column(children: [
                for (var i = 0; i < list.length; i++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: FadeSlideIn(index: i, child: _LicenseCard(
                      license: list[i],
                      onEdit: () => _createOrEdit(list[i]),
                      onExtend: () => _extend(list[i]),
                      onToggleSuspend: () => _toggleSuspend(list[i]),
                      onDelete: () => _delete(list[i]),
                    )),
                  ),
              ]);
            }
            return GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2, mainAxisSpacing: 12, crossAxisSpacing: 12, mainAxisExtent: 196),
              itemCount: list.length,
              itemBuilder: (_, i) => FadeSlideIn(index: i, child: _LicenseCard(
                license: list[i],
                onEdit: () => _createOrEdit(list[i]),
                onExtend: () => _extend(list[i]),
                onToggleSuspend: () => _toggleSuspend(list[i]),
                onDelete: () => _delete(list[i]),
              )),
            );
          }),
      ]),
    );
  }
}

class _ExtendForm extends StatelessWidget {
  const _ExtendForm({required this.controller, required this.license});
  final TextEditingController controller;
  final License license;
  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text('انقضای فعلی «${license.businessName}»: ${faDate(license.expiresAt)}',
          style: const TextStyle(color: C.muted, fontSize: 12.5)),
      const SizedBox(height: 14),
      Wrap(spacing: 8, children: [
        for (final d in [30, 90, 180, 365])
          FilterChipFa(label: '${faNum(d)} روز', selected: false, onTap: () => controller.text = faNum(d)),
      ]),
      const SizedBox(height: 14),
      TextField(
        controller: controller,
        keyboardType: TextInputType.number,
        style: const TextStyle(color: C.text, fontSize: 14),
        decoration: const InputDecoration(
          labelText: 'چند روز اضافه شود؟',
          prefixIcon: Padding(
              padding: EdgeInsets.all(13),
              child: HugeIcon(icon: HugeIcons.strokeRoundedCalendarAdd01, size: 18, color: C.muted)),
        ),
      ),
      const SizedBox(height: 18),
      Row(children: [
        Expanded(child: GhostButton(label: 'انصراف', onPressed: () => Navigator.pop(context, false))),
        const SizedBox(width: 10),
        Expanded(child: LimeButton(label: 'تمدید کن', expand: true, onPressed: () => Navigator.pop(context, true))),
      ]),
    ]);
  }
}

class _LicenseCard extends StatelessWidget {
  const _LicenseCard({required this.license, required this.onEdit, required this.onExtend, required this.onToggleSuspend, required this.onDelete});
  final License license;
  final VoidCallback onEdit;
  final VoidCallback onExtend;
  final VoidCallback onToggleSuspend;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final l = license;
    final days = l.daysLeft;
    return GlassCard(
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          Image.asset('assets/icons3d/license.png', width: 44, height: 44),
          const SizedBox(width: 11),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(l.businessName,
                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
                  maxLines: 1, overflow: TextOverflow.ellipsis),
              const SizedBox(height: 2),
              Text(l.contactEmail.isEmpty ? 'بدون ایمیل تماس' : l.contactEmail,
                  style: const TextStyle(color: C.muted, fontSize: 11.5),
                  textDirection: l.contactEmail.isEmpty ? TextDirection.rtl : TextDirection.ltr,
                  textAlign: TextAlign.right,
                  maxLines: 1, overflow: TextOverflow.ellipsis),
            ]),
          ),
          StatusPill(status: l.status),
          const SizedBox(width: 6),
          PopupMenuButton<String>(
            color: C.surfaceHigh,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            icon: const HugeIcon(icon: HugeIcons.strokeRoundedMoreVertical, size: 20, color: C.text2),
            onSelected: (v) {
              switch (v) {
                case 'edit':
                  onEdit();
                case 'extend':
                  onExtend();
                case 'suspend':
                  onToggleSuspend();
                case 'delete':
                  onDelete();
                case 'copy':
                  Clipboard.setData(ClipboardData(text: l.key));
                  snack(context, 'کلید لایسنس کپی شد.');
              }
            },
            itemBuilder: (_) => [
              _menuItem('edit', HugeIcons.strokeRoundedEdit02, 'ویرایش'),
              _menuItem('extend', HugeIcons.strokeRoundedCalendarAdd01, 'تمدید'),
              _menuItem('copy', HugeIcons.strokeRoundedCopy01, 'کپی کلید'),
              _menuItem('suspend',
                  l.status == LicStatus.suspended ? HugeIcons.strokeRoundedPlayCircle : HugeIcons.strokeRoundedPauseCircle,
                  l.status == LicStatus.suspended ? 'فعال‌سازی' : 'تعلیق'),
              _menuItem('delete', HugeIcons.strokeRoundedDelete02, 'حذف', danger: true),
            ],
          ),
        ]),
        const SizedBox(height: 12),
        Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () {
              Clipboard.setData(ClipboardData(text: l.key));
              snack(context, 'کلید لایسنس کپی شد.');
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
              decoration: BoxDecoration(
                color: C.bgAlt.withValues(alpha: 0.65),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: C.lime.withValues(alpha: 0.3)),
              ),
              child: Row(children: [
                const HugeIcon(icon: HugeIcons.strokeRoundedKey01, size: 17, color: C.lime),
                const SizedBox(width: 9),
                Expanded(
                  child: Text(l.key,
                      style: const TextStyle(
                          color: C.lime, fontWeight: FontWeight.w700, fontSize: 14, letterSpacing: 1.2),
                      textDirection: TextDirection.ltr,
                      textAlign: TextAlign.right),
                ),
                const HugeIcon(icon: HugeIcons.strokeRoundedCopy01, size: 16, color: C.muted),
              ]),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Wrap(spacing: 16, runSpacing: 7, children: [
          _meta(HugeIcons.strokeRoundedTag01, 'پلن ${l.plan}'),
          _meta(HugeIcons.strokeRoundedCalendar03, 'انقضا ${faDate(l.expiresAt)}'),
          _meta(HugeIcons.strokeRoundedClock01,
              days == null ? 'بدون تاریخ انقضا' : days < 0 ? '${faNum(-days)} روز از انقضا گذشته' : '${faNum(days)} روز مانده'),
          _meta(HugeIcons.strokeRoundedSmartPhone01, '${faNum(l.maxDevices)} دستگاه'),
          _meta(HugeIcons.strokeRoundedUserGroup, '${faNum(l.maxUsers)} کاربر'),
          _meta(HugeIcons.strokeRoundedMoney01, '${faMoney(l.price)} تومان'),
        ]),
      ]),
    );
  }

  Widget _meta(List<List<dynamic>> icon, String text) => Row(mainAxisSize: MainAxisSize.min, children: [
        HugeIcon(icon: icon, size: 15, color: C.muted),
        const SizedBox(width: 5),
        Text(text, style: const TextStyle(color: C.text2, fontSize: 11.5)),
      ]);
}

PopupMenuItem<String> _menuItem(String value, List<List<dynamic>> icon, String label, {bool danger = false}) {
  return PopupMenuItem(
    value: value,
    child: Row(children: [
      HugeIcon(icon: icon, size: 18, color: danger ? C.danger : C.text2),
      const SizedBox(width: 10),
      Text(label,
          style: TextStyle(color: danger ? C.danger : C.text, fontFamily: 'Vazirmatn', fontSize: 13.5)),
    ]),
  );
}

class LicenseForm extends StatefulWidget {
  const LicenseForm({super.key, required this.repo, required this.plans, this.existing});
  final AdminRepo repo;
  final List<PlanDef> plans;
  final License? existing;
  @override
  State<LicenseForm> createState() => _LicenseFormState();
}

class _LicenseFormState extends State<LicenseForm> {
  final _form = GlobalKey<FormState>();
  late final _business = TextEditingController(text: widget.existing?.businessName ?? '');
  late final _email = TextEditingController(text: widget.existing?.contactEmail ?? '');
  late final _key = TextEditingController(text: widget.existing?.key ?? generateLicenseKey());
  late String _plan = widget.existing?.plan ?? 'حرفه‌ای';
  late final _days = TextEditingController(text: faNum(_initialDays()));
  late final _devices = TextEditingController(text: faNum(widget.existing?.maxDevices ?? 3));
  late final _users = TextEditingController(text: faNum(widget.existing?.maxUsers ?? 10));
  late final _price = TextEditingController(text: faNum(widget.existing?.price.round() ?? 0));
  bool _saving = false;
  String? _error;

  int _initialDays() {
    final e = widget.existing;
    if (e?.expiresAt != null && e?.startsAt != null) {
      return max(1, e!.expiresAt!.difference(e.startsAt!).inDays);
    }
    return 90;
  }

  @override
  void initState() {
    super.initState();
    if (widget.existing == null) _applyPlan(_plan, updatePlan: false);
  }

  @override
  void dispose() {
    for (final c in [_business, _email, _key, _days, _devices, _users, _price]) {
      c.dispose();
    }
    super.dispose();
  }

  void _applyPlan(String name, {bool updatePlan = true}) {
    final p = widget.plans.where((e) => e.name == name).firstOrNull;
    if (updatePlan) setState(() => _plan = name);
    if (p == null) return;
    _days.text = faNum(p.durationDays);
    _devices.text = faNum(p.maxDevices);
    _users.text = faNum(p.maxUsers);
    _price.text = faNum(p.price.round());
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final now = DateTime.now();
      final days = parseFaInt(_days.text);
      final row = <String, dynamic>{
        'key': _key.text.trim().toUpperCase(),
        'plan': _plan,
        'business_name': _business.text.trim(),
        'contact_email': _email.text.trim(),
        'max_devices': parseFaInt(_devices.text),
        'max_users': parseFaInt(_users.text),
        'price': parseFaInt(_price.text),
      };
      if (widget.existing == null) {
        row['status'] = 'active';
        row['starts_at'] = now.toUtc().toIso8601String();
        row['expires_at'] = now.add(Duration(days: days)).toUtc().toIso8601String();
        await widget.repo.insertLicense(row);
      } else {
        // در ویرایش، تاریخ شروع ثابت می‌ماند و انقضا از شروع + مدت حساب می‌شود.
        final start = widget.existing!.startsAt ?? now;
        row['expires_at'] = start.add(Duration(days: days)).toUtc().toIso8601String();
        await widget.repo.updateLicense(widget.existing!.id, row);
      }
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) setState(() => _error = faError(e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.existing != null;
    return FormSheet(
      title: isEdit ? 'ویرایش لایسنس' : 'لایسنس تازه',
      icon3d: 'license',
      child: Form(
        key: _form,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (_error != null) ...[_Notice(text: _error!, color: C.danger), const SizedBox(height: 14)],
          formField(
            controller: _business,
            label: 'نام کسب‌وکار',
            hint: 'مثلاً آرایشگاه نمونه',
            icon: HugeIcons.strokeRoundedStore01,
            validator: (v) => vRequired(v, 'نام کسب‌وکار'),
          ),
          formField(
            controller: _email,
            label: 'ایمیل تماس',
            hint: 'name@example.com',
            icon: HugeIcons.strokeRoundedMail01,
            keyboard: TextInputType.emailAddress,
            ltr: true,
            validator: vEmail,
          ),
          planDropdown(
            value: _plan,
            options: {...planNames, ...widget.plans.map((p) => p.name)}.toList(),
            onChanged: _applyPlan,
          ),
          Row(children: [
            Expanded(
              child: formField(
                controller: _days,
                label: 'مدت (روز)',
                icon: HugeIcons.strokeRoundedCalendar03,
                keyboard: TextInputType.number,
                validator: (v) => vPositiveInt(v, 'مدت لایسنس', max: 3650),
              ),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: formField(
                controller: _price,
                label: 'قیمت (تومان)',
                icon: HugeIcons.strokeRoundedMoney01,
                keyboard: TextInputType.number,
                validator: (v) => vMoney(v, 'قیمت'),
              ),
            ),
          ]),
          Row(children: [
            Expanded(
              child: formField(
                controller: _devices,
                label: 'حداکثر دستگاه',
                icon: HugeIcons.strokeRoundedSmartPhone01,
                keyboard: TextInputType.number,
                validator: (v) => vPositiveInt(v, 'حداکثر دستگاه', max: 1000),
              ),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: formField(
                controller: _users,
                label: 'حداکثر کاربر',
                icon: HugeIcons.strokeRoundedUserGroup,
                keyboard: TextInputType.number,
                validator: (v) => vPositiveInt(v, 'حداکثر کاربر', max: 10000),
              ),
            ),
          ]),
          formField(
            controller: _key,
            label: 'کلید لایسنس',
            icon: HugeIcons.strokeRoundedKey01,
            ltr: true,
            readOnly: isEdit,
            suffix: isEdit
                ? null
                : IconButton(
                    tooltip: 'تولید کلید تازه',
                    onPressed: () => setState(() => _key.text = generateLicenseKey()),
                    icon: const HugeIcon(icon: HugeIcons.strokeRoundedRefresh, size: 18, color: C.lime),
                  ),
            validator: (v) {
              if (v == null || v.trim().isEmpty) return 'کلید لایسنس را وارد کنید.';
              if (!RegExp(r'^DD-[A-Z0-9]{4}-[A-Z0-9]{4}-[A-Z0-9]{4}$').hasMatch(v.trim().toUpperCase())) {
                return 'قالب کلید باید DD-XXXX-XXXX-XXXX باشد.';
              }
              return null;
            },
          ),
          const SizedBox(height: 6),
          Row(children: [
            Expanded(child: GhostButton(label: 'انصراف', onPressed: () => Navigator.pop(context, false))),
            const SizedBox(width: 10),
            Expanded(
              child: LimeButton(
                label: isEdit ? 'ذخیره تغییرات' : 'ساخت لایسنس',
                icon: HugeIcons.strokeRoundedTick02,
                loading: _saving,
                expand: true,
                onPressed: _save,
              ),
            ),
          ]),
        ]),
      ),
    );
  }
}

// ───────────────────────── کسب‌وکارها ─────────────────────────
class BusinessesPage extends StatefulWidget {
  const BusinessesPage({super.key, required this.repo});
  final AdminRepo repo;
  @override
  State<BusinessesPage> createState() => _BusinessesPageState();
}

class _BusinessesPageState extends State<BusinessesPage> {
  bool _loading = true;
  String? _error;
  List<Business> _all = [];
  List<License> _licenses = [];
  String _query = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final biz = await widget.repo.businesses();
      var lic = <License>[];
      try {
        lic = await widget.repo.licenses();
      } catch (_) {}
      if (mounted) {
        setState(() {
          _all = biz;
          _licenses = lic;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = faError(e);
          _loading = false;
        });
      }
    }
  }

  List<License> _licensesOf(Business b) => _licenses
      .where((l) => (l.businessId != null && l.businessId == b.id) || l.businessName == b.name)
      .toList();

  @override
  Widget build(BuildContext context) {
    final q = _query.trim().toLowerCase();
    final list = _all
        .where((b) => q.isEmpty || b.name.toLowerCase().contains(q) || b.email.toLowerCase().contains(q))
        .toList();
    return PageScaffold(
      onRefresh: _load,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        PageHeader(
          title: 'کسب‌وکارها',
          subtitle: _loading ? 'در حال بارگذاری…' : '${faNum(_all.length)} کسب‌وکار در سامانه',
          actions: [IconBtn(icon: HugeIcons.strokeRoundedRefresh, tooltip: 'تازه‌سازی', onTap: _load)],
        ),
        const SizedBox(height: 16),
        SearchField(hint: 'جستجوی کسب‌وکار با نام یا ایمیل…', onChanged: (v) => setState(() => _query = v)),
        const SizedBox(height: 16),
        if (_loading)
          const SkeletonList(count: 5, height: 104)
        else if (_error != null)
          SizedBox(height: 420, child: ErrorState(message: _error!, onRetry: _load))
        else if (_all.isEmpty)
          SizedBox(
            height: 460,
            child: EmptyState(
              icon3d: 'personnel',
              title: 'کسب‌وکاری ثبت نشده',
              subtitle: 'وقتی اولین کسب‌وکار در اپ پرسنلی ساخته شود، اینجا با لایسنس‌هایش دیده می‌شود.',
              actionLabel: 'تازه‌سازی',
              onAction: _load,
            ),
          )
        else if (list.isEmpty)
          SizedBox(
            height: 400,
            child: EmptyState(
              icon3d: 'reports',
              title: 'کسب‌وکاری پیدا نشد',
              subtitle: 'عبارت جستجو را تغییر دهید یا آن را پاک کنید.',
              actionLabel: 'پاک کردن جستجو',
              onAction: () => setState(() => _query = ''),
            ),
          )
        else
          LayoutBuilder(builder: (context, cons) {
            final cols = cons.maxWidth >= 980 ? 2 : 1;
            Widget card(int i) {
              final b = list[i];
              final lics = _licensesOf(b);
              final activeLic = lics.where((l) => l.status == LicStatus.active).length;
              return FadeSlideIn(
                index: i,
                child: GlassCard(
                  padding: const EdgeInsets.all(16),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
                    Row(children: [
                      Image.asset('assets/icons3d/personnel.png', width: 46, height: 46),
                      const SizedBox(width: 11),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(b.name,
                              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
                              maxLines: 1, overflow: TextOverflow.ellipsis),
                          const SizedBox(height: 2),
                          Text(
                            [if (b.email.isNotEmpty) b.email, if (b.phone.isNotEmpty) b.phone, 'عضویت ${faDate(b.createdAt)}']
                                .join(' • '),
                            style: const TextStyle(color: C.muted, fontSize: 11.5),
                            maxLines: 1, overflow: TextOverflow.ellipsis,
                          ),
                        ]),
                      ),
                    ]),
                    const SizedBox(height: 13),
                    if (lics.isEmpty)
                      const Row(children: [
                        HugeIcon(icon: HugeIcons.strokeRoundedAlertCircle, size: 16, color: C.warning),
                        SizedBox(width: 7),
                        Text('لایسنسی برای این کسب‌وکار ثبت نشده است.',
                            style: TextStyle(color: C.warning, fontSize: 12)),
                      ])
                    else
                      Wrap(spacing: 8, runSpacing: 8, children: [
                        for (final l in lics.take(4))
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                            decoration: BoxDecoration(
                              color: l.status.color.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(color: l.status.color.withValues(alpha: 0.4)),
                            ),
                            child: Text('${l.plan} • ${l.status.label} • تا ${faDate(l.expiresAt)}',
                                style: TextStyle(color: l.status.color, fontSize: 11, fontWeight: FontWeight.w700)),
                          ),
                        if (activeLic > 0)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                            decoration: BoxDecoration(
                                color: C.surfaceAlt, borderRadius: BorderRadius.circular(999)),
                            child: Text('${faNum(activeLic)} لایسنس فعال',
                                style: const TextStyle(color: C.text2, fontSize: 11, fontWeight: FontWeight.w700)),
                          ),
                      ]),
                  ]),
                ),
              );
            }

            if (cols == 1) {
              return Column(children: [
                for (var i = 0; i < list.length; i++)
                  Padding(padding: const EdgeInsets.only(bottom: 12), child: card(i)),
              ]);
            }
            return GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2, mainAxisSpacing: 12, crossAxisSpacing: 12, mainAxisExtent: 150),
              itemCount: list.length,
              itemBuilder: (_, i) => card(i),
            );
          }),
      ]),
    );
  }
}

// ───────────────────────── پلن‌ها ─────────────────────────
class PlansPage extends StatefulWidget {
  const PlansPage({super.key, required this.repo});
  final AdminRepo repo;
  @override
  State<PlansPage> createState() => _PlansPageState();
}

class _PlansPageState extends State<PlansPage> {
  bool _loading = true;
  bool _saving = false;
  String? _error;
  List<PlanDef> _plans = [];
  PlanSource _source = PlanSource.localOnly;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final r = await widget.repo.loadPlans();
      if (mounted) {
        setState(() {
          _plans = r.plans;
          _source = r.source;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = faError(e);
          _loading = false;
        });
      }
    }
  }

  Future<void> _edit([PlanDef? existing]) async {
    final result = await showAppSheet<PlanDef>(
      context,
      PlanForm(existing: existing?.copy()),
    );
    if (result == null || !mounted) return;
    setState(() {
      if (existing == null) {
        _plans = [..._plans, result];
      } else {
        _plans = [for (final p in _plans) if (identical(p, existing)) result else p];
      }
    });
    await _saveAll();
  }

  Future<void> _delete(PlanDef p) async {
    final ok = await confirmDialog(
      context,
      title: 'حذف پلن «${p.name}»؟',
      body: 'تعریف این پلن حذف می‌شود؛ لایسنس‌های ساخته‌شده با این پلن دست‌نخورده می‌مانند.',
      okLabel: 'حذف کن',
      danger: true,
    );
    if (!ok || !mounted) return;
    try {
      await widget.repo.deletePlan(p, _source);
      setState(() => _plans = _plans.where((e) => !identical(e, p)).toList());
      if (_source != PlanSource.plansTable) await _saveAll(silent: true);
      if (mounted) snack(context, 'پلن حذف شد.');
    } catch (e) {
      if (mounted) snack(context, faError(e), error: true);
    }
  }

  Future<void> _saveAll({bool silent = false}) async {
    setState(() => _saving = true);
    try {
      final src = await widget.repo.savePlans(_plans, _source);
      if (!mounted) return;
      setState(() => _source = src);
      if (!silent) {
        snack(context, src == PlanSource.localOnly
            ? 'پلن‌ها فقط روی همین دستگاه ذخیره شدند؛ جدول plans/settings پیدا نشد.'
            : 'پلن‌ها در ${src.label} ذخیره شدند.');
      }
      _load();
    } catch (e) {
      if (mounted) snack(context, faError(e), error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return PageScaffold(
      onRefresh: _load,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        PageHeader(
          title: 'پلن‌ها',
          subtitle: 'تعریف پلن‌های پایه، حرفه‌ای و سازمانی • منبع ذخیره: ${_source.label}',
          actions: [
            IconBtn(icon: HugeIcons.strokeRoundedRefresh, tooltip: 'تازه‌سازی', onTap: _load),
            LimeButton(label: 'پلن تازه', icon: HugeIcons.strokeRoundedAdd01, onPressed: () => _edit()),
          ],
        ),
        const SizedBox(height: 16),
        if (_source == PlanSource.localOnly && !_loading) ...[
          const _Notice(
            text: 'جدول plans و settings در پایگاه داده پیدا نشد؛ تغییرات پلن فعلاً فقط روی همین دستگاه می‌ماند. '
                'برای ذخیره سراسری، supabase/license_schema.sql را اجرا کنید.',
            color: C.warning,
          ),
          const SizedBox(height: 14),
        ],
        if (_loading)
          const SkeletonList(count: 3, height: 170)
        else if (_error != null)
          SizedBox(height: 420, child: ErrorState(message: _error!, onRetry: _load))
        else if (_plans.isEmpty)
          SizedBox(
            height: 460,
            child: EmptyState(
              icon3d: 'subscription',
              title: 'پلنی تعریف نشده',
              subtitle: 'اولین پلن را با قیمت، مدت و سقف دستگاه/کاربر تعریف کنید.',
              actionLabel: 'تعریف پلن',
              onAction: () => _edit(),
            ),
          )
        else
          LayoutBuilder(builder: (context, cons) {
            final cols = cons.maxWidth >= 980 ? 3 : cons.maxWidth >= 640 ? 2 : 1;
            return GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: cols, mainAxisSpacing: 12, crossAxisSpacing: 12, mainAxisExtent: 286),
              itemCount: _plans.length,
              itemBuilder: (_, i) {
                final p = _plans[i];
                final featured = p.name == 'حرفه‌ای';
                return FadeSlideIn(
                  index: i,
                  child: Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      gradient: featured
                          ? const LinearGradient(colors: C.hero, begin: Alignment.topRight, end: Alignment.bottomLeft)
                          : null,
                      color: featured ? null : C.surface.withValues(alpha: 0.85),
                      borderRadius: BorderRadius.circular(26),
                      border: Border.all(color: featured ? C.lime.withValues(alpha: 0.55) : C.border),
                    ),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      Row(children: [
                        Image.asset('assets/icons3d/subscription.png', width: 46, height: 46),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(p.name, style: display(23)),
                            Text(p.isActive ? 'فعال' : 'غیرفعال',
                                style: TextStyle(color: p.isActive ? C.lime : C.muted, fontSize: 11, fontWeight: FontWeight.w700)),
                          ]),
                        ),
                        IconBtn(icon: HugeIcons.strokeRoundedEdit02, tooltip: 'ویرایش', onTap: () => _edit(p)),
                        const SizedBox(width: 7),
                        IconBtn(icon: HugeIcons.strokeRoundedDelete02, tooltip: 'حذف', color: C.danger, onTap: () => _delete(p)),
                      ]),
                      const SizedBox(height: 12),
                      Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                        CounterUp(value: p.price, money: true, style: display(30, color: C.lime)),
                        const SizedBox(width: 6),
                        const Padding(
                          padding: EdgeInsets.only(bottom: 5),
                          child: Text('تومان', style: TextStyle(color: C.muted, fontSize: 12)),
                        ),
                      ]),
                      const SizedBox(height: 10),
                      _planRow(HugeIcons.strokeRoundedCalendar03, 'مدت ${faNum(p.durationDays)} روز'),
                      _planRow(HugeIcons.strokeRoundedSmartPhone01, 'تا ${faNum(p.maxDevices)} دستگاه'),
                      _planRow(HugeIcons.strokeRoundedUserGroup, 'تا ${faNum(p.maxUsers)} کاربر'),
                      if (p.description.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text(p.description,
                            style: const TextStyle(color: C.muted, fontSize: 11.5, height: 1.7),
                            maxLines: 2, overflow: TextOverflow.ellipsis),
                      ],
                    ]),
                  ),
                );
              },
            );
          }),
        if (_saving) ...[
          const SizedBox(height: 16),
          const Center(
              child: SizedBox(width: 26, height: 26, child: CircularProgressIndicator(strokeWidth: 2.4, color: C.lime))),
        ],
      ]),
    );
  }

  Widget _planRow(List<List<dynamic>> icon, String text) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(children: [
          HugeIcon(icon: icon, size: 16, color: C.lime),
          const SizedBox(width: 8),
          Text(text, style: const TextStyle(color: C.text2, fontSize: 12.5)),
        ]),
      );
}

class PlanForm extends StatefulWidget {
  const PlanForm({super.key, this.existing});
  final PlanDef? existing;
  @override
  State<PlanForm> createState() => _PlanFormState();
}

class _PlanFormState extends State<PlanForm> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.existing?.name ?? '');
  late final _price = TextEditingController(text: faNum(widget.existing?.price.round() ?? 0));
  late final _days = TextEditingController(text: faNum(widget.existing?.durationDays ?? 30));
  late final _devices = TextEditingController(text: faNum(widget.existing?.maxDevices ?? 1));
  late final _users = TextEditingController(text: faNum(widget.existing?.maxUsers ?? 3));
  late final _desc = TextEditingController(text: widget.existing?.description ?? '');
  late bool _active = widget.existing?.isActive ?? true;

  @override
  void dispose() {
    for (final c in [_name, _price, _days, _devices, _users, _desc]) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FormSheet(
      title: widget.existing == null ? 'پلن تازه' : 'ویرایش پلن',
      icon3d: 'subscription',
      child: Form(
        key: _form,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          formField(
            controller: _name,
            label: 'نام پلن',
            hint: 'پایه / حرفه‌ای / سازمانی',
            icon: HugeIcons.strokeRoundedTag01,
            validator: (v) => vRequired(v, 'نام پلن'),
          ),
          Row(children: [
            Expanded(
              child: formField(
                controller: _price,
                label: 'قیمت (تومان)',
                icon: HugeIcons.strokeRoundedMoney01,
                keyboard: TextInputType.number,
                validator: (v) => vMoney(v, 'قیمت پلن'),
              ),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: formField(
                controller: _days,
                label: 'مدت (روز)',
                icon: HugeIcons.strokeRoundedCalendar03,
                keyboard: TextInputType.number,
                validator: (v) => vPositiveInt(v, 'مدت پلن', max: 3650),
              ),
            ),
          ]),
          Row(children: [
            Expanded(
              child: formField(
                controller: _devices,
                label: 'حداکثر دستگاه',
                icon: HugeIcons.strokeRoundedSmartPhone01,
                keyboard: TextInputType.number,
                validator: (v) => vPositiveInt(v, 'حداکثر دستگاه', max: 1000),
              ),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: formField(
                controller: _users,
                label: 'حداکثر کاربر',
                icon: HugeIcons.strokeRoundedUserGroup,
                keyboard: TextInputType.number,
                validator: (v) => vPositiveInt(v, 'حداکثر کاربر', max: 10000),
              ),
            ),
          ]),
          formField(
            controller: _desc,
            label: 'توضیحات (اختیاری)',
            hint: 'امکانات این پلن…',
            icon: HugeIcons.strokeRoundedNote01,
            minLines: 2,
            maxLines: 3,
          ),
          Row(children: [
            const Expanded(
              child: Text('پلن فعال باشد', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600)),
            ),
            Switch(
              value: _active,
              activeThumbColor: C.bg,
              activeTrackColor: C.lime,
              onChanged: (v) => setState(() => _active = v),
            ),
          ]),
          const SizedBox(height: 14),
          Row(children: [
            Expanded(child: GhostButton(label: 'انصراف', onPressed: () => Navigator.pop(context))),
            const SizedBox(width: 10),
            Expanded(
              child: LimeButton(
                label: 'ذخیره پلن',
                icon: HugeIcons.strokeRoundedTick02,
                expand: true,
                onPressed: () {
                  if (!_form.currentState!.validate()) return;
                  Navigator.pop(
                    context,
                    PlanDef(
                      id: widget.existing?.id,
                      name: _name.text.trim(),
                      price: parseFaInt(_price.text),
                      durationDays: parseFaInt(_days.text),
                      maxDevices: parseFaInt(_devices.text),
                      maxUsers: parseFaInt(_users.text),
                      description: _desc.text.trim(),
                      isActive: _active,
                    ),
                  );
                },
              ),
            ),
          ]),
        ]),
      ),
    );
  }
}

// ───────────────────────── دستگاه‌ها / تاریخچه فعال‌سازی ─────────────────────────
class DevicesPage extends StatefulWidget {
  const DevicesPage({super.key, required this.repo});
  final AdminRepo repo;
  @override
  State<DevicesPage> createState() => _DevicesPageState();
}

class _DevicesPageState extends State<DevicesPage> {
  bool _loading = true;
  String? _error;
  List<DeviceRow> _all = [];
  Map<String, License> _licenseById = {};
  String _query = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final devices = await widget.repo.devices();
      var map = <String, License>{};
      try {
        final lics = await widget.repo.licenses();
        map = {for (final l in lics) l.id: l};
      } catch (_) {}
      if (mounted) {
        setState(() {
          _all = devices;
          _licenseById = map;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = faError(e);
          _loading = false;
        });
      }
    }
  }

  Future<void> _revoke(DeviceRow d) async {
    final lic = _licenseById[d.licenseId];
    final ok = await confirmDialog(
      context,
      title: 'لغو این دستگاه؟',
      body: 'دستگاه «${d.deviceName}»${lic == null ? '' : ' از لایسنس «${lic.businessName}»'} حذف می‌شود و برای استفاده دوباره باید فعال‌سازی شود.',
      okLabel: 'لغو کن',
      danger: true,
    );
    if (!ok || !mounted) return;
    try {
      await widget.repo.deleteDevice(d.id);
      if (mounted) snack(context, 'دستگاه لغو شد.');
      _load();
    } catch (e) {
      if (mounted) snack(context, faError(e), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final q = _query.trim().toLowerCase();
    final list = _all.where((d) {
      if (q.isEmpty) return true;
      final lic = _licenseById[d.licenseId];
      return d.deviceName.toLowerCase().contains(q) ||
          d.fingerprint.toLowerCase().contains(q) ||
          (lic?.key.toLowerCase().contains(q) ?? false) ||
          (lic?.businessName.toLowerCase().contains(q) ?? false);
    }).toList();
    return PageScaffold(
      onRefresh: _load,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        PageHeader(
          title: 'دستگاه‌های فعال',
          subtitle: _loading ? 'در حال بارگذاری…' : '${faNum(_all.length)} فعال‌سازی ثبت شده',
          actions: [IconBtn(icon: HugeIcons.strokeRoundedRefresh, tooltip: 'تازه‌سازی', onTap: _load)],
        ),
        const SizedBox(height: 16),
        SearchField(hint: 'جستجو با نام دستگاه، کسب‌وکار یا کلید لایسنس…', onChanged: (v) => setState(() => _query = v)),
        const SizedBox(height: 16),
        if (_loading)
          const SkeletonList(count: 5, height: 96)
        else if (_error != null)
          SizedBox(height: 420, child: ErrorState(message: _error!, onRetry: _load))
        else if (_all.isEmpty)
          SizedBox(
            height: 460,
            child: EmptyState(
              icon3d: 'attendance',
              title: 'دستگاهی فعال نشده',
              subtitle: 'وقتی کسب‌وکاری لایسنسش را روی دستگاهی فعال کند، تاریخچه فعال‌سازی اینجا دیده می‌شود.',
              actionLabel: 'تازه‌سازی',
              onAction: _load,
            ),
          )
        else if (list.isEmpty)
          SizedBox(
            height: 400,
            child: EmptyState(
              icon3d: 'reports',
              title: 'دستگاهی پیدا نشد',
              subtitle: 'عبارت جستجو را تغییر دهید یا آن را پاک کنید.',
              actionLabel: 'پاک کردن جستجو',
              onAction: () => setState(() => _query = ''),
            ),
          )
        else
          Column(children: [
            for (var i = 0; i < list.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: FadeSlideIn(index: i, child: _deviceCard(list[i])),
              ),
          ]),
      ]),
    );
  }

  Widget _deviceCard(DeviceRow d) {
    final lic = _licenseById[d.licenseId];
    return GlassCard(
      padding: const EdgeInsets.all(16),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Image.asset('assets/icons3d/attendance.png', width: 46, height: 46),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(
                child: Text(d.deviceName,
                    style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5),
                    maxLines: 1, overflow: TextOverflow.ellipsis),
              ),
              if (lic != null) StatusPill(status: lic.status),
            ]),
            const SizedBox(height: 5),
            Text(
              lic == null ? 'لایسنس نامشخص' : '${lic.businessName} • ${lic.plan} • ${lic.key}',
              style: const TextStyle(color: C.text2, fontSize: 12),
              maxLines: 1, overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 7),
            Wrap(spacing: 16, runSpacing: 6, children: [
              _meta(HugeIcons.strokeRoundedCalendarCheckIn01, 'فعال‌سازی ${faDateTime(d.activatedAt)}'),
              _meta(HugeIcons.strokeRoundedClock01, 'آخرین مشاهده ${faAgo(d.lastSeenAt)}'),
              if (d.fingerprint.isNotEmpty)
                _meta(HugeIcons.strokeRoundedIdentification,
                    'شناسه ${d.fingerprint.length > 14 ? '${d.fingerprint.substring(0, 14)}…' : d.fingerprint}'),
            ]),
          ]),
        ),
        const SizedBox(width: 8),
        IconBtn(
            icon: HugeIcons.strokeRoundedDelete02,
            tooltip: 'لغو دستگاه',
            color: C.danger,
            onTap: () => _revoke(d)),
      ]),
    );
  }

  Widget _meta(List<List<dynamic>> icon, String text) => Row(mainAxisSize: MainAxisSize.min, children: [
        HugeIcon(icon: icon, size: 15, color: C.muted),
        const SizedBox(width: 5),
        Text(text, style: const TextStyle(color: C.text2, fontSize: 11.5)),
      ]);
}

// ───────────────────────── نسخه‌های اپ ─────────────────────────
class VersionsPage extends StatefulWidget {
  const VersionsPage({super.key, required this.repo});
  final AdminRepo repo;
  @override
  State<VersionsPage> createState() => _VersionsPageState();
}

class _VersionsPageState extends State<VersionsPage> {
  bool _loading = true;
  String? _error;
  List<AppVersionRow> _all = [];
  String? _appFilter;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final list = await widget.repo.appVersions();
      if (mounted) {
        setState(() {
          _all = list;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = isMissingTable(e)
              ? 'جدول app_versions هنوز ساخته نشده است. اسکریپت supabase/license_schema.sql را در Supabase اجرا کنید، بعد تازه‌سازی کنید.'
              : faError(e);
          _loading = false;
        });
      }
    }
  }

  Future<void> _publish([AppVersionRow? existing]) async {
    final saved = await showAppSheet<bool>(
      context,
      VersionForm(repo: widget.repo, existing: existing),
    );
    if (saved == true) {
      if (mounted) snack(context, existing == null ? 'نسخه تازه منتشر شد.' : 'تغییرات نسخه ذخیره شد.');
      _load();
    }
  }

  Future<void> _delete(AppVersionRow v) async {
    final ok = await confirmDialog(
      context,
      title: 'حذف نسخه ${faNum(v.version)}؟',
      body: 'رکورد نسخه ${faNum(v.version)} (${faNum(v.build)}) اپ «${v.appLabel}» حذف می‌شود و دیگر به کاربران پیشنهاد نمی‌شود.',
      okLabel: 'حذف کن',
      danger: true,
    );
    if (!ok || !mounted) return;
    try {
      await widget.repo.deleteVersion(v.id);
      if (mounted) snack(context, 'نسخه حذف شد.');
      _load();
    } catch (e) {
      if (mounted) snack(context, faError(e), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final list = _all.where((v) => _appFilter == null || v.app == _appFilter).toList();
    return PageScaffold(
      onRefresh: _load,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        PageHeader(
          title: 'نسخه‌های اپ',
          subtitle: 'انتشار نسخه و به‌روزرسانی اجباری • نسخه فعلی این پنل ${faNum(appVersion)} (${faNum(appBuild)})',
          actions: [
            IconBtn(icon: HugeIcons.strokeRoundedRefresh, tooltip: 'تازه‌سازی', onTap: _load),
            LimeButton(label: 'انتشار نسخه', icon: HugeIcons.strokeRoundedUpload01, onPressed: () => _publish()),
          ],
        ),
        const SizedBox(height: 16),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(children: [
            FilterChipFa(label: 'همه اپ‌ها', selected: _appFilter == null, onTap: () => setState(() => _appFilter = null)),
            const SizedBox(width: 8),
            FilterChipFa(label: 'اپ پرسنلی', selected: _appFilter == 'personnel', onTap: () => setState(() => _appFilter = 'personnel')),
            const SizedBox(width: 8),
            FilterChipFa(label: 'پنل لایسنس', selected: _appFilter == 'license-admin', onTap: () => setState(() => _appFilter = 'license-admin')),
          ]),
        ),
        const SizedBox(height: 16),
        if (_loading)
          const SkeletonList(count: 4, height: 122)
        else if (_error != null)
          SizedBox(height: 420, child: ErrorState(message: _error!, onRetry: _load))
        else if (_all.isEmpty)
          SizedBox(
            height: 460,
            child: EmptyState(
              icon3d: 'backup',
              title: 'نسخه‌ای منتشر نشده',
              subtitle: 'اولین نسخه را منتشر کنید تا کاربران اپ پرسنلی و پنل لایسنس، پیشنهاد به‌روزرسانی بگیرند.',
              actionLabel: 'انتشار اولین نسخه',
              onAction: () => _publish(),
            ),
          )
        else if (list.isEmpty)
          SizedBox(
            height: 400,
            child: EmptyState(
              icon3d: 'reports',
              title: 'برای این اپ نسخه‌ای نیست',
              subtitle: 'فیلتر اپ را بردارید یا برای همین اپ نسخه تازه منتشر کنید.',
              actionLabel: 'انتشار نسخه',
              onAction: () => _publish(),
            ),
          )
        else
          Column(children: [
            for (var i = 0; i < list.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: FadeSlideIn(index: i, child: _versionCard(list[i])),
              ),
          ]),
      ]),
    );
  }

  Widget _versionCard(AppVersionRow v) {
    final isCurrentApp = v.app == appSlug;
    return GlassCard(
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Image.asset(
              'assets/icons3d/${v.app == 'license-admin' ? 'license' : 'personnel'}.png',
              width: 46, height: 46),
          const SizedBox(width: 11),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${v.appLabel} • نسخه ${faNum(v.version)} (${faNum(v.build)})',
                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5)),
              const SizedBox(height: 2),
              Text('انتشار ${faDateTime(v.createdAt)}',
                  style: const TextStyle(color: C.muted, fontSize: 11.5)),
            ]),
          ),
          if (v.forceUpdate)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: C.danger.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: C.danger.withValues(alpha: 0.45)),
              ),
              child: const Text('اجباری',
                  style: TextStyle(color: C.danger, fontSize: 11, fontWeight: FontWeight.w800)),
            ),
          const SizedBox(width: 6),
          PopupMenuButton<String>(
            color: C.surfaceHigh,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            icon: const HugeIcon(icon: HugeIcons.strokeRoundedMoreVertical, size: 20, color: C.text2),
            onSelected: (s) {
              if (s == 'edit') _publish(v);
              if (s == 'delete') _delete(v);
              if (s == 'copy' && v.downloadUrl.isNotEmpty) {
                Clipboard.setData(ClipboardData(text: v.downloadUrl));
                snack(context, 'لینک دانلود کپی شد.');
              }
            },
            itemBuilder: (_) => [
              _menuItem('edit', HugeIcons.strokeRoundedEdit02, 'ویرایش'),
              if (v.downloadUrl.isNotEmpty) _menuItem('copy', HugeIcons.strokeRoundedCopy01, 'کپی لینک دانلود'),
              _menuItem('delete', HugeIcons.strokeRoundedDelete02, 'حذف', danger: true),
            ],
          ),
        ]),
        const SizedBox(height: 11),
        Wrap(spacing: 16, runSpacing: 7, children: [
          _meta(HugeIcons.strokeRoundedShield01,
              v.minSupported.isEmpty ? 'حداقل نسخه: تعیین نشده' : 'حداقل نسخه پشتیبانی‌شده ${faNum(v.minSupported)}'),
          if (isCurrentApp)
            _meta(HugeIcons.strokeRoundedCheckmarkCircle01,
                v.isNewerThanCurrent ? 'از نسخه فعلی شما تازه‌تر است' : 'نسخه فعلی شما هم‌سطح یا تازه‌تر است'),
          if (v.downloadUrl.isNotEmpty)
            _meta(HugeIcons.strokeRoundedLink01, 'لینک دانلود ثبت شده'),
        ]),
        if (v.changelog.isNotEmpty) ...[
          const SizedBox(height: 11),
          Container(
            padding: const EdgeInsets.all(13),
            decoration: BoxDecoration(
              color: C.surfaceAlt.withValues(alpha: 0.6),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: C.border),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('تغییرات', style: TextStyle(color: C.lime, fontWeight: FontWeight.w700, fontSize: 12)),
              const SizedBox(height: 5),
              Text(v.changelog, style: const TextStyle(color: C.text2, fontSize: 12.5, height: 1.9)),
            ]),
          ),
        ],
      ]),
    );
  }

  Widget _meta(List<List<dynamic>> icon, String text) => Row(mainAxisSize: MainAxisSize.min, children: [
        HugeIcon(icon: icon, size: 15, color: C.muted),
        const SizedBox(width: 5),
        Text(text, style: const TextStyle(color: C.text2, fontSize: 11.5)),
      ]);
}

class VersionForm extends StatefulWidget {
  const VersionForm({super.key, required this.repo, this.existing});
  final AdminRepo repo;
  final AppVersionRow? existing;
  @override
  State<VersionForm> createState() => _VersionFormState();
}

class _VersionFormState extends State<VersionForm> {
  final _form = GlobalKey<FormState>();
  late String _app = widget.existing?.app ?? 'personnel';
  late final _version = TextEditingController(text: widget.existing?.version ?? '');
  late final _build = TextEditingController(text: faNum(widget.existing?.build ?? 1));
  late final _min = TextEditingController(text: widget.existing?.minSupported ?? '');
  late final _changelog = TextEditingController(text: widget.existing?.changelog ?? '');
  late final _url = TextEditingController(text: widget.existing?.downloadUrl ?? '');
  late bool _force = widget.existing?.forceUpdate ?? false;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    for (final c in [_version, _build, _min, _changelog, _url]) {
      c.dispose();
    }
    super.dispose();
  }

  String? _vVersion(String? v, {bool optional = false}) {
    if (v == null || v.trim().isEmpty) {
      return optional ? null : 'شماره نسخه را وارد کنید؛ مثل 1.2.0';
    }
    if (!RegExp(r'^\d+\.\d+\.\d+$').hasMatch(v.trim())) {
      return 'قالب نسخه باید سه‌بخشی باشد؛ مثل 1.2.0';
    }
    return null;
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final row = <String, dynamic>{
        'app': _app,
        'version': _version.text.trim(),
        'build': parseFaInt(_build.text),
        'min_supported': _min.text.trim().isEmpty ? null : _min.text.trim(),
        'changelog_fa': _changelog.text.trim(),
        'download_url': _url.text.trim().isEmpty ? null : _url.text.trim(),
        'force_update': _force,
      };
      if (widget.existing == null) {
        await widget.repo.insertVersion(row);
      } else {
        await widget.repo.updateVersion(widget.existing!.id, row);
      }
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() => _error = isMissingTable(e)
            ? 'جدول app_versions وجود ندارد؛ اول supabase/license_schema.sql را اجرا کنید.'
            : faError(e));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return FormSheet(
      title: widget.existing == null ? 'انتشار نسخه تازه' : 'ویرایش نسخه',
      icon3d: 'backup',
      child: Form(
        key: _form,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (_error != null) ...[_Notice(text: _error!, color: C.danger), const SizedBox(height: 14)],
          Padding(
            padding: const EdgeInsets.only(bottom: 13),
            child: DropdownButtonFormField<String>(
              initialValue: _app,
              dropdownColor: C.surfaceHigh,
              style: const TextStyle(color: C.text, fontFamily: 'Vazirmatn', fontSize: 13.5),
              decoration: const InputDecoration(
                labelText: 'اپ',
                prefixIcon: Padding(
                    padding: EdgeInsets.all(13),
                    child: HugeIcon(icon: HugeIcons.strokeRoundedSmartPhone01, size: 18, color: C.muted)),
              ),
              icon: const HugeIcon(icon: HugeIcons.strokeRoundedArrowDown01, size: 18, color: C.muted),
              items: const [
                DropdownMenuItem(value: 'personnel', child: Text('اپ پرسنلی (personnel)')),
                DropdownMenuItem(value: 'license-admin', child: Text('پنل لایسنس (license-admin)')),
              ],
              onChanged: (v) => setState(() => _app = v ?? 'personnel'),
            ),
          ),
          Row(children: [
            Expanded(
              child: formField(
                controller: _version,
                label: 'نسخه',
                hint: '1.2.0',
                icon: HugeIcons.strokeRoundedTag01,
                ltr: true,
                validator: _vVersion,
              ),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: formField(
                controller: _build,
                label: 'شماره بیلد',
                icon: HugeIcons.strokeRoundedHash,
                keyboard: TextInputType.number,
                validator: (v) => vPositiveInt(v, 'شماره بیلد'),
              ),
            ),
          ]),
          formField(
            controller: _min,
            label: 'حداقل نسخه پشتیبانی‌شده (اختیاری)',
            hint: 'مثل 1.0.0 — قدیمی‌تر از این، اجباری به‌روز می‌شود',
            icon: HugeIcons.strokeRoundedShield01,
            ltr: true,
            validator: (v) => _vVersion(v, optional: true),
          ),
          formField(
            controller: _changelog,
            label: 'تغییرات این نسخه (فارسی)',
            hint: '• امکان تازه…\n• رفع اشکال…',
            icon: HugeIcons.strokeRoundedNote01,
            minLines: 3,
            maxLines: 5,
            validator: (v) => vRequired(v, 'متن تغییرات'),
          ),
          formField(
            controller: _url,
            label: 'لینک دانلود (اختیاری)',
            hint: 'https://…',
            icon: HugeIcons.strokeRoundedLink01,
            keyboard: TextInputType.url,
            ltr: true,
            validator: (v) {
              if (v == null || v.trim().isEmpty) return null;
              final u = Uri.tryParse(v.trim());
              if (u == null || !u.hasScheme || u.host.isEmpty) {
                return 'لینک دانلود معتبر نیست؛ با https شروع شود.';
              }
              return null;
            },
          ),
          Row(children: [
            const Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('به‌روزرسانی اجباری', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700)),
                Text('کاربر بدون به‌روزرسانی نمی‌تواند ادامه دهد.',
                    style: TextStyle(color: C.muted, fontSize: 11.5)),
              ]),
            ),
            Switch(
              value: _force,
              activeThumbColor: C.bg,
              activeTrackColor: C.danger,
              onChanged: (v) => setState(() => _force = v),
            ),
          ]),
          const SizedBox(height: 16),
          Row(children: [
            Expanded(child: GhostButton(label: 'انصراف', onPressed: () => Navigator.pop(context, false))),
            const SizedBox(width: 10),
            Expanded(
              child: LimeButton(
                label: widget.existing == null ? 'منتشر کن' : 'ذخیره تغییرات',
                icon: HugeIcons.strokeRoundedUpload01,
                loading: _saving,
                expand: true,
                onPressed: _save,
              ),
            ),
          ]),
        ]),
      ),
    );
  }
}

// ───────────────────────── تنظیمات ─────────────────────────
class SettingsPage extends StatefulWidget {
  const SettingsPage({
    super.key,
    required this.repo,
    required this.onLogout,
    required this.onReconfigure,
    required this.onForcedUpdate,
    this.config,
  });
  final AdminRepo repo;
  final VoidCallback onLogout;
  final VoidCallback onReconfigure;
  final ValueChanged<AppVersionRow> onForcedUpdate;
  final AppConfig? config;
  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  final _form = GlobalKey<FormState>();
  late final _url = TextEditingController(text: widget.config?.url ?? ConfigStore.activeUrl ?? '');
  final _key = TextEditingController();
  bool _saving = false;
  bool _checking = false;

  @override
  void dispose() {
    _url.dispose();
    _key.dispose();
    super.dispose();
  }

  Future<void> _saveConfig() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      await ConfigStore.save(_url.text.trim(), _key.text.trim());
      if (!mounted) return;
      snack(context, 'اتصال ذخیره شد؛ برای اعمال آدرس تازه، برنامه را ببندید و دوباره باز کنید.');
    } catch (e) {
      if (mounted) snack(context, faError(e), error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _checkUpdate() async {
    setState(() => _checking = true);
    final forced = await checkForUpdate(context, widget.repo, manual: true);
    if (mounted) setState(() => _checking = false);
    if (forced != null) widget.onForcedUpdate(forced);
  }

  @override
  Widget build(BuildContext context) {
    final user = Supabase.instance.client.auth.currentUser;
    return PageScaffold(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const PageHeader(title: 'تنظیمات', subtitle: 'حساب مدیر، اتصال Supabase و به‌روزرسانی'),
        const SizedBox(height: 18),
        FadeSlideIn(
          child: GlassCard(
            child: Row(children: [
              Image.asset('assets/icons3d/settings.png', width: 58, height: 58),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('مدیر سامانه', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                  const SizedBox(height: 3),
                  Text(user?.email ?? '—',
                      style: const TextStyle(color: C.muted, fontSize: 12.5),
                      textDirection: TextDirection.ltr, textAlign: TextAlign.right),
                  const SizedBox(height: 3),
                  Text('نسخه پنل ${faNum(appVersion)} (${faNum(appBuild)})',
                      style: const TextStyle(color: C.lime, fontSize: 12, fontWeight: FontWeight.w700)),
                ]),
              ),
              GhostButton(
                  label: 'خروج',
                  icon: HugeIcons.strokeRoundedLogout01,
                  color: C.danger,
                  onPressed: widget.onLogout),
            ]),
          ),
        ),
        const SizedBox(height: 14),
        FadeSlideIn(
          index: 1,
          child: GlassCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                Image.asset('assets/icons3d/subscription.png', width: 48, height: 48),
                const SizedBox(width: 12),
                const Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('به‌روزرسانی پنل', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                    Text('بررسی نسخه تازه در جدول app_versions',
                        style: TextStyle(color: C.muted, fontSize: 11.5)),
                  ]),
                ),
              ]),
              const SizedBox(height: 14),
              LimeButton(
                label: 'بررسی به‌روزرسانی',
                icon: HugeIcons.strokeRoundedRefresh,
                loading: _checking,
                onPressed: _checkUpdate,
              ),
            ]),
          ),
        ),
        const SizedBox(height: 14),
        FadeSlideIn(
          index: 2,
          child: GlassCard(
            child: Form(
              key: _form,
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [
                  Image.asset('assets/icons3d/backup.png', width: 48, height: 48),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('اتصال Supabase', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                      Text('همان پروژه اپ پرسنلی؛ تغییر آدرس نیازمند راه‌اندازی دوباره است.',
                          style: TextStyle(color: C.muted, fontSize: 11.5, height: 1.7)),
                    ]),
                  ),
                ]),
                const SizedBox(height: 16),
                if (widget.config?.fromDefine == true)
                  const _Notice(
                    text: 'اتصال فعلی از --dart-define آمده است و بر تنظیمات ذخیره‌شده اولویت دارد.',
                    color: C.info,
                  ),
                if (widget.config?.fromDefine == true) const SizedBox(height: 14),
                formField(
                  controller: _url,
                  label: 'آدرس پروژه (SUPABASE_URL)',
                  hint: 'https://xxxx.supabase.co',
                  icon: HugeIcons.strokeRoundedGlobe02,
                  keyboard: TextInputType.url,
                  ltr: true,
                  validator: (v) {
                    if (v == null || v.trim().isEmpty) return 'آدرس پروژه را وارد کنید.';
                    final u = Uri.tryParse(v.trim());
                    if (u == null || u.scheme != 'https' || u.host.isEmpty) {
                      return 'آدرس باید معتبر و با https شروع شود.';
                    }
                    return null;
                  },
                ),
                formField(
                  controller: _key,
                  label: 'کلید anon / publishable تازه',
                  hint: 'برای تغییر اتصال، کلید کامل را وارد کنید',
                  icon: HugeIcons.strokeRoundedKey01,
                  ltr: true,
                  minLines: 2,
                  maxLines: 3,
                  validator: (v) {
                    if (v == null || v.trim().isEmpty) return 'کلید را وارد کنید.';
                    if (v.trim().length < 20) return 'کلید ناقص به نظر می‌رسد.';
                    if (v.contains('service_role') || v.trim().startsWith('sb_secret_')) {
                      return 'کلید service_role/secret را وارد نکنید؛ فقط anon/publishable.';
                    }
                    return null;
                  },
                ),
                LimeButton(
                  label: 'ذخیره اتصال',
                  icon: HugeIcons.strokeRoundedFloppyDisk,
                  loading: _saving,
                  onPressed: _saveConfig,
                ),
              ]),
            ),
          ),
        ),
        const SizedBox(height: 14),
        FadeSlideIn(
          index: 3,
          child: GlassCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Image.asset('assets/icons3d/reports.png', width: 48, height: 48),
                const SizedBox(width: 12),
                const Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('جدول‌های پایگاه داده', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                    Text('ساختار مورد انتظار این پنل', style: TextStyle(color: C.muted, fontSize: 11.5)),
                  ]),
                ),
              ]),
              const SizedBox(height: 12),
              const Text(
                'licenses، businesses، license_devices، profiles، plans و app_versions. '
                'اگر جدولی نیست، اسکریپت supabase/license_schema.sql کنار پروژه را در SQL Editor سوپابیس اجرا کنید؛ '
                'همان اسکریپت سیاست‌های RLS مدیر را هم می‌سازد.',
                style: TextStyle(color: C.text2, fontSize: 12.5, height: 1.9),
              ),
            ]),
          ),
        ),
      ]),
    );
  }
}
