import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../cloud/supabase_config_store.dart';
import '../cloud/sync_service.dart';
import 'push_platform.dart';

/// دسته‌های اعلان قابل انتخاب توسط کاربر.
enum PushCategory {
  checks('چک‌ها', 'سررسید و برگشت چک'),
  invoices('فاکتورها', 'سررسید و پرداخت فاکتور'),
  leave('مرخصی', 'درخواست و نتیجهٔ مرخصی'),
  followUps('پیگیری مشتری', 'پیگیری‌های امروز و عقب‌افتاده'),
  license('لایسنس', 'یادآوری تمدید اشتراک');

  const PushCategory(this.label, this.description);
  final String label;
  final String description;
}

/// ترجیحات اعلان فشاری؛ روی دستگاه ذخیره و هنگام ثبت دستگاه
/// به Supabase هم فرستاده می‌شود تا سرور همان را رعایت کند.
class PushPreferences {
  const PushPreferences({
    this.enabled = true,
    this.categories = const {
      PushCategory.checks,
      PushCategory.invoices,
      PushCategory.leave,
      PushCategory.followUps,
      PushCategory.license,
    },
    this.quietStartHour = 22,
    this.quietEndHour = 8,
    this.reminderLeadDays = 3,
  });

  final bool enabled;
  final Set<PushCategory> categories;

  /// ساعات سکوت؛ بازه می‌تواند از نیمه‌شب عبور کند (مثل ۲۲ تا ۸).
  final int quietStartHour;
  final int quietEndHour;

  /// چند روز پیش از سررسید یادآوری شود.
  final int reminderLeadDays;

  bool isQuietAt(DateTime at) {
    if (quietStartHour == quietEndHour) return false;
    final hour = at.hour;
    if (quietStartHour < quietEndHour) {
      return hour >= quietStartHour && hour < quietEndHour;
    }
    return hour >= quietStartHour || hour < quietEndHour;
  }

  PushPreferences copyWith({
    bool? enabled,
    Set<PushCategory>? categories,
    int? quietStartHour,
    int? quietEndHour,
    int? reminderLeadDays,
  }) => PushPreferences(
    enabled: enabled ?? this.enabled,
    categories: categories ?? this.categories,
    quietStartHour: (quietStartHour ?? this.quietStartHour).clamp(0, 23),
    quietEndHour: (quietEndHour ?? this.quietEndHour).clamp(0, 23),
    reminderLeadDays: (reminderLeadDays ?? this.reminderLeadDays).clamp(0, 30),
  );

  Map<String, dynamic> toJson() => {
    'enabled': enabled,
    'categories': categories.map((category) => category.name).toList(),
    'quietStartHour': quietStartHour,
    'quietEndHour': quietEndHour,
    'reminderLeadDays': reminderLeadDays,
  };

  factory PushPreferences.fromJson(Map<String, dynamic> json) {
    final rawCategories = (json['categories'] as List?) ?? const [];
    return PushPreferences(
      enabled: json['enabled'] as bool? ?? true,
      categories: PushCategory.values
          .where((category) => rawCategories.contains(category.name))
          .toSet(),
      quietStartHour: ((json['quietStartHour'] as num?) ?? 22).toInt().clamp(
        0,
        23,
      ),
      quietEndHour: ((json['quietEndHour'] as num?) ?? 8).toInt().clamp(0, 23),
      reminderLeadDays: ((json['reminderLeadDays'] as num?) ?? 3).toInt().clamp(
        0,
        30,
      ),
    );
  }
}

/// مدیریت مجوز، ترجیحات و ثبت اشتراک پوش.
///
/// ارسال واقعی از سرور انجام می‌شود: Supabase Edge Function با
/// کلید خصوصی VAPID برای وب و FCM/APNs برای موبایل. کلاینت فقط
/// اشتراک/توکن و ترجیحات را در جدول `device_tokens` ثبت می‌کند.
class PushNotificationService extends ChangeNotifier {
  PushNotificationService._();
  static final PushNotificationService instance = PushNotificationService._();

  static const String _prefsKey = 'push_preferences_v1';

  /// کلید عمومی VAPID فقط از بیلد می‌آید:
  /// `--dart-define=WEB_PUSH_VAPID_PUBLIC_KEY=...`
  static const String vapidPublicKey = String.fromEnvironment(
    'WEB_PUSH_VAPID_PUBLIC_KEY',
  );

  PushPreferences preferences = const PushPreferences();
  PushPlatformStatus? status;
  bool loaded = false;
  bool busy = false;
  String? lastMessageFa;
  bool registeredOnServer = false;

  bool get hasVapidKey => vapidPublicKey.trim().isNotEmpty;

  Future<void> load() async {
    if (loaded) return;
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_prefsKey);
    if (raw != null && raw.isNotEmpty) {
      try {
        preferences = PushPreferences.fromJson(
          Map<String, dynamic>.from(jsonDecode(raw) as Map),
        );
      } catch (_) {
        preferences = const PushPreferences();
      }
    }
    status = await PushPlatform.status();
    loaded = true;
    notifyListeners();
  }

  Future<void> refreshStatus() async {
    status = await PushPlatform.status();
    notifyListeners();
  }

  Future<void> updatePreferences(PushPreferences value) async {
    preferences = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefsKey, jsonEncode(value.toJson()));
    notifyListeners();
    // اگر اشتراک موجود است، ترجیحات تازه روی سرور هم به‌روز شود.
    if (status?.subscriptionJson != null) {
      await registerCurrentSubscription();
    }
  }

  Future<void> requestPermission() async {
    busy = true;
    notifyListeners();
    try {
      status = await PushPlatform.requestPermission(
        vapidPublicKey: vapidPublicKey.trim(),
      );
      lastMessageFa = status?.messageFa;
      if (status?.subscriptionJson != null) {
        await registerCurrentSubscription();
      }
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  Future<bool> showTestNotification() async {
    await load();
    if (!preferences.enabled) {
      lastMessageFa = 'اعلان فشاری در تنظیمات خاموش است.';
      notifyListeners();
      return false;
    }
    if (preferences.isQuietAt(DateTime.now())) {
      lastMessageFa =
          'الان داخل ساعات سکوت است؛ اعلان آزمایشی هم فرستاده نشد تا تنظیم شما رعایت شود.';
      notifyListeners();
      return false;
    }
    final ok = await PushPlatform.showLocal(
      title: 'دیتادیت',
      body: 'اعلان آزمایشی با موفقیت رسید.',
      route: '/dashboard',
    );
    lastMessageFa = ok
        ? 'اعلان آزمایشی فرستاده شد.'
        : 'اعلان آزمایشی فرستاده نشد؛ مجوز مرورگر یا پیکربندی موبایل را بررسی کنید.';
    notifyListeners();
    return ok;
  }

  /// ثبت اشتراک فعلی در Supabase. اگر سرور/ورود/کسب‌وکار آماده
  /// نباشد، پیام دقیق فارسی برمی‌گردد و چیزی جعل نمی‌شود.
  Future<String> registerCurrentSubscription() async {
    await load();
    final subscriptionJson = status?.subscriptionJson;
    if (subscriptionJson == null || subscriptionJson.isEmpty) {
      registeredOnServer = false;
      lastMessageFa = hasVapidKey
          ? 'هنوز اشتراک پوشی برای ثبت وجود ندارد؛ اول مجوز اعلان را فعال کنید.'
          : 'کلید عمومی VAPID در بیلد تنظیم نشده؛ اشتراک سروری ساخته نمی‌شود.';
      notifyListeners();
      return lastMessageFa!;
    }
    final store = SupabaseConfigStore.instance;
    await store.load();
    await store.initializeIfConfigured();
    final client = store.client;
    final userId = store.currentUserId;
    await SyncService.instance.load();
    final businessId = SyncService.instance.businessId;
    if (client == null || userId == null) {
      registeredOnServer = false;
      lastMessageFa =
          'اشتراک مرورگر آماده است، اما برای ثبت روی سرور باید Supabase وصل و کاربر وارد شده باشد.';
      notifyListeners();
      return lastMessageFa!;
    }
    if (businessId == null || businessId.isEmpty) {
      registeredOnServer = false;
      lastMessageFa =
          'اشتراک مرورگر آماده است، اما شناسهٔ کسب‌وکار در تنظیمات ابری ثبت نشده است.';
      notifyListeners();
      return lastMessageFa!;
    }
    try {
      final subscription = jsonDecode(subscriptionJson);
      final endpoint = subscription is Map
          ? subscription['endpoint']?.toString() ?? ''
          : '';
      if (endpoint.isEmpty) {
        throw const FormatException('endpoint missing');
      }
      await client.from('device_tokens').upsert({
        'business_id': businessId,
        'user_id': userId,
        'platform': kIsWeb ? 'web' : defaultTargetPlatform.name,
        'token': endpoint,
        'endpoint': endpoint,
        'subscription': subscription,
        'preferences': preferences.toJson(),
        'is_active': preferences.enabled,
        'last_seen_at': DateTime.now().toUtc().toIso8601String(),
      }, onConflict: 'business_id,token');
      registeredOnServer = true;
      lastMessageFa = 'این دستگاه برای اعلان فشاری روی سرور ثبت شد.';
    } catch (_) {
      registeredOnServer = false;
      lastMessageFa =
          'ثبت دستگاه روی سرور انجام نشد؛ جدول device_tokens و سیاست‌های RLS را با مایگریشن تازه بررسی کنید.';
    }
    notifyListeners();
    return lastMessageFa!;
  }
}
