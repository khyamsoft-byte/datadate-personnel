import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';

import '../../app/theme/app_palette.dart';
import '../../app/theme/app_tokens.dart';
import '../../core/utils/fa_num.dart';
import 'supabase_config_store.dart';
import 'sync_service.dart';

enum SupabaseReadinessState { ready, action, error, unknown }

class SupabaseReadinessItem {
  const SupabaseReadinessItem({
    required this.id,
    required this.title,
    required this.detail,
    required this.state,
  });

  final String id;
  final String title;
  final String detail;
  final SupabaseReadinessState state;

  bool get ready => state == SupabaseReadinessState.ready;
}

class SupabaseReadinessReport {
  const SupabaseReadinessReport({required this.items, required this.checkedAt});

  final List<SupabaseReadinessItem> items;
  final DateTime checkedAt;

  int get readyCount => items.where((item) => item.ready).length;
  bool get fullyReady => readyCount == items.length;
}

/// بررسی آمادگی اتصال Supabase بدون جعل موفقیت.
///
/// این سرویس فقط وقتی چیزی را «آماده» می‌گوید که واقعاً از پیکربندی
/// محلی، سلامت Auth، پروفایل کاربر یا RPC سرور خوانده باشد. اگر
/// پروژه/کلید/کاربر هنوز تنظیم نشده باشد، دقیقاً همان قدم بعدی را
/// به فارسی نشان می‌دهد.
class SupabaseReadinessService {
  SupabaseReadinessService._();

  static final SupabaseReadinessService instance = SupabaseReadinessService._();

  final SupabaseConfigStore _store = SupabaseConfigStore.instance;
  final SyncService _sync = SyncService.instance;

  static bool isUuid(String? value) =>
      value != null &&
      RegExp(
        r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
      ).hasMatch(value.trim());

  /// ارزیابی خالص و قابل تست از روی مقادیر خوانده‌شده.
  static List<SupabaseReadinessItem> evaluate({
    required bool hasConfig,
    required bool urlValid,
    required bool? healthOk,
    required bool initialized,
    required bool needsRestart,
    required bool signedIn,
    required String? businessId,
    required bool? profileMatchesBusiness,
    required Map<String, dynamic>? server,
    required String? serverErrorFa,
    required bool realtimeActive,
    required int queueCount,
    required DateTime? lastSyncAt,
  }) {
    SupabaseReadinessItem item(
      String id,
      String title,
      String detail,
      SupabaseReadinessState state,
    ) => SupabaseReadinessItem(
      id: id,
      title: title,
      detail: detail,
      state: state,
    );

    final businessValid = isUuid(businessId);
    final schemaReady = server?['schema_ready'] == true;
    final rlsReady = server?['rls_ready'] == true;
    final realtimeReady = server?['realtime_ready'] == true;
    final pushReady = server?['push_ready'] == true;
    final ordersReady = server?['orders_ready'] == true;

    return [
      item(
        'config',
        'آدرس پروژه و کلید عمومی',
        hasConfig
            ? (urlValid
                  ? 'ذخیره شده است؛ کلید کامل نمایش داده نمی‌شود.'
                  : 'آدرس ذخیره‌شده معتبر نیست و باید اصلاح شود.')
            : 'URL پروژه و کلید anon/publishable هنوز وارد نشده است.',
        hasConfig && urlValid
            ? SupabaseReadinessState.ready
            : SupabaseReadinessState.action,
      ),
      item(
        'health',
        'پاسخ‌گویی سرور Auth',
        healthOk == null
            ? 'بعد از ذخیره پیکربندی، با دکمه بررسی آمادگی تست می‌شود.'
            : healthOk
            ? 'سرور Auth پاسخ سالم داد.'
            : 'سرور Auth پاسخ سالم نداد؛ URL، کلید و اینترنت را بررسی کنید.',
        healthOk == null
            ? SupabaseReadinessState.unknown
            : healthOk
            ? SupabaseReadinessState.ready
            : SupabaseReadinessState.error,
      ),
      item(
        'client',
        'کلاینت برنامه',
        needsRestart
            ? 'تنظیمات عوض شده و برنامه باید یک‌بار دوباره باز شود.'
            : initialized
            ? 'کلاینت Supabase در برنامه مقداردهی شده است.'
            : 'بعد از ذخیره پیکربندی، کلاینت مقداردهی می‌شود.',
        initialized && !needsRestart
            ? SupabaseReadinessState.ready
            : SupabaseReadinessState.action,
      ),
      item(
        'auth',
        'ورود کاربر',
        signedIn
            ? 'کاربر وارد حساب ابری شده است.'
            : 'هنوز کاربری وارد نشده؛ همگام‌سازی و RLS بدون ورود انجام نمی‌شود.',
        signedIn ? SupabaseReadinessState.ready : SupabaseReadinessState.action,
      ),
      item(
        'business',
        'شناسه کسب‌وکار و عضویت',
        !businessValid
            ? 'شناسه UUID کسب‌وکار هنوز وارد نشده یا معتبر نیست.'
            : profileMatchesBusiness == null
            ? 'شناسه وارد شده؛ تطابق عضویت بعد از ورود و اجرای اسکیما بررسی می‌شود.'
            : profileMatchesBusiness
            ? 'پروفایل کاربر به همین کسب‌وکار وصل است.'
            : 'پروفایل کاربر به این کسب‌وکار وصل نیست؛ profiles.business_id را اصلاح کنید.',
        businessValid && profileMatchesBusiness == true
            ? SupabaseReadinessState.ready
            : businessValid && profileMatchesBusiness == null
            ? SupabaseReadinessState.unknown
            : SupabaseReadinessState.action,
      ),
      item(
        'schema',
        'جدول‌ها، RLS و تابع لایسنس',
        server == null
            ? (serverErrorFa ??
                  'بعد از ورود، تابع datadate_readiness روی سرور بررسی می‌شود.')
            : schemaReady && rlsReady
            ? 'جدول‌های لازم، RLS و validate_license روی سرور آماده‌اند.'
            : 'اسکیما یا RLS کامل نیست؛ schema.sql و migration آمادگی را اجرا کنید.',
        server == null
            ? SupabaseReadinessState.unknown
            : schemaReady && rlsReady
            ? SupabaseReadinessState.ready
            : SupabaseReadinessState.action,
      ),
      item(
        'realtime',
        'Realtime فاکتور و حضور',
        realtimeActive && realtimeReady
            ? 'اشتراک زنده فعال و جدول‌ها در publication هستند.'
            : realtimeActive
            ? 'اشتراک برنامه فعال است؛ publication سرور هنوز تأیید نشده است.'
            : realtimeReady
            ? 'publication سرور آماده است؛ اشتراک برنامه بعد از ورود فعال می‌شود.'
            : 'بعد از ورود و اجرای اسکیما، اشتراک زنده بررسی می‌شود.',
        realtimeActive && realtimeReady
            ? SupabaseReadinessState.ready
            : SupabaseReadinessState.unknown,
      ),
      item(
        'push-orders',
        'اعلان فشاری و سفارش اشتراک',
        server == null
            ? 'جدول device_tokens و subscription_orders بعد از ورود بررسی می‌شود.'
            : pushReady && ordersReady
            ? 'جدول ثبت دستگاه و سفارش اشتراک روی سرور آماده‌اند.'
            : 'migration آمادگی هنوز کامل اجرا نشده است.',
        server == null
            ? SupabaseReadinessState.unknown
            : pushReady && ordersReady
            ? SupabaseReadinessState.ready
            : SupabaseReadinessState.action,
      ),
      item(
        'sync',
        'صف آفلاین و آخرین همگام‌سازی',
        queueCount > 0
            ? '${FaNum.ofInt(queueCount)} تغییر در صف ارسال است.'
            : lastSyncAt == null
            ? 'صف خالی است؛ هنوز همگام‌سازی موفقی ثبت نشده است.'
            : 'صف خالی و آخرین همگام‌سازی ثبت شده است.',
        queueCount == 0 && lastSyncAt != null
            ? SupabaseReadinessState.ready
            : SupabaseReadinessState.unknown,
      ),
    ];
  }

  Future<SupabaseReadinessReport> check({bool testHealth = true}) async {
    await _store.load();
    await _sync.load();

    bool? healthOk;
    if (_store.hasConfig && testHealth) {
      final result = await _store.testConnection();
      healthOk = result.$1;
    } else if (_store.status == CloudConnectionStatus.connected) {
      healthOk = true;
    }
    if (_store.hasConfig && !_store.needsRestart) {
      await _store.initializeIfConfigured();
    }

    bool? profileMatches;
    Map<String, dynamic>? server;
    String? serverError;
    final client = _store.client;
    final userId = _store.currentUserId;
    if (client != null && userId != null) {
      try {
        final profile = await client
            .from('profiles')
            .select('business_id, role, is_active')
            .eq('id', userId)
            .maybeSingle();
        if (profile != null && isUuid(_sync.businessId)) {
          profileMatches =
              profile['business_id']?.toString() == _sync.businessId &&
              profile['is_active'] != false;
        } else if (profile != null) {
          profileMatches = false;
        }
      } catch (e) {
        serverError = cloudErrorFa(e);
      }
      try {
        final raw = await client.rpc('datadate_readiness');
        if (raw is Map) {
          server = raw.cast<String, dynamic>();
        } else {
          serverError =
              'پاسخ تابع آمادگی سرور معتبر نیست؛ migration را دوباره اجرا کنید.';
        }
      } catch (e) {
        serverError =
            'تابع datadate_readiness پیدا نشد یا اجرا نشد؛ '
            'migration آمادگی را در SQL Editor اجرا کنید. (${cloudErrorFa(e)})';
      }
    }

    return SupabaseReadinessReport(
      checkedAt: DateTime.now(),
      items: evaluate(
        hasConfig: _store.hasConfig,
        urlValid: SupabaseConfigStore.validateUrl(_store.url) == null,
        healthOk: healthOk,
        initialized: _store.isInitialized,
        needsRestart: _store.needsRestart,
        signedIn: _store.isSignedIn,
        businessId: _sync.businessId,
        profileMatchesBusiness: profileMatches,
        server: server,
        serverErrorFa: serverError,
        realtimeActive: _sync.realtimeActive,
        queueCount: _sync.queueCount,
        lastSyncAt: _sync.lastSyncAt,
      ),
    );
  }
}

class SupabaseReadinessCard extends StatefulWidget {
  const SupabaseReadinessCard({super.key});

  @override
  State<SupabaseReadinessCard> createState() => _SupabaseReadinessCardState();
}

class _SupabaseReadinessCardState extends State<SupabaseReadinessCard> {
  SupabaseReadinessReport? _report;
  bool _busy = false;

  Future<void> _check() async {
    setState(() => _busy = true);
    try {
      final report = await SupabaseReadinessService.instance.check();
      if (mounted) setState(() => _report = report);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final report = _report;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: pal.surface,
        borderRadius: BorderRadius.circular(AppRadius.xl),
        border: Border.all(color: pal.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              HugeIcon(
                icon: HugeIcons.strokeRoundedCheckmarkBadge01,
                size: 22,
                color: pal.primaryDeep,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'چک‌لیست آمادگی Supabase',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: pal.textPrimary,
                  ),
                ),
              ),
              if (report != null)
                Text(
                  '${FaNum.ofInt(report.readyCount)} از '
                  '${FaNum.ofInt(report.items.length)} آماده',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: report.fullyReady ? pal.success : pal.warning,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'این بررسی هیچ موفقیتی را حدس نمی‌زند؛ هر مورد از تنظیمات، '
            'سرور یا پروفایل واقعی خوانده می‌شود.',
            style: TextStyle(
              fontSize: 12.5,
              color: pal.textSecondary,
              height: 1.8,
            ),
          ),
          const SizedBox(height: 14),
          if (report == null)
            Text(
              'برای دیدن قدم‌های باقی‌مانده، بررسی آمادگی را اجرا کنید.',
              style: TextStyle(fontSize: 12.5, color: pal.textMuted),
            )
          else
            for (final item in report.items) _row(pal, item),
          const SizedBox(height: 14),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFF141416),
              foregroundColor: const Color(0xFFBFE35C),
              minimumSize: const Size.fromHeight(52),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(99),
              ),
            ),
            onPressed: _busy ? null : _check,
            icon: _busy
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const HugeIcon(
                    icon: HugeIcons.strokeRoundedRefresh,
                    size: 18,
                  ),
            label: Text(_busy ? 'در حال بررسی…' : 'بررسی آمادگی اتصال'),
          ),
        ],
      ),
    );
  }

  Widget _row(AppPalette pal, SupabaseReadinessItem item) {
    final (icon, color) = switch (item.state) {
      SupabaseReadinessState.ready => (
        HugeIcons.strokeRoundedCheckmarkCircle02,
        pal.success,
      ),
      SupabaseReadinessState.action => (
        HugeIcons.strokeRoundedAlertCircle,
        pal.warning,
      ),
      SupabaseReadinessState.error => (
        HugeIcons.strokeRoundedCancelCircle,
        pal.danger,
      ),
      SupabaseReadinessState.unknown => (
        HugeIcons.strokeRoundedHelpCircle,
        pal.textMuted,
      ),
    };
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          HugeIcon(icon: icon, size: 20, color: color),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.title,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: pal.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  item.detail,
                  style: TextStyle(
                    fontSize: 12,
                    color: pal.textSecondary,
                    height: 1.7,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
