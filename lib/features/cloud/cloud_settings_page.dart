import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:hugeicons/hugeicons.dart';

import '../../app/theme/app_palette.dart';
import '../../app/theme/app_tokens.dart';
import '../../core/utils/fa_num.dart';
import '../../core/utils/jalali.dart';
import '../../core/widgets/app_buttons.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/app_inputs.dart';
import '../../core/widgets/app_page.dart';
import '../../core/widgets/feedback.dart';
import 'license_service.dart';
import 'supabase_config_store.dart';
import 'supabase_readiness.dart';
import 'sync_service.dart';
import 'update_service.dart';

/// صفحه تنظیمات ابری: اتصال Supabase، تست اتصال، همگام‌سازی،
/// وضعیت حساب و لایسنس و بررسی به‌روزرسانی.
/// مسیر پیشنهادی: /cloud-settings
class CloudSettingsPage extends StatefulWidget {
  const CloudSettingsPage({super.key});

  @override
  State<CloudSettingsPage> createState() => _CloudSettingsPageState();
}

class _CloudSettingsPageState extends State<CloudSettingsPage> {
  final SupabaseConfigStore _store = SupabaseConfigStore.instance;
  final SyncService _sync = SyncService.instance;
  final LicenseService _license = LicenseService.instance;

  final _formKey = GlobalKey<FormState>();
  final _url = TextEditingController();
  final _anonKey = TextEditingController();
  final _updateEndpoint = TextEditingController();
  final _businessId = TextEditingController();

  bool _loading = true;
  bool _busy = false;
  bool _obscureKey = true;
  String? _errorFa;
  String? _testResultFa;
  bool _testOk = false;

  @override
  void initState() {
    super.initState();
    _store.addListener(_onChanged);
    _sync.addListener(_onChanged);
    _license.addListener(_onChanged);
    _bootstrap();
  }

  @override
  void dispose() {
    _store.removeListener(_onChanged);
    _sync.removeListener(_onChanged);
    _license.removeListener(_onChanged);
    _url.dispose();
    _anonKey.dispose();
    _updateEndpoint.dispose();
    _businessId.dispose();
    super.dispose();
  }

  void _onChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _bootstrap() async {
    await _store.load();
    await _sync.load();
    await _license.load();
    _url.text = _store.url;
    _updateEndpoint.text = _store.updateEndpointUrl;
    _businessId.text = _sync.businessId ?? '';
    if (_store.hasConfig) {
      await _store.initializeIfConfigured();
      await _sync.subscribeRealtime(
        onChange: (table, record) {
          // تغییر زنده از دستگاه دیگر: کش همان مجموعه تازه می‌شود.
          final collection = SyncCollection.values
              .where((c) => c.table == table)
              .firstOrNull;
          if (collection != null) _sync.pull(collection);
        },
      );
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _busy = true;
      _errorFa = null;
    });
    try {
      final message = await _store.save(
        url: _url.text,
        anonKey: _anonKey.text,
        updateEndpointUrl: _updateEndpoint.text,
      );
      await _sync.setBusinessId(_businessId.text);
      if (!mounted) return;
      if (_store.status == CloudConnectionStatus.error) {
        setState(() => _errorFa = message);
      } else {
        AppToast.show(context, message);
      }
    } catch (e) {
      if (mounted) setState(() => _errorFa = cloudErrorFa(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _test() async {
    setState(() {
      _busy = true;
      _testResultFa = null;
    });
    final (ok, message) = await _store.testConnection();
    if (mounted) {
      setState(() {
        _busy = false;
        _testOk = ok;
        _testResultFa = message;
      });
    }
  }

  Future<void> _syncNow() async {
    final result = await _sync.syncNow();
    if (!mounted) return;
    if (result.ok) {
      AppToast.show(context, result.messageFa);
    } else {
      setState(() => _errorFa = result.messageFa);
    }
  }

  Future<void> _clearConfig() async {
    final ok = await showConfirmDialog(
      context,
      title: 'حذف تنظیمات ابری؟',
      message:
          'آدرس سرور و کلید از این دستگاه پاک می‌شود و برنامه به حالت آفلاین برمی‌گردد. داده‌های محلی حذف نمی‌شوند.',
      confirmLabel: 'حذف تنظیمات',
      destructive: true,
      icon: HugeIcons.strokeRoundedCloudOff,
    );
    if (!ok || !mounted) return;
    await _store.clear();
    _url.clear();
    _anonKey.clear();
    _updateEndpoint.clear();
    if (mounted) {
      AppToast.show(context, 'تنظیمات ابری حذف شد؛ برنامه آفلاین کار می‌کند.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    return PageScaffold(
      title: 'تنظیمات ابری',
      subtitle: 'اتصال، همگام‌سازی و پشتیبان‌گیری',
      icon: HugeIcons.strokeRoundedCloud,
      showBackButton: true,
      showGlobalSearch: false,
      child: _loading
          ? const CloudSkeleton(rows: 4)
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                CloudEntrance(
                  index: 0,
                  child: CloudOfflineBanner(
                    store: _store,
                    queueCount: _sync.queueCount,
                  ),
                ),
                const SizedBox(height: 16),
                CloudEntrance(index: 1, child: _headerCard(pal)),
                const SizedBox(height: 16),
                CloudEntrance(index: 2, child: _configCard(pal)),
                const SizedBox(height: 16),
                const CloudEntrance(index: 3, child: SupabaseReadinessCard()),
                const SizedBox(height: 16),
                CloudEntrance(index: 4, child: _syncCard(pal)),
                const SizedBox(height: 16),
                CloudEntrance(index: 5, child: _accountCard(pal)),
                const SizedBox(height: 16),
                const CloudEntrance(index: 6, child: UpdateCheckTile()),
                if (_errorFa != null) ...[
                  const SizedBox(height: 16),
                  CloudErrorView(
                    message: _errorFa!,
                    onRetry: () => setState(() => _errorFa = null),
                  ),
                ],
              ],
            ),
    );
  }

  Widget _headerCard(AppPalette pal) {
    return Container(
      decoration: BoxDecoration(
        gradient: pal.heroFill,
        borderRadius: BorderRadius.circular(AppRadius.xl),
      ),
      padding: const EdgeInsets.all(20),
      child: Row(
        children: [
          Image.asset(
            'assets/icons3d/backup.webp',
            width: 76,
            height: 76,
            cacheWidth: 152,
            cacheHeight: 152,
            errorBuilder: (_, __, ___) => HugeIcon(
              icon: HugeIcons.strokeRoundedCloud,
              size: 56,
              color: pal.primaryBright,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'پشتیبان و همگام‌سازی ابری',
                  style: TextStyle(
                    fontFamily: 'Lalezar',
                    fontSize: 22,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  _store.hasConfig
                      ? 'سرور: ${_store.url}'
                      : 'هنوز سروری تنظیم نشده؛ داده‌ها فقط روی همین دستگاه‌اند.',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.white.withValues(alpha: 0.8),
                    height: 1.7,
                  ),
                ),
              ],
            ),
          ),
          CloudStatusChip(status: _store.status),
        ],
      ),
    );
  }

  Widget _configCard(AppPalette pal) {
    return AppCard(
      padding: const EdgeInsets.all(20),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                HugeIcon(
                  icon: HugeIcons.strokeRoundedServerStack01,
                  size: 20,
                  color: pal.primaryDeep,
                ),
                const SizedBox(width: 8),
                Text(
                  'اتصال به Supabase',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: pal.textPrimary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'از داشبورد Supabase پروژه‌تان، آدرس (Project URL) و کلید عمومی '
              '(anon / publishable) را کپی کنید. هرگز کلید service_role را وارد نکنید.',
              style: TextStyle(
                fontSize: 11.5,
                color: pal.textMuted,
                height: 1.8,
              ),
            ),
            const SizedBox(height: 16),
            Directionality(
              textDirection: TextDirection.ltr,
              child: AppTextField(
                controller: _url,
                label: 'آدرس سرور (Project URL)',
                hint: 'https://xxxx.supabase.co',
                icon: HugeIcons.strokeRoundedGlobe02,
                keyboardType: TextInputType.url,
                validator: (v) => SupabaseConfigStore.validateUrl(v ?? ''),
              ),
            ),
            const SizedBox(height: 14),
            Directionality(
              textDirection: TextDirection.ltr,
              child: AppTextField(
                controller: _anonKey,
                label: 'کلید عمومی (anon / publishable)',
                hint: _store.hasConfig
                    ? 'ذخیره شده: ${_store.maskedKey} — برای تغییر، کلید جدید را وارد کنید'
                    : 'sb_publishable_… یا eyJ…',
                icon: HugeIcons.strokeRoundedKey01,
                obscure: _obscureKey,
                validator: (v) {
                  // اگر قبلاً ذخیره شده و فیلد خالی است، همان کلید قبلی می‌ماند
                  // فقط وقتی کاربر چیزی وارد کرده اعتبارسنجی می‌کنیم؛
                  // ذخیره با کلید خالی در _save رد می‌شود.
                  if ((v ?? '').trim().isEmpty) {
                    return 'کلید عمومی را وارد کنید.';
                  }
                  return SupabaseConfigStore.validateAnonKey(v!);
                },
                suffix: IconButton(
                  tooltip: _obscureKey ? 'نمایش کلید' : 'پنهان‌کردن کلید',
                  onPressed: () => setState(() => _obscureKey = !_obscureKey),
                  icon: HugeIcon(
                    icon: _obscureKey
                        ? HugeIcons.strokeRoundedView
                        : HugeIcons.strokeRoundedViewOff,
                    size: 20,
                    color: pal.textMuted,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Directionality(
              textDirection: TextDirection.ltr,
              child: AppTextField(
                controller: _businessId,
                label: 'شناسه کسب‌وکار ابری (business_id)',
                hint: 'xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx',
                icon: HugeIcons.strokeRoundedStore01,
                helper: 'شناسه ردیف کسب‌وکار شما در جدول businesses.',
              ),
            ),
            const SizedBox(height: 14),
            Directionality(
              textDirection: TextDirection.ltr,
              child: AppTextField(
                controller: _updateEndpoint,
                label: 'آدرس سرور به‌روزرسانی (اختیاری)',
                hint: 'https://example.com/version.json',
                icon: HugeIcons.strokeRoundedDownload01,
                keyboardType: TextInputType.url,
                helper:
                    'اگر جدول app_versions نباشد، از این JSON خوانده می‌شود.',
              ),
            ),
            if (_store.needsRestart) ...[
              const SizedBox(height: 14),
              CloudErrorView(
                message:
                    'تنظیمات جدید ذخیره شده است؛ برای اعمال آن برنامه را یک‌بار ببندید و دوباره باز کنید.',
              ),
            ],
            if (_testResultFa != null) ...[
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: _testOk ? pal.successSoft : pal.dangerSoft,
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  border: Border.all(
                    color: (_testOk ? pal.success : pal.danger).withValues(
                      alpha: 0.4,
                    ),
                  ),
                ),
                child: Row(
                  children: [
                    HugeIcon(
                      icon: _testOk
                          ? HugeIcons.strokeRoundedCheckmarkCircle02
                          : HugeIcons.strokeRoundedAlertCircle,
                      size: 18,
                      color: _testOk ? pal.success : pal.danger,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _testResultFa!,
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
              ),
            ],
            const SizedBox(height: 18),
            Row(
              children: [
                Expanded(
                  child: CloudPressable(
                    onTap: _busy ? null : _save,
                    child: SolidButton(
                      label: 'ذخیره و اتصال',
                      icon: HugeIcons.strokeRoundedFloppyDisk,
                      loading: _busy,
                      onPressed: _busy ? null : _save,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: SolidButton(
                    label: 'تست اتصال',
                    icon: HugeIcons.strokeRoundedWifi01,
                    outlined: true,
                    onPressed: _busy ? null : _test,
                  ),
                ),
              ],
            ),
            if (_store.hasConfig) ...[
              const SizedBox(height: 10),
              TextButton.icon(
                onPressed: _busy ? null : _clearConfig,
                icon: HugeIcon(
                  icon: HugeIcons.strokeRoundedDelete02,
                  size: 16,
                  color: pal.danger,
                ),
                label: Text(
                  'حذف تنظیمات ابری و بازگشت به حالت آفلاین',
                  style: TextStyle(color: pal.danger, fontSize: 12.5),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _syncCard(AppPalette pal) {
    final last = _sync.lastSyncAt;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              HugeIcon(
                icon: HugeIcons.strokeRoundedCloudUpload,
                size: 20,
                color: pal.primaryDeep,
              ),
              const SizedBox(width: 8),
              Text(
                'همگام‌سازی داده‌ها',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: pal.textPrimary,
                ),
              ),
              const Spacer(),
              if (_sync.queueCount > 0)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: pal.warning.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                  ),
                  child: Text(
                    '${FaNum.ofInt(_sync.queueCount)} در صف ارسال',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: pal.warning,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            _sync.queueCount == 0
                ? 'صف ارسال خالی است؛ همه تغییرات فرستاده شده‌اند.'
                : 'تغییرات آفلاین در صف‌اند و با اتصال اینترنت خودکار ارسال می‌شوند.',
            style: TextStyle(
              fontSize: 12,
              color: pal.textSecondary,
              height: 1.8,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            last == null
                ? 'هنوز همگام‌سازی کاملی انجام نشده است.'
                : 'آخرین همگام‌سازی: ${_jalaliLabel(last)}',
            style: TextStyle(fontSize: 11.5, color: pal.textMuted),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Container(
                width: 9,
                height: 9,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: _sync.realtimeActive
                      ? const Color(0xFF8FB83A)
                      : pal.textMuted,
                ),
              ),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  _sync.realtimeActive
                      ? 'Realtime فعال است؛ تغییرات فاکتور و حضور دستگاه‌های دیگر زنده می‌رسد.'
                      : 'Realtime فعال نیست؛ با اتصال ابری و شناسهٔ کسب‌وکار فعال می‌شود. حالت محلی بدون آن هم کامل کار می‌کند.',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: pal.textMuted,
                    height: 1.7,
                  ),
                ),
              ),
            ],
          ),
          if (_sync.lastErrorFa != null) ...[
            const SizedBox(height: 12),
            CloudErrorView(message: _sync.lastErrorFa!, onRetry: _syncNow),
          ],
          const SizedBox(height: 16),
          CloudPressable(
            onTap: _sync.isSyncing ? null : _syncNow,
            child: SolidButton(
              label: _sync.isSyncing
                  ? 'در حال همگام‌سازی…'
                  : 'همگام‌سازی اکنون',
              icon: HugeIcons.strokeRoundedRefresh,
              loading: _sync.isSyncing,
              onPressed: _sync.isSyncing ? null : _syncNow,
            ),
          ),
        ],
      ),
    );
  }

  Widget _accountCard(AppPalette pal) {
    final licenseState = _license.state;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _linkRow(
            pal,
            icon: HugeIcons.strokeRoundedUser,
            title: 'حساب ابری',
            subtitle: _store.isSignedIn
                ? 'وارد شده‌اید: ${_store.currentUserEmail ?? ''}'
                : 'وارد نشده‌اید؛ برای همگام‌سازی بین دستگاه‌ها وارد شوید.',
            onTap: () => context.push('/auth'),
          ),
          Divider(height: 24, color: pal.border),
          _linkRow(
            pal,
            icon: HugeIcons.strokeRoundedKey01,
            title: 'لایسنس و اشتراک',
            subtitle: licenseState == null
                ? 'لایسنسی فعال نیست.'
                : 'پلن ${licenseState.planNameFa}'
                      '${licenseState.daysRemaining == null ? '' : ' — ${FaNum.ofInt(licenseState.daysRemaining!)} روز مانده'}',
            onTap: () => context.push('/license'),
          ),
        ],
      ),
    );
  }

  String _jalaliLabel(DateTime dt) {
    final j = JalaliDate.fromDateTime(dt);
    final hh = dt.hour.toString().padLeft(2, '0');
    final mm = dt.minute.toString().padLeft(2, '0');
    return FaNum.convert('${j.day} ${j.monthName} ${j.year} — $hh:$mm');
  }

  Widget _linkRow(
    AppPalette pal, {
    required List<List<dynamic>> icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return CloudPressable(
      onTap: onTap,
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: pal.purpleSoft,
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            child: Center(
              child: HugeIcon(icon: icon, size: 22, color: pal.primaryDeep),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: pal.textPrimary,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontSize: 11.5,
                    color: pal.textMuted,
                    height: 1.6,
                  ),
                ),
              ],
            ),
          ),
          HugeIcon(
            icon: HugeIcons.strokeRoundedArrowLeft01,
            size: 18,
            color: pal.textMuted,
          ),
        ],
      ),
    );
  }
}
