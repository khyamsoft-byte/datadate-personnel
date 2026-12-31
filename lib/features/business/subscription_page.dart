import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../app/theme/app_palette.dart';
import '../../core/utils/fa_num.dart';
import '../../core/utils/formatters.dart';
import '../cloud/license_service.dart';
import '../cloud/supabase_config_store.dart';
import 'business_models.dart';
import 'business_provider.dart';
import 'subscription_sales.dart';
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
  final _orderName = TextEditingController();
  final _orderPhone = TextEditingController();
  bool _busy = false;
  bool _orderBusy = false;
  bool _orderPrefilled = false;
  String _selectedPlanCode = 'annual_1';

  @override
  void dispose() {
    _keyController.dispose();
    _orderName.dispose();
    _orderPhone.dispose();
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

  AnnualSalesPlan _selectedPlan(BusinessSuiteProvider provider) {
    final plans = AnnualSalesPlan.catalog(provider.annualLicense.annualPrice);
    return plans.firstWhere(
      (plan) => plan.code == _selectedPlanCode,
      orElse: () => plans.first,
    );
  }

  String _orderSummary(BusinessSuiteProvider provider) =>
      _selectedPlan(provider).summary(
        businessName: provider.profile.name,
        customerName: _orderName.text,
        customerPhone: _orderPhone.text,
      );

  Future<void> _createOrder(BusinessSuiteProvider provider) async {
    setState(() => _orderBusy = true);
    try {
      final result = await SubscriptionOrderService.instance.createPendingOrder(
        plan: _selectedPlan(provider),
        customerName: _orderName.text,
        customerPhone: _orderPhone.text,
      );
      if (!mounted) return;
      showBizSnack(context, result.messageFa, error: !result.ok);
      if (result.ok && SubscriptionOrderService.instance.hasPaymentUrl) {
        final opened = await SubscriptionOrderService.instance
            .openPaymentPage();
        if (!opened && mounted) {
          showBizSnack(
            context,
            'سفارش ثبت شد، اما صفحه پرداخت باز نشد؛ از پشتیبانی پیگیری کنید.',
            error: true,
          );
        }
      }
    } finally {
      if (mounted) setState(() => _orderBusy = false);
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
    if (!_orderPrefilled && provider.loaded) {
      _orderPrefilled = true;
      _orderName.text = provider.profile.name;
      _orderPhone.text = provider.profile.phone;
    }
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
                    'اعتبار لایسنس سالانه تمام شده است؛ همهٔ امکانات همچنان باز است و برای ثبت تمدید می‌توانید لایسنس را تمدید کنید.',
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
                const SectionTitle('خرید یا تمدید لایسنس'),
                _salesPlans(context, provider),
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
                BizButton(
                  label: 'فعال‌سازی کلید خریداری‌شده',
                  icon: HugeIcons.strokeRoundedKey01,
                  dark: true,
                  expand: true,
                  onPressed: _busy ? null : () => _activate(provider),
                ),
                const SizedBox(height: 10),
                Text(
                  'تمدید فقط بعد از پرداخت و صدور کلید انجام می‌شود؛ '
                  'دکمه‌ای برای تمدید بدون پرداخت وجود ندارد.',
                  textAlign: TextAlign.center,
                  style: vazir(11.5, pal.textMuted, height: 1.7),
                ),
              ],
            ),
    );
  }

  Widget _salesPlans(BuildContext context, BusinessSuiteProvider provider) {
    final pal = context.pal;
    final plans = AnnualSalesPlan.catalog(provider.annualLicense.annualPrice);
    final selected = _selectedPlan(provider);
    final paymentReady = SubscriptionOrderService.instance.hasPaymentUrl;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'هر سه مدت، همان لایسنس کامل دیتادیت است: همهٔ امکانات و حداکثر دو دستگاه. '
          'تخفیف دوساله و سه‌ساله پیشنهادی است و قبل از فروش نهایی باید تأیید شود.',
          style: vazir(12.5, pal.textSecondary, height: 1.8),
        ),
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (context, constraints) {
            final cards = [
              for (final plan in plans) _salesPlanCard(context, plan),
            ];
            if (constraints.maxWidth < 620) {
              return Column(
                children: [
                  for (var i = 0; i < cards.length; i++) ...[
                    cards[i],
                    if (i != cards.length - 1) const SizedBox(height: 10),
                  ],
                ],
              );
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var i = 0; i < cards.length; i++) ...[
                  Expanded(child: cards[i]),
                  if (i != cards.length - 1) const SizedBox(width: 10),
                ],
              ],
            );
          },
        ),
        const SizedBox(height: 14),
        GlassPanel(
          radius: 22,
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'خلاصه سفارش ${selected.title}',
                style: lalezar(19, pal.textPrimary),
              ),
              const SizedBox(height: 6),
              Text(
                '${Fmt.money(selected.total)} تومان • '
                'معادل سالی ${Fmt.money(selected.perYear)} تومان • '
                'دو دستگاه • همهٔ امکانات',
                style: vazir(12.5, pal.textSecondary, height: 1.8),
              ),
              const SizedBox(height: 12),
              BizTextField(
                controller: _orderName,
                label: 'نام خریدار / کسب‌وکار',
              ),
              BizTextField(
                controller: _orderPhone,
                label: 'شماره موبایل پیگیری',
                keyboardType: TextInputType.phone,
              ),
              Row(
                children: [
                  Expanded(
                    child: BizButton(
                      label: _orderBusy
                          ? 'در حال ثبت…'
                          : paymentReady
                          ? 'ثبت سفارش و پرداخت'
                          : 'ثبت سفارش آنلاین',
                      icon: HugeIcons.strokeRoundedShoppingCart01,
                      expand: true,
                      onPressed: _orderBusy
                          ? null
                          : () => _createOrder(provider),
                    ),
                  ),
                  const SizedBox(width: 10),
                  IconButton(
                    tooltip: 'کپی خلاصه سفارش',
                    onPressed: () async {
                      await Clipboard.setData(
                        ClipboardData(text: _orderSummary(provider)),
                      );
                      if (context.mounted) {
                        showBizSnack(context, 'خلاصه سفارش کپی شد.');
                      }
                    },
                    icon: HugeIcon(
                      icon: HugeIcons.strokeRoundedCopy01,
                      color: pal.textSecondary,
                      size: 21,
                    ),
                  ),
                  IconButton(
                    tooltip: 'ارسال خلاصه سفارش',
                    onPressed: () => Share.share(
                      _orderSummary(provider),
                      subject: 'درخواست خرید لایسنس دیتادیت',
                    ),
                    icon: HugeIcon(
                      icon: HugeIcons.strokeRoundedShare01,
                      color: pal.textSecondary,
                      size: 21,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                paymentReady
                    ? 'بعد از ثبت سفارش، صفحه پرداخت تنظیم‌شده باز می‌شود. '
                          'فعال‌سازی فقط بعد از تأیید پرداخت و صدور کلید است.'
                    : 'درگاه پرداخت هنوز تنظیم نشده است؛ سفارش آنلاین در Supabase '
                          'ثبت می‌شود یا خلاصه را برای پشتیبانی ارسال کنید. '
                          'بدون تأیید پرداخت، لایسنس فعال نمی‌شود.',
                style: vazir(11.5, pal.textMuted, height: 1.7),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _salesPlanCard(BuildContext context, AnnualSalesPlan plan) {
    final pal = context.pal;
    final selected = plan.code == _selectedPlanCode;
    return InkWell(
      onTap: () => setState(() => _selectedPlanCode = plan.code),
      borderRadius: BorderRadius.circular(22),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: selected ? BizColors.black : pal.surface,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: selected ? BizColors.lime : pal.border,
            width: selected ? 1.6 : 1,
          ),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: BizColors.lime.withValues(alpha: .25),
                    blurRadius: 24,
                    offset: const Offset(0, 10),
                  ),
                ]
              : null,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    plan.title,
                    style: lalezar(
                      20,
                      selected ? Colors.white : pal.textPrimary,
                    ),
                  ),
                ),
                if (plan.discountPercent > 0)
                  BizChip(
                    label: '${FaNum.ofInt(plan.discountPercent)}٪ تخفیف',
                    color: BizColors.limeDeep,
                    selected: true,
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              '${Fmt.money(plan.total)} تومان',
              style: vazir(
                15,
                selected ? BizColors.lime : pal.textPrimary,
                weight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'معادل سالی ${Fmt.money(plan.perYear)} تومان',
              style: vazir(
                11.5,
                selected ? Colors.white.withValues(alpha: .72) : pal.textMuted,
              ),
            ),
            if (plan.saving > 0) ...[
              const SizedBox(height: 4),
              Text(
                '${Fmt.money(plan.saving)} تومان صرفه‌جویی',
                style: vazir(
                  11.5,
                  selected ? BizColors.lime : BizColors.limeDeep,
                  weight: FontWeight.w800,
                ),
              ),
            ],
            const SizedBox(height: 10),
            Text(
              'همهٔ امکانات • دو دستگاه',
              style: vazir(
                11.5,
                selected
                    ? Colors.white.withValues(alpha: .78)
                    : pal.textSecondary,
              ),
            ),
          ],
        ),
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
                          : 'همهٔ امکانات باز است؛ لایسنس سالانه برای دو دستگاه ثبت می‌شود.',
                      style: vazir(12.5, Colors.white.withValues(alpha: .75)),
                    ),
                  ],
                ),
              ),
              Image.asset(
                'assets/icons3d/license-diamond.webp',
                width: 92,
                height: 92,
                cacheWidth: 184,
                cacheHeight: 184,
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
                'assets/icons3d/license-ticket.webp',
                width: 74,
                height: 74,
                cacheWidth: 148,
                cacheHeight: 148,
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
                'assets/icons3d/license-key.webp',
                width: 58,
                height: 58,
                cacheWidth: 116,
                cacheHeight: 116,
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
