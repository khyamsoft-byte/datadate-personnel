import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:provider/provider.dart';

import '../../app/theme/app_palette.dart';
import '../../core/utils/fa_num.dart';
import '../../core/utils/formatters.dart';
import '../cloud/license_service.dart';
import '../cloud/supabase_config_store.dart';
import 'business_models.dart';
import 'business_provider.dart';
import 'widgets.dart';

/// مرحلهٔ ۷: تنها طرح فروش — یک لایسنس سالانه، همهٔ امکانات، دو دستگاه.
/// بدون پلن ماهانه، اعتبار/توکن یا سقف رکورد.
class SubscriptionPage extends StatefulWidget {
  const SubscriptionPage({super.key});
  @override
  State<SubscriptionPage> createState() => _SubscriptionPageState();
}

class _SubscriptionPageState extends State<SubscriptionPage> {
  final _keyController = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _keyController.dispose();
    super.dispose();
  }

  Future<LicenseDevice> _currentDevice() async {
    final svc = LicenseService.instance;
    final fp = await svc.deviceFingerprint();
    return LicenseDevice(
      id: fp,
      name: 'همین گوشی',
      platform: svc.platformName,
      connectedAt: DateTime.now(),
      isCurrent: true,
    );
  }

  Future<void> _activate(BusinessSuiteProvider provider) async {
    final key = _keyController.text.trim();
    final err = LicenseService.validateKeyInput(key);
    if (err != null) {
      showBizSnack(context, err, error: true);
      return;
    }
    setState(() => _busy = true);
    try {
      final device = await _currentDevice();
      DateTime? expires;
      // اگر Supabase پیکربندی شده باشد، اعتبارسنجی واقعی با RPC انجام می‌شود؛
      // در حالت محلی، فعال‌سازی روی همین دستگاه ذخیره می‌شود.
      final store = SupabaseConfigStore.instance;
      await store.load();
      if (store.hasConfig) {
        final result = await LicenseService.instance.activate(key);
        if (!result.ok) {
          if (mounted) showBizSnack(context, result.messageFa, error: true);
          return;
        }
        expires = result.state?.expiresAt;
        if ((result.state?.deviceCount ?? 0) > AnnualLicense.maxDevices) {
          if (mounted) {
            showBizSnack(
              context,
              'این لایسنس روی دو دستگاه فعال است؛ دستگاه سوم قابل اتصال نیست.',
              error: true,
            );
          }
          return;
        }
      }
      final blocked = await provider.activateAnnualLicense(
        key: key,
        currentDevice: device,
        expiresAt: expires,
      );
      if (!mounted) return;
      if (blocked != null) {
        showBizSnack(context, blocked, error: true);
      } else {
        _keyController.clear();
        showBizSnack(context, 'لایسنس سالانه روی این دستگاه فعال شد.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _editPrice(BusinessSuiteProvider provider) async {
    final controller = TextEditingController(
      text: '${provider.annualLicense.annualPrice}',
    );
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          'قیمت سالانه (تومان)',
          style: lalezar(19, ctx.pal.textPrimary),
        ),
        content: BizTextField(
          controller: controller,
          label: 'قیمت یک سال',
          keyboardType: TextInputType.number,
          suffix: 'تومان',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('انصراف'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('ذخیره'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await provider.setAnnualPrice(parseAmount(controller.text).round());
      if (mounted) showBizSnack(context, 'قیمت سالانه به‌روز شد.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final provider = context.watch<BusinessSuiteProvider>();
    final lic = provider.annualLicense;
    return BizScaffold(
      title: 'لایسنس سالانه',
      body: !provider.loaded
          ? const BizSkeletonList(count: 3)
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 36),
              children: [
                _hero(context, provider, lic),
                const SizedBox(height: 14),
                if (lic.isExpired)
                  _banner(
                    pal,
                    'اعتبار لایسنس سالانه تمام شده است؛ برای ادامه همهٔ امکانات، تمدید کنید.',
                    pal.danger,
                  )
                else if (lic.renewalDue)
                  _banner(
                    pal,
                    '${FaNum.ofInt(lic.daysLeft)} روز تا پایان لایسنس مانده؛ یادآوری تمدید از ۳۰ روز قبل فعال است.',
                    pal.warning,
                  ),
                const SectionTitle('دستگاه‌های متصل (حداکثر دو دستگاه)'),
                _deviceCard(context, provider, 0),
                const SizedBox(height: 14), // فاصلهٔ بین دو باکس دستگاه
                _deviceCard(context, provider, 1),
                const SizedBox(height: 14),
                _ticketCard(context, provider, lic),
                const SectionTitle('همهٔ امکانات، بدون سقف پیچیده'),
                GlassPanel(
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final f in const [
                        'پرسنل و حقوق',
                        'فاکتور و پیش‌فاکتور',
                        'انبارداری',
                        'پروژه و سود',
                        'چک‌ها',
                        'هوش مصنوعی',
                        'بکاپ درایو',
                        'گزارش‌ها',
                        'حضور و غیاب',
                      ])
                        BizChip(
                          label: f,
                          color: BizColors.limeDeep,
                          icon: HugeIcons.strokeRoundedTick02,
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    Expanded(
                      flex: 3,
                      child: BizButton(
                        label: lic.isActive
                            ? 'تمدید یک‌ساله'
                            : 'خرید لایسنس سالانه',
                        icon: HugeIcons.strokeRoundedRepeat,
                        expand: true,
                        onPressed: () async {
                          await provider.renewAnnualLicense();
                          if (context.mounted) {
                            showBizSnack(context, 'لایسنس یک سال تمدید شد.');
                          }
                        },
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      flex: 2,
                      child: BizButton(
                        label: 'فعال‌سازی کلید',
                        icon: HugeIcons.strokeRoundedKey01,
                        dark: true,
                        expand: true,
                        onPressed: _busy ? null : () => _activate(provider),
                      ),
                    ),
                  ],
                ),
              ],
            ),
    );
  }

  Widget _hero(
    BuildContext context,
    BusinessSuiteProvider provider,
    AnnualLicense lic,
  ) {
    return BlackGlassContainer(
      radius: 26,
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'اشتراک یک‌سالهٔ دیتادیت',
                      style: vazir(13, Colors.white.withValues(alpha: .7)),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Flexible(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              Fmt.money(lic.annualPrice),
                              style: lalezar(34, Colors.white),
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          '/ سال',
                          style: vazir(
                            13,
                            BizColors.lime,
                            weight: FontWeight.w800,
                          ),
                        ),
                        IconButton(
                          tooltip: 'ویرایش قیمت سالانه',
                          onPressed: () => _editPrice(provider),
                          icon: const HugeIcon(
                            icon: HugeIcons.strokeRoundedEdit02,
                            color: BizColors.lime,
                            size: 18,
                          ),
                        ),
                      ],
                    ),
                    Text(
                      lic.isActive
                          ? 'لایسنس فعال است؛ همهٔ امکانات باز است.'
                          : 'یک لایسنس، دو دستگاه، همهٔ امکانات.',
                      style: vazir(12.5, Colors.white.withValues(alpha: .75)),
                    ),
                  ],
                ),
              ),
              Image.asset(
                'assets/icons3d/license-diamond.png',
                width: 92,
                height: 92,
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              _glassStat(
                'روز باقی‌مانده',
                lic.expiresAt == null
                    ? '—'
                    : '${FaNum.ofInt(lic.daysLeft)} روز',
                lic.expiresAt == null
                    ? 'فعال نشده'
                    : 'تا ${Fmt.jalaliDate(lic.expiresAt!)}',
              ),
              const SizedBox(width: 10),
              _glassStat(
                'دستگاه متصل',
                '${FaNum.ofInt(lic.devices.length)} از ۲',
                'گوشی',
              ),
              const SizedBox(width: 10),
              _glassStat('مهلت آفلاین', '۷ روز', 'بدون اینترنت'),
            ],
          ),
          const SizedBox(height: 16),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
              value: lic.isActive ? lic.yearProgress : 0,
              minHeight: 8,
              backgroundColor: Colors.white.withValues(alpha: .14),
              valueColor: const AlwaysStoppedAnimation(BizColors.lime),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            lic.activatedAt == null
                ? 'هنوز فعال نشده است.'
                : '${FaNum.ofInt(lic.daysUsed)} روز از اشتراک سالانه استفاده شده',
            style: vazir(12, Colors.white.withValues(alpha: .7)),
          ),
        ],
      ),
    );
  }

  Widget _glassStat(String label, String value, String sub) {
    return Expanded(
      child: GlassPanel(
        dark: true,
        radius: 18,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
        child: Column(
          children: [
            Text(
              label,
              style: vazir(11, Colors.white.withValues(alpha: .65)),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 4),
            Text(
              value,
              style: lalezar(19, BizColors.lime),
              textAlign: TextAlign.center,
            ),
            Text(
              sub,
              style: vazir(10.5, Colors.white.withValues(alpha: .6)),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  Widget _banner(AppPalette pal, String text, Color color) {
    return Container(
      margin: const EdgeInsets.only(bottom: 4),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .14),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: color.withValues(alpha: .45)),
      ),
      child: Row(
        children: [
          HugeIcon(
            icon: HugeIcons.strokeRoundedNotification01,
            color: color,
            size: 20,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(text, style: vazir(12.5, pal.textPrimary, height: 1.7)),
          ),
        ],
      ),
    );
  }

  Widget _deviceCard(
    BuildContext context,
    BusinessSuiteProvider provider,
    int index,
  ) {
    final pal = context.pal;
    final devices = provider.annualLicense.devices;
    final device = index < devices.length ? devices[index] : null;
    return GlassPanel(
      radius: 22,
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: BizColors.lime.withValues(alpha: .22),
              borderRadius: BorderRadius.circular(16),
            ),
            child: HugeIcon(
              icon: HugeIcons.strokeRoundedSmartPhone01,
              color: device == null ? pal.textMuted : BizColors.limeDeep,
              size: 26,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  device == null
                      ? 'دستگاه ${FaNum.ofInt(index + 1)} — خالی'
                      : 'دستگاه ${FaNum.ofInt(index + 1)}',
                  style: vazir(14, pal.textPrimary, weight: FontWeight.w800),
                ),
                const SizedBox(height: 3),
                Text(
                  device == null
                      ? 'با همان کلید روی گوشی دوم فعال کنید.'
                      : 'ورود ${Fmt.jalaliDate(device.connectedAt)}${device.platform.isEmpty ? '' : ' • ${device.platform}'}',
                  style: vazir(12, pal.textMuted),
                ),
              ],
            ),
          ),
          if (device != null) ...[
            if (device.isCurrent)
              const BizChip(
                label: 'همین گوشی',
                color: BizColors.limeDeep,
                selected: true,
              )
            else
              BizChip(label: 'متصل', color: BizColors.limeDeep),
            IconButton(
              tooltip: device.isCurrent
                  ? 'قطع این دستگاه'
                  : 'قطع / انتقال دستگاه',
              onPressed: () async {
                await provider.disconnectLicenseDevice(device.id);
                if (context.mounted) {
                  showBizSnack(
                    context,
                    'دستگاه قطع شد؛ حالا می‌توانید دستگاه دیگری وصل کنید.',
                  );
                }
              },
              icon: HugeIcon(
                icon: HugeIcons.strokeRoundedLinkSquare02,
                color: pal.danger,
                size: 20,
              ),
            ),
          ] else
            BizChip(label: 'جای خالی', color: pal.textMuted),
        ],
      ),
    );
  }

  Widget _ticketCard(
    BuildContext context,
    BusinessSuiteProvider provider,
    AnnualLicense lic,
  ) {
    final pal = context.pal;
    return GlassPanel(
      radius: 22,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Image.asset(
                'assets/icons3d/license-ticket.png',
                width: 74,
                height: 74,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'کلید لایسنس سالانه',
                      style: lalezar(19, pal.textPrimary),
                    ),
                    Text(
                      lic.keyMasked.isEmpty
                          ? 'هنوز کلیدی فعال نشده است.'
                          : lic.keyMasked,
                      style: vazir(12.5, pal.textMuted),
                      textDirection: TextDirection.ltr,
                    ),
                  ],
                ),
              ),
              Image.asset(
                'assets/icons3d/license-key.png',
                width: 58,
                height: 58,
              ),
            ],
          ),
          const SizedBox(height: 12),
          Directionality(
            textDirection: TextDirection.ltr,
            child: BizTextField(
              controller: _keyController,
              label: 'کلید لایسنس',
              hint: 'DD-XXXX-XXXX-XXXX',
            ),
          ),
          Row(
            children: [
              Expanded(
                child: BizButton(
                  label: _busy ? 'در حال بررسی…' : 'فعال‌سازی روی این دستگاه',
                  icon: HugeIcons.strokeRoundedCheckmarkBadge01,
                  expand: true,
                  onPressed: _busy ? null : () => _activate(provider),
                ),
              ),
              if (lic.keyMasked.isNotEmpty) ...[
                const SizedBox(width: 10),
                IconButton(
                  tooltip: 'کپی کلید ماسک‌شده',
                  onPressed: () async {
                    await Clipboard.setData(ClipboardData(text: lic.keyMasked));
                    if (context.mounted) showBizSnack(context, 'کلید کپی شد.');
                  },
                  icon: HugeIcon(
                    icon: HugeIcons.strokeRoundedCopy01,
                    color: pal.textSecondary,
                    size: 20,
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'لایسنس روی حداکثر دو دستگاه فعال می‌شود و تا ۷ روز بدون اینترنت معتبر می‌ماند. ۳۰ روز قبل از پایان سال یادآوری تمدید می‌فرستیم.',
            style: vazir(11.5, pal.textMuted, height: 1.7),
          ),
        ],
      ),
    );
  }
}
