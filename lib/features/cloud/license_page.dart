import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:hugeicons/hugeicons.dart';

import '../../app/theme/app_palette.dart';
import '../../app/theme/app_tokens.dart';
import '../../core/utils/fa_num.dart';
import '../../core/widgets/app_buttons.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/app_inputs.dart';
import '../../core/widgets/app_page.dart';
import '../../core/widgets/feedback.dart';
import 'license_service.dart';
import 'supabase_config_store.dart';

/// صفحه لایسنس: فعال‌سازی، اطلاعات پلن، هشدار انقضا و تمدید.
/// مسیر پیشنهادی: /license
class LicensePage extends StatefulWidget {
  const LicensePage({super.key});

  @override
  State<LicensePage> createState() => _LicensePageState();
}

class _LicensePageState extends State<LicensePage> {
  final LicenseService _license = LicenseService.instance;
  final SupabaseConfigStore _store = SupabaseConfigStore.instance;
  final _formKey = GlobalKey<FormState>();
  final _keyController = TextEditingController();

  bool _loading = true;
  String? _errorFa;

  @override
  void initState() {
    super.initState();
    _license.addListener(_onChanged);
    _store.addListener(_onChanged);
    _bootstrap();
  }

  @override
  void dispose() {
    _license.removeListener(_onChanged);
    _store.removeListener(_onChanged);
    _keyController.dispose();
    super.dispose();
  }

  void _onChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _bootstrap() async {
    await _store.load();
    await _license.load();
    if (mounted) setState(() => _loading = false);
    // اعتبارسنجی پس‌زمینه اگر مهلت آفلاین گذشته باشد.
    if (_license.needsRevalidation && _store.hasConfig) {
      final result = await _license.revalidate();
      if (mounted && !result.ok) setState(() => _errorFa = result.messageFa);
    }
  }

  Future<void> _activate() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _errorFa = null);
    final result = await _license.activate(_keyController.text);
    if (!mounted) return;
    if (result.ok) {
      _keyController.clear();
      AppToast.show(context, result.messageFa);
    } else {
      setState(() => _errorFa = result.messageFa);
    }
  }

  Future<void> _revalidate() async {
    setState(() => _errorFa = null);
    final result = await _license.revalidate();
    if (!mounted) return;
    if (result.ok) {
      AppToast.show(context, result.messageFa);
    } else {
      setState(() => _errorFa = result.messageFa);
    }
  }

  Future<void> _remove() async {
    final ok = await showConfirmDialog(
      context,
      title: 'حذف لایسنس از این دستگاه؟',
      message:
          'ثبت لایسنس از این دستگاه حذف می‌شود؛ همهٔ امکانات همچنان باز می‌ماند. برای آزادشدن ظرفیت دستگاه در سرور، با پشتیبانی هماهنگ کنید.',
      confirmLabel: 'حذف لایسنس',
    );
    if (!ok || !mounted) return;
    await _license.clearLocal();
    if (mounted) AppToast.show(context, 'لایسنس از این دستگاه حذف شد.');
  }

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    return PageScaffold(
      title: 'لایسنس و اشتراک',
      subtitle: 'لایسنس سالانه، دو دستگاه؛ همهٔ امکانات باز است',
      icon: HugeIcons.strokeRoundedKey01,
      showBackButton: true,
      showGlobalSearch: false,
      child: _loading
          ? const CloudSkeleton(rows: 3)
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                CloudEntrance(
                  index: 0,
                  child: CloudOfflineBanner(store: _store),
                ),
                const SizedBox(height: 16),
                if (_license.hasLicense) ...[
                  CloudEntrance(index: 1, child: _licenseCard(pal)),
                  const SizedBox(height: 16),
                  CloudEntrance(index: 2, child: _featuresCard(pal)),
                  const SizedBox(height: 16),
                  CloudEntrance(index: 3, child: _renewalCard(pal)),
                ] else
                  CloudEntrance(index: 1, child: _activationCard(pal)),
                if (_errorFa != null) ...[
                  const SizedBox(height: 16),
                  CloudErrorView(
                    message: _errorFa!,
                    onRetry: _license.hasLicense ? _revalidate : _activate,
                  ),
                ],
              ],
            ),
    );
  }

  Widget _activationCard(AppPalette pal) {
    return AppCard(
      padding: const EdgeInsets.all(20),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Image.asset(
                'assets/icons3d/license-key.webp',
                width: 110,
                height: 110,
                cacheWidth: 220,
                cacheHeight: 220,
                errorBuilder: (_, __, ___) => HugeIcon(
                  icon: HugeIcons.strokeRoundedKey01,
                  size: 72,
                  color: pal.primary,
                ),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              'فعال‌سازی لایسنس',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'Lalezar',
                fontSize: 24,
                color: pal.textPrimary,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'همهٔ امکانات بدون لایسنس باز است؛ کلید خریداری‌شده را برای ثبت لایسنس سالانه روی این دستگاه وارد کنید.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12.5,
                color: pal.textSecondary,
                height: 1.8,
              ),
            ),
            const SizedBox(height: 18),
            Directionality(
              textDirection: TextDirection.ltr,
              child: AppTextField(
                controller: _keyController,
                label: 'کلید لایسنس',
                hint: 'DT-XXXXXXXXXXXXXXXX',
                icon: HugeIcons.strokeRoundedKey01,
                validator: (v) => LicenseService.validateKeyInput(v ?? ''),
                textInputAction: TextInputAction.done,
                onFieldSubmitted: (_) => _activate(),
              ),
            ),
            if (!_store.hasConfig) ...[
              const SizedBox(height: 14),
              CloudErrorView(
                message: 'برای بررسی لایسنس، ابتدا اتصال ابری را تنظیم کنید.',
                onRetry: () => context.push('/cloud-settings'),
              ),
            ],
            const SizedBox(height: 18),
            CloudPressable(
              onTap: _license.busy ? null : _activate,
              child: SolidButton(
                label: 'فعال‌سازی روی این دستگاه',
                icon: HugeIcons.strokeRoundedCheckmarkBadge01,
                loading: _license.busy,
                onPressed: _license.busy ? null : _activate,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              'لایسنس روی همین دستگاه ثبت می‌شود و تا ۷ روز بدون اینترنت هم معتبر می‌ماند.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 11.5,
                color: pal.textMuted,
                height: 1.7,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _licenseCard(AppPalette pal) {
    final state = _license.state!;
    final days = state.daysRemaining;
    final (statusLabel, statusColor) = switch (state.status) {
      'ok' when state.isExpired => ('منقضی شده', pal.danger),
      'ok' => ('فعال', pal.success),
      'expired' => ('منقضی شده', pal.danger),
      'inactive' => ('غیرفعال', pal.danger),
      'device_limit' => ('سقف دستگاه پر است', pal.warning),
      _ => ('نامعتبر', pal.danger),
    };

    return Container(
      decoration: BoxDecoration(
        gradient: pal.heroFill,
        borderRadius: BorderRadius.circular(AppRadius.xl),
        boxShadow: [
          BoxShadow(
            color: pal.primary.withValues(alpha: 0.25),
            blurRadius: 28,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Image.asset(
                'assets/icons3d/license-key.webp',
                width: 72,
                height: 72,
                cacheWidth: 144,
                cacheHeight: 144,
                errorBuilder: (_, __, ___) => HugeIcon(
                  icon: HugeIcons.strokeRoundedKey01,
                  size: 52,
                  color: pal.primaryBright,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'لایسنس سالانه',
                      style: const TextStyle(
                        fontFamily: 'Lalezar',
                        fontSize: 26,
                        color: Colors.white,
                      ),
                    ),
                    Directionality(
                      textDirection: TextDirection.ltr,
                      child: Text(
                        _license.maskedKey,
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.white.withValues(alpha: 0.75),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.22),
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                  border: Border.all(color: statusColor.withValues(alpha: 0.6)),
                ),
                child: Text(
                  statusLabel,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              _heroStat(
                pal,
                HugeIcons.strokeRoundedCalendar03,
                state.expiresAt == null
                    ? 'بدون انقضا'
                    : days != null && days < 0
                    ? 'منقضی شده'
                    : '${FaNum.ofInt(days ?? 0)} روز مانده',
                'اعتبار لایسنس',
              ),
              _heroStat(
                pal,
                HugeIcons.strokeRoundedSmartPhone01,
                '${FaNum.ofInt(state.deviceCount)} از ${FaNum.ofInt(state.maxDevices)}',
                'دستگاه فعال',
              ),
              _heroStat(
                pal,
                HugeIcons.strokeRoundedUserGroup,
                'نامحدود',
                'پرسنل',
              ),
            ],
          ),
          if (state.expiryWarning || state.isExpired) ...[
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: pal.warning.withValues(alpha: 0.18),
                borderRadius: BorderRadius.circular(AppRadius.md),
                border: Border.all(color: pal.warning.withValues(alpha: 0.55)),
              ),
              child: Row(
                children: [
                  HugeIcon(
                    icon: HugeIcons.strokeRoundedAlert01,
                    size: 20,
                    color: pal.warning,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      state.isExpired
                          ? 'اعتبار لایسنس تمام شده است؛ همهٔ امکانات همچنان باز است و برای ثبت اعتبار جدید می‌توانید آن را تمدید کنید.'
                          : 'اعتبار لایسنس رو به پایان است (${FaNum.ofInt(days ?? 0)} روز مانده)؛ پیش از انقضا تمدید کنید.',
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: Colors.white,
                        height: 1.7,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (_license.needsRevalidation) ...[
            const SizedBox(height: 12),
            Text(
              'مهلت آفلاین ثبت لایسنس تمام شده است؛ همهٔ امکانات باز است و برای به‌روزرسانی وضعیت، یک‌بار آنلاین اعتبارسنجی کنید.',
              style: TextStyle(
                fontSize: 12,
                color: Colors.white.withValues(alpha: 0.85),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _heroStat(
    AppPalette pal,
    List<List<dynamic>> icon,
    String value,
    String label,
  ) {
    return Expanded(
      child: Column(
        children: [
          HugeIcon(icon: icon, size: 20, color: pal.primaryBright),
          const SizedBox(height: 6),
          Text(
            value,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w800,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              color: Colors.white.withValues(alpha: 0.7),
            ),
          ),
        ],
      ),
    );
  }

  Widget _featuresCard(AppPalette pal) {
    final items = <(List<List<dynamic>>, String, String, bool)>[
      (
        HugeIcons.strokeRoundedSparkles,
        'دستیار هوشمند (AI)',
        'پیشنهاد و تولید محتوای هوشمند',
        _license.canUseAi,
      ),
      (
        HugeIcons.strokeRoundedChartLineData01,
        'گزارش‌ها',
        'تحلیل عملکرد پرسنل و فروش',
        _license.canUseReports,
      ),
      (
        HugeIcons.strokeRoundedStore01,
        'چندشعبه‌ای',
        'مدیریت چند مجموعه در یک حساب',
        _license.canUseMultiBranch,
      ),
      (
        HugeIcons.strokeRoundedCloudUpload,
        'همگام‌سازی ابری',
        'دسترسی به داده‌ها از همه دستگاه‌ها',
        _license.canUseCloudSync,
      ),
    ];
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'همهٔ امکانات باز است',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: pal.textPrimary,
            ),
          ),
          const SizedBox(height: 12),
          for (final (icon, title, subtitle, enabled) in items) ...[
            Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: enabled ? pal.purpleSoft : pal.surfaceAlt,
                    borderRadius: BorderRadius.circular(AppRadius.md),
                  ),
                  child: Center(
                    child: HugeIcon(
                      icon: icon,
                      size: 20,
                      color: enabled ? pal.primaryDeep : pal.textMuted,
                    ),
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
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: enabled ? pal.textPrimary : pal.textMuted,
                        ),
                      ),
                      Text(
                        subtitle,
                        style: TextStyle(fontSize: 11.5, color: pal.textMuted),
                      ),
                    ],
                  ),
                ),
                HugeIcon(
                  icon: enabled
                      ? HugeIcons.strokeRoundedCheckmarkCircle02
                      : HugeIcons.strokeRoundedLock,
                  size: 20,
                  color: enabled ? pal.success : pal.textMuted,
                ),
              ],
            ),
            const SizedBox(height: 12),
          ],
          Text(
            'هیچ امکانی به لایسنس یا دورهٔ آزمایشی وابسته نیست.',
            style: TextStyle(fontSize: 11.5, color: pal.textMuted),
          ),
        ],
      ),
    );
  }

  Widget _renewalCard(AppPalette pal) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Image.asset(
                'assets/icons3d/license-ticket.webp',
                width: 56,
                height: 56,
                cacheWidth: 112,
                cacheHeight: 112,
                errorBuilder: (_, __, ___) => HugeIcon(
                  icon: HugeIcons.strokeRoundedRepeat,
                  size: 40,
                  color: pal.primary,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'تمدید لایسنس سالانه',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: pal.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'پس از تمدید، «اعتبارسنجی دوباره» را بزنید تا اعتبار جدید اعمال شود.',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: pal.textMuted,
                        height: 1.7,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          CloudPressable(
            onTap: _license.busy ? null : _revalidate,
            child: SolidButton(
              label: 'اعتبارسنجی دوباره لایسنس',
              icon: HugeIcons.strokeRoundedRefresh,
              loading: _license.busy,
              onPressed: _license.busy ? null : _revalidate,
            ),
          ),
          const SizedBox(height: 10),
          SolidButton(
            label: 'حذف لایسنس از این دستگاه',
            icon: HugeIcons.strokeRoundedDelete02,
            outlined: true,
            onPressed: _license.busy ? null : _remove,
          ),
        ],
      ),
    );
  }
}
