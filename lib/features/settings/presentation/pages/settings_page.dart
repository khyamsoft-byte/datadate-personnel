import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:provider/provider.dart';

import '../../../../app/theme/app_palette.dart';
import '../../../../core/utils/fa_num.dart';
import '../../../../core/utils/jalali.dart';
import '../../../../core/widgets/app_buttons.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_page.dart';
import '../../../../core/widgets/badges.dart';
import '../../../business/ai_settings_card.dart';
import '../../../cloud/update_service.dart';
import '../../../onboarding/help_center_page.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../business/business_models.dart';
import '../../../business/business_provider.dart';
import '../../../business/image_picker_helper.dart';
import '../../../business/image_processing.dart';
import '../../../business/settings_models.dart';
import '../../../business/widgets.dart';
import '../../../dashboard/market_prices.dart';
import '../providers/settings_provider.dart';

/// مرکز تنظیمات (مرحلهٔ ۶): تب‌های اشتراک / عمومی / تنظیمات فاکتور /
/// تگ رنگی مطابق کانسپت؛ مشکی و لیمویی، گلس لیکوئید، راست‌چین فارسی.
/// همهٔ مقادیر در [BusinessSuiteProvider] ماندگار می‌شوند و روی فرم‌ها،
/// لیست‌ها و PDF فاکتور اثر واقعی دارند.
class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key, this.initialTab});

  /// تب آغازین از مسیر: subscription | general | invoice | tags
  final String? initialTab;

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

enum _SettingsTab { subscription, general, invoice, tags }

class _SettingsPageState extends State<SettingsPage> {
  late _SettingsTab _tab = switch (widget.initialTab) {
    'subscription' => _SettingsTab.subscription,
    'invoice' => _SettingsTab.invoice,
    'tags' => _SettingsTab.tags,
    _ => _SettingsTab.general,
  };

  /// زیرتب تنظیمات فاکتور: چاپ / تسویه / قالب / مالی / سفارشی
  int _invoiceSub = 0;

  /// زیرتب تگ رنگی: فاکتور / مشتری / پیگیری
  int _tagSub = 0;

  // کنترلرهای فیلدهای متنی/عددی (ذخیره با دکمهٔ ذخیرهٔ هر بخش)
  final _settlementDays = TextEditingController();
  final _reminder = TextEditingController();
  final _taxPercent = TextEditingController();
  final _headerTitle = TextEditingController();
  final _footerTitle = TextEditingController();
  final _paymentLine1 = TextEditingController();
  final _paymentLine2 = TextEditingController();
  final _sellerAddress = TextEditingController();

  /// کنترلر برچسب سفارشی هر تگ؛ کلید: «invoice:urgent» و مانند آن.
  final Map<String, TextEditingController> _tagControllers = {};
  bool _fieldsInit = false;

  @override
  void dispose() {
    for (final c in [
      _settlementDays,
      _reminder,
      _taxPercent,
      _headerTitle,
      _footerTitle,
      _paymentLine1,
      _paymentLine2,
      _sellerAddress,
      ..._tagControllers.values,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  /// پر کردن فیلدها از تنظیمات ذخیره‌شده، یک بار بعد از بارگذاری پروایدر.
  void _initFields(BusinessSuiteProvider provider) {
    if (_fieldsInit || !provider.loaded) return;
    _fieldsInit = true;
    final inv = provider.invoiceSettings;
    _settlementDays.text = '${inv.defaultSettlementDays}';
    _reminder.text = inv.reminderMessage;
    _taxPercent.text = amountText(inv.defaultTaxPercent);
    _headerTitle.text = inv.headerTitle;
    _footerTitle.text = inv.footerTitle;
    _paymentLine1.text = inv.paymentInfoLine1;
    _paymentLine2.text = inv.paymentInfoLine2;
    _sellerAddress.text = inv.sellerAddress;
    final tags = provider.appSettings.tags;
    for (final t in InvoiceTag.values) {
      if (t == InvoiceTag.none) continue;
      _tagControllers['invoice:${t.name}'] = TextEditingController(
        text: tags.invoice[t.name] ?? '',
      );
    }
    for (final t in CustomerTag.values) {
      _tagControllers['customer:${t.name}'] = TextEditingController(
        text: tags.customer[t.name] ?? '',
      );
    }
    for (final t in FollowUpTag.values) {
      _tagControllers['followUp:${t.name}'] = TextEditingController(
        text: tags.followUp[t.name] ?? '',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<BusinessSuiteProvider>();
    _initFields(provider);

    return PageScaffold(
      showGlobalSearch: false,
      title: 'تنظیمات',
      subtitle: 'همه‌چیز از یک جا، به سلیقه‌ی تو',
      icon: HugeIcons.strokeRoundedSettings01,
      actions: [
        SoftButton(
          label: 'مرکز آموزش',
          icon: HugeIcons.strokeRoundedHelpCircle,
          onTap: () => context.push('/help'),
        ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _mainTabBar(),
          const SizedBox(height: 16),
          if (!provider.loaded)
            const SizedBox(height: 420, child: BizSkeletonList(count: 3))
          else if (provider.loadError)
            BizErrorRetry(
              title: 'تنظیمات بارگذاری نشد',
              message:
                  'خواندن داده‌های ذخیره‌شده انجام نشد. دوباره تلاش کنید؛ '
                  'اگر مشکل ماند، از بخش پشتیبان‌گیری بازیابی کنید.',
              onRetry: provider.load,
            )
          else
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 220),
              child: KeyedSubtree(
                key: ValueKey(_tab),
                child: switch (_tab) {
                  _SettingsTab.subscription => _subscriptionTab(provider),
                  _SettingsTab.general => _generalTab(provider),
                  _SettingsTab.invoice => _invoiceTab(provider),
                  _SettingsTab.tags => _tagsTab(provider),
                },
              ),
            ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------- نوار تب اصلی
  Widget _mainTabBar() {
    final pal = context.pal;
    const tabs = [
      (_SettingsTab.subscription, 'اشتراک'),
      (_SettingsTab.general, 'عمومی'),
      (_SettingsTab.invoice, 'تنظیمات فاکتور'),
      (_SettingsTab.tags, 'تگ رنگی'),
    ];
    return Container(
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: BizColors.blackGlass,
        borderRadius: BorderRadius.circular(99),
        border: Border.all(color: Colors.white.withValues(alpha: .14)),
        boxShadow: [
          BoxShadow(
            color: BizColors.black.withValues(alpha: .18),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        children: [
          for (final (tab, label) in tabs)
            Expanded(
              child: InkWell(
                onTap: () => setState(() => _tab = tab),
                borderRadius: BorderRadius.circular(99),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  padding: const EdgeInsets.symmetric(vertical: 11),
                  decoration: BoxDecoration(
                    color: _tab == tab ? BizColors.lime : Colors.transparent,
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      label,
                      style: vazir(
                        13.5,
                        _tab == tab
                            ? (pal.isDark ? Colors.white : BizColors.onLime)
                            : Colors.white.withValues(alpha: .85),
                        weight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  /// چیپ‌های زیرتب (روشن: انتخاب‌شده مشکی با متن لایم؛ شب: لیمویی با متن سفید).
  Widget _subTabChips(
    List<String> labels,
    int current,
    ValueChanged<int> onPick,
  ) {
    final pal = context.pal;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (var i = 0; i < labels.length; i++) ...[
            if (i > 0) const SizedBox(width: 8),
            InkWell(
              onTap: () => onPick(i),
              borderRadius: BorderRadius.circular(99),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                padding: const EdgeInsets.symmetric(
                  horizontal: 15,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: current == i
                      ? (pal.isDark ? BizColors.lime : BizColors.blackGlass)
                      : pal.surface,
                  borderRadius: BorderRadius.circular(99),
                  border: Border.all(
                    color: current == i
                        ? (pal.isDark ? BizColors.lime : BizColors.blackGlass)
                        : pal.border,
                  ),
                ),
                child: Text(
                  labels[i],
                  style: vazir(
                    13,
                    current == i
                        ? (pal.isDark ? Colors.white : BizColors.lime)
                        : pal.textSecondary,
                    weight: FontWeight.w800,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// سربرگ بخش به سبک کانسپت: عنوان راست، یادداشت کوچک چپ.
  Widget _sectionHeader(String title, {String? sideNote}) {
    final pal = context.pal;
    return Padding(
      padding: const EdgeInsets.only(top: 20, bottom: 10),
      child: Row(
        children: [
          Expanded(child: Text(title, style: lalezar(19, pal.textPrimary))),
          if (sideNote != null)
            Flexible(
              child: Text(
                sideNote,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: vazir(12, BizColors.limeDeep, weight: FontWeight.w700),
              ),
            ),
        ],
      ),
    );
  }

  Widget _iconTile(List<List<dynamic>> icon, {bool lime = false}) {
    return Container(
      width: 46,
      height: 46,
      decoration: BoxDecoration(
        color: lime ? BizColors.lime : BizColors.black,
        borderRadius: BorderRadius.circular(15),
      ),
      alignment: Alignment.center,
      child: HugeIcon(
        icon: icon,
        size: 22,
        color: lime ? BizColors.onLime : BizColors.lime,
      ),
    );
  }

  // ---------------------------------------------------------- تب اشتراک
  Widget _subscriptionTab(BusinessSuiteProvider provider) {
    final pal = context.pal;
    final settings = context.watch<SettingsProvider>();
    final business = settings.settings;
    final lic = provider.annualLicense;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppCard(
          gradient: LinearGradient(
            colors: [pal.primary.withValues(alpha: .22), pal.surface],
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
          ),
          child: Row(
            children: [
              AvatarBadge(
                name: settings.ownerName,
                size: 52,
                color: pal.primaryBright,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      business?.name ?? 'مجموعه',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: pal.textPrimary,
                      ),
                    ),
                    Text(
                      '${settings.ownerName} • ${settings.ownerRole}',
                      style: TextStyle(fontSize: 11, color: pal.textMuted),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        HugeIcon(
                          icon: HugeIcons.strokeRoundedCheckmarkBadge01,
                          size: 12,
                          color: pal.success,
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            'پنل پیامک: ${settings.smsProvider.status.label}',
                            style: TextStyle(fontSize: 10, color: pal.success),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  CountPill(
                    value: settings.totalUnread,
                    icon: HugeIcons.strokeRoundedNotification01,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'نسخه ۱٫۰٫۰',
                    style: TextStyle(fontSize: 9.5, color: pal.textMuted),
                  ),
                ],
              ),
            ],
          ),
        ),
        _sectionHeader('لایسنس سالانه', sideNote: 'مدیریت در صفحهٔ لایسنس'),
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: BizColors.blackGlass,
            borderRadius: BorderRadius.circular(26),
            border: Border.all(color: Colors.white.withValues(alpha: .14)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Image.asset(
                    'assets/icons3d/license-diamond.webp',
                    width: 52,
                    height: 52,
                    cacheWidth: 104,
                    cacheHeight: 104,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('لایسنس سالانه', style: lalezar(20, Colors.white)),
                        Text(
                          lic.isActive
                              ? '${FaNum.ofInt(lic.daysLeft)} روز مانده • ${FaNum.ofInt(lic.devices.length)} از ۲ دستگاه'
                              : 'یک لایسنس، دو دستگاه، همهٔ امکانات — ${provider.generalSettings.formatMoney(lic.annualPrice)} در سال',
                          style: vazir(
                            12.5,
                            Colors.white.withValues(alpha: .7),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              for (final feature in const [
                'همهٔ امکانات باز است',
                'حداکثر دو دستگاه',
                'مهلت آفلاین ۷ روزه',
              ])
                Padding(
                  padding: const EdgeInsets.only(bottom: 7),
                  child: Row(
                    children: [
                      const HugeIcon(
                        icon: HugeIcons.strokeRoundedTick02,
                        size: 16,
                        color: BizColors.lime,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          feature,
                          style: vazir(13, Colors.white.withValues(alpha: .88)),
                        ),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 10),
              BizButton(
                label: 'مشاهدهٔ لایسنس سالانه',
                icon: HugeIcons.strokeRoundedCrown,
                expand: true,
                onPressed: () => context.push('/subscription'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        BizCard(
          onTap: () => context.push('/license'),
          child: Row(
            children: [
              _iconTile(HugeIcons.strokeRoundedKey01),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'فعال‌سازی لایسنس',
                      style: vazir(
                        14.5,
                        pal.textPrimary,
                        weight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      'کد لایسنس و اتصال دستگاه',
                      style: vazir(12, pal.textSecondary),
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
        ),
      ],
    );
  }

  // ---------------------------------------------------------- تب عمومی
  Widget _generalTab(BusinessSuiteProvider provider) {
    final general = provider.generalSettings;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _sectionHeader('تنظیمات عمومی', sideNote: 'پیش‌نمایش زنده'),
        BizCard(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          child: Column(
            children: [
              _optionRow(
                icon: HugeIcons.strokeRoundedLanguageCircle,
                title: 'زبان',
                subtitle: 'زبان رابط کاربری اپ',
                valueLabel: general.language.label,
                onTap: () => _pickOption<AppLanguage>(
                  title: 'زبان رابط کاربری',
                  options: [
                    for (final v in AppLanguage.values)
                      (v, v.label, 'تنها زبان پشتیبانی‌شده در این نسخه'),
                  ],
                  current: general.language,
                  onPick: (v) => provider.updateGeneralSettings(
                    general.copyWith(language: v),
                  ),
                ),
              ),
              _divider(),
              _optionRow(
                icon: HugeIcons.strokeRoundedCalendar03,
                title: 'تقویم',
                subtitle: 'تاریخ‌ها در کل اپ',
                valueLabel: general.calendar.label,
                onTap: () => _pickOption<AppCalendar>(
                  title: 'تقویم نمایش تاریخ‌ها',
                  options: [
                    for (final v in AppCalendar.values)
                      (v, v.label, 'همهٔ تاریخ‌های اپ شمسی نمایش داده می‌شوند'),
                  ],
                  current: general.calendar,
                  onPick: (v) => provider.updateGeneralSettings(
                    general.copyWith(calendar: v),
                  ),
                ),
              ),
              _divider(),
              _optionRow(
                icon: HugeIcons.strokeRoundedTextNumberSign,
                title: 'ارقام',
                subtitle: 'نمایش عددها',
                valueLabel: general.digits.label,
                onTap: () => _pickOption<DigitsMode>(
                  title: 'شیوهٔ نمایش ارقام',
                  options: const [
                    (DigitsMode.byLanguage, 'طبق زبان', 'با زبان فارسی: ۱۲۳۴۵'),
                    (DigitsMode.persian, 'فارسی', 'همیشه فارسی: ۱۲۳۴۵'),
                    (DigitsMode.english, 'انگلیسی', 'همیشه لاتین: 12345'),
                  ],
                  current: general.digits,
                  onPick: (v) async {
                    await provider.updateGeneralSettings(
                      general.copyWith(digits: v),
                    );
                    if (mounted) {
                      showBizSnack(
                        context,
                        'نمایش ارقام روی «${v.label}» تنظیم شد؛ '
                        'در پیش‌نمایش و فاکتور چاپی اعمال می‌شود.',
                      );
                    }
                  },
                ),
              ),
              _divider(),
              _optionRow(
                icon: HugeIcons.strokeRoundedMoney01,
                title: 'واحد پول',
                subtitle: 'واحد نمایش مبلغ‌ها',
                valueLabel: general.currency.label,
                onTap: () => _pickOption<CurrencyUnit>(
                  title: 'واحد پول نمایش',
                  options: const [
                    (
                      CurrencyUnit.toman,
                      'تومان',
                      'مبلغ‌ها همان‌طور که ثبت شده‌اند',
                    ),
                    (
                      CurrencyUnit.rial,
                      'ریال',
                      'نمایش ده برابر مبلغ تومانی در پیش‌نمایش و چاپ',
                    ),
                  ],
                  current: general.currency,
                  onPick: (v) async {
                    await provider.updateGeneralSettings(
                      general.copyWith(currency: v),
                    );
                    if (mounted) {
                      showBizSnack(
                        context,
                        'واحد پول نمایش «${v.label}» شد؛ '
                        'مبلغ‌های ثبت‌شده دست‌نخورده می‌مانند.',
                      );
                    }
                  },
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        BizCard(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          child: Consumer<SettingsProvider>(
            builder: (context, settings, _) => _toggleRow(
              icon: HugeIcons.strokeRoundedDroplet,
              title: 'صدای قطرهٔ ناوبری',
              subtitle:
                  'هنگام جابه‌جایی بین پیشخوان، فاکتورها، پرسنل و حضور و غیاب',
              value: settings.navSoundEnabled,
              onChanged: settings.setNavSoundEnabled,
            ),
          ),
        ),
        const SizedBox(height: 14),
        _livePreview(general),

        _sectionHeader('پیشخوان', sideNote: 'ساعت مکعبی و قیمت بازار'),
        BizCard(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          child: Column(
            children: [
              _toggleRow(
                icon: HugeIcons.strokeRoundedClock01,
                title: 'چرخش ساعت مکعبی',
                subtitle: 'قاب سه‌بعدی دور ساعت پیشخوان',
                value: provider.dashboardSettings.cubeClockEnabled,
                onChanged: (v) => provider.updateDashboardSettings(
                  provider.dashboardSettings.copyWith(cubeClockEnabled: v),
                ),
              ),
              _divider(),
              _optionRow(
                icon: HugeIcons.strokeRoundedRotate01,
                title: 'سرعت چرخش ساعت',
                subtitle: 'سرعت چرخش قاب مکعبی',
                valueLabel: provider.dashboardSettings.cubeClockSpeed.label,
                onTap: () => _pickOption<CubeClockSpeed>(
                  title: 'سرعت چرخش ساعت مکعبی',
                  options: const [
                    (CubeClockSpeed.slow, 'آرام', 'چرخش ملایم‌تر و کم‌مصرف‌تر'),
                    (CubeClockSpeed.normal, 'معمولی', 'تعادل حرکت و خوانایی'),
                    (CubeClockSpeed.fast, 'سریع', 'چرخش محسوس‌تر'),
                  ],
                  current: provider.dashboardSettings.cubeClockSpeed,
                  onPick: (v) => provider.updateDashboardSettings(
                    provider.dashboardSettings.copyWith(cubeClockSpeed: v),
                  ),
                ),
              ),
              _divider(),
              _toggleRow(
                icon: HugeIcons.strokeRoundedMoneyBag02,
                title: 'قیمت طلای ۱۸ عیار',
                subtitle: 'نمایش قیمت هر گرم طلا در پیشخوان',
                value: provider.dashboardSettings.showGoldPrice,
                onChanged: (v) => provider.updateDashboardSettings(
                  provider.dashboardSettings.copyWith(showGoldPrice: v),
                ),
              ),
              _divider(),
              _toggleRow(
                icon: HugeIcons.strokeRoundedDollar01,
                title: 'قیمت دلار',
                subtitle: 'نمایش قیمت دلار بازار آزاد در پیشخوان',
                value: provider.dashboardSettings.showDollarPrice,
                onChanged: (v) => provider.updateDashboardSettings(
                  provider.dashboardSettings.copyWith(showDollarPrice: v),
                ),
              ),
              _divider(),
              _toggleRow(
                icon: HugeIcons.strokeRoundedMoneyBag02,
                title: 'قیمت نقره ۹۹۹',
                subtitle: 'نمایش قیمت هر گرم نقره در پیشخوان',
                value: provider.dashboardSettings.showSilverPrice,
                onChanged: (v) => provider.updateDashboardSettings(
                  provider.dashboardSettings.copyWith(showSilverPrice: v),
                ),
              ),
              _divider(),
              _toggleRow(
                icon: HugeIcons.strokeRoundedEuro,
                title: 'قیمت یورو',
                subtitle: 'نمایش قیمت یورو بازار آزاد در پیشخوان',
                value: provider.dashboardSettings.showEuroPrice,
                onChanged: (v) => provider.updateDashboardSettings(
                  provider.dashboardSettings.copyWith(showEuroPrice: v),
                ),
              ),
              _divider(),
              _optionRow(
                icon: HugeIcons.strokeRoundedRefresh,
                title: 'به‌روزرسانی قیمت‌ها',
                subtitle: 'فاصله دریافت خودکار از قیمت بازار',
                valueLabel: provider.dashboardSettings.marketRefresh.label,
                onTap: () => _pickOption<MarketRefreshInterval>(
                  title: 'به‌روزرسانی قیمت‌های بازار',
                  options: const [
                    (
                      MarketRefreshInterval.manual,
                      'فقط دستی',
                      'فقط با دکمه به‌روزرسانی',
                    ),
                    (
                      MarketRefreshInterval.minutes5,
                      'هر ۵ دقیقه',
                      'دریافت خودکار هر ۵ دقیقه',
                    ),
                    (
                      MarketRefreshInterval.minutes15,
                      'هر ۱۵ دقیقه',
                      'پیشنهادی؛ هماهنگ با منبع قیمت',
                    ),
                    (
                      MarketRefreshInterval.minutes30,
                      'هر ۳۰ دقیقه',
                      'مصرف اینترنت کمتر',
                    ),
                    (
                      MarketRefreshInterval.minutes60,
                      'هر ۱ ساعت',
                      'کمترین دریافت خودکار',
                    ),
                  ],
                  current: provider.dashboardSettings.marketRefresh,
                  onPick: (v) => provider.updateDashboardSettings(
                    provider.dashboardSettings.copyWith(marketRefresh: v),
                  ),
                ),
              ),
              _divider(),
              _linkRow(
                icon: HugeIcons.strokeRoundedRefresh,
                title: 'دریافت قیمت همین حالا',
                subtitle: 'به‌روزرسانی دستی طلا، دلار، نقره و یورو',
                onTap: () async {
                  await MarketPriceService.instance.refresh(force: true);
                  if (mounted) {
                    showBizSnack(
                      context,
                      MarketPriceService.instance.failed
                          ? 'دریافت قیمت ناموفق بود؛ آخرین قیمت ذخیره‌شده حفظ شد.'
                          : 'قیمت‌های بازار به‌روز شد.',
                    );
                  }
                },
              ),
            ],
          ),
        ),
        _sectionHeader('حضور و غیاب', sideNote: 'روش ثبت ورود و خروج'),
        const _AttendanceSettingsCard(),
        _sectionHeader('هوش مصنوعی', sideNote: 'کلید خودتان؛ پیش‌فرض خاموش'),
        const AiSettingsCard(showAssistantLink: true),
        _sectionHeader('به‌روزرسانی', sideNote: 'نسخهٔ فعلی و بررسی دستی'),
        UpdateCheckTile(
          launcher: (url) =>
              launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication),
        ),
        _sectionHeader('کمک و آموزش'),
        BizCard(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          child: Column(
            children: [
              _linkRow(
                icon: HugeIcons.strokeRoundedHome01,
                title: 'افزودن به صفحهٔ اصلی',
                subtitle: 'اپ را مثل برنامهٔ گوشی باز کن',
                onTap: _showAddToHomeGuide,
              ),
              _divider(),
              _linkRow(
                icon: HugeIcons.strokeRoundedCustomerSupport,
                title: 'پشتیبانی',
                subtitle: 'راه‌های دریافت کمک و پیگیری مشکل',
                onTap: _showSupportDialog,
              ),
              _divider(),
              _linkRow(
                icon: HugeIcons.strokeRoundedHelpCircle,
                title: 'مرکز آموزش',
                subtitle: 'راهنمای همهٔ بخش‌ها و چک‌لیست شروع سریع',
                onTap: () => context.push('/help'),
              ),
              _divider(),
              _linkRow(
                icon: HugeIcons.strokeRoundedPlay,
                title: 'پخش دوبارهٔ آموزش شروع',
                subtitle: 'اسلایدهای شروع سریع را دوباره ببین',
                onTap: () => showOnboarding(context),
              ),
            ],
          ),
        ),
        _sectionHeader('پیکربندی‌های دیگر', sideNote: 'دسترسی سریع'),
        _otherSettingsGrid(),
      ],
    );
  }

  Widget _divider() => Divider(height: 1, color: context.pal.border);

  /// ردیف انتخاب‌گر عمومی: آیکون مشکی، عنوان/توضیح و قرص لایم مقدار.
  Widget _optionRow({
    required List<List<dynamic>> icon,
    required String title,
    required String subtitle,
    required String valueLabel,
    required VoidCallback onTap,
  }) {
    final pal = context.pal;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(
          children: [
            _iconTile(icon),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: vazir(15, pal.textPrimary, weight: FontWeight.w800),
                  ),
                  Text(subtitle, style: vazir(12, pal.textSecondary)),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: BoxDecoration(
                color: BizColors.lime.withValues(alpha: .35),
                borderRadius: BorderRadius.circular(99),
              ),
              child: Text(
                valueLabel,
                style: vazir(13, BizColors.onLime, weight: FontWeight.w800),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _linkRow({
    required List<List<dynamic>> icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    final pal = context.pal;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(
          children: [
            _iconTile(icon),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: vazir(15, pal.textPrimary, weight: FontWeight.w800),
                  ),
                  Text(subtitle, style: vazir(12, pal.textSecondary)),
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
      ),
    );
  }

  /// پیش‌نمایش زندهٔ نمونه: باکس مشکی گلس با تاریخ شمسی امروز و مبلغ
  /// نمونه، قالب‌بندی‌شده طبق ارقام و واحد پول انتخابی.
  Widget _livePreview(GeneralSettings general) {
    final now = DateTime.now();
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
      decoration: BoxDecoration(
        color: BizColors.blackGlass,
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: Colors.white.withValues(alpha: .14)),
        boxShadow: [
          BoxShadow(
            color: BizColors.black.withValues(alpha: .2),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'پیش‌نمایش زندهٔ نمونه',
            style: vazir(12, Colors.white.withValues(alpha: .6)),
          ),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: Text(
                    'فاکتور شماره ${general.convertDigits('124')} · '
                    '${general.formatJalaliLong(now)}',
                    maxLines: 1,
                    style: vazir(15, Colors.white, weight: FontWeight.w800),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    general.formatMoney(2080500),
                    style: lalezar(24, BizColors.lime),
                  ),
                ),
              ),
            ],
          ),
          if (general.currency == CurrencyUnit.rial) ...[
            const SizedBox(height: 6),
            Text(
              'مبلغ ثبت‌شده ۲٬۰۸۰٬۵۰۰ تومان است و برای نمایش ریالی '
              'ده برابر می‌شود.',
              style: vazir(11.5, Colors.white.withValues(alpha: .55)),
            ),
          ],
        ],
      ),
    );
  }

  /// انتخاب از فهرست گزینه‌ها در شیت پایین صفحه.
  Future<void> _pickOption<T>({
    required String title,
    required List<(T, String, String)> options,
    required T current,
    required Future<void> Function(T) onPick,
  }) async {
    final pal = context.pal;
    final picked = await showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 18, 18, 22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(title, style: lalezar(19, pal.textPrimary)),
              const SizedBox(height: 12),
              for (final (value, label, desc) in options)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: InkWell(
                    onTap: () => Navigator.pop(ctx, value),
                    borderRadius: BorderRadius.circular(18),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: value == current
                            ? BizColors.blackGlass
                            : pal.surface,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: value == current
                              ? BizColors.blackGlass
                              : pal.border,
                        ),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  label,
                                  style: vazir(
                                    14.5,
                                    value == current
                                        ? BizColors.lime
                                        : pal.textPrimary,
                                    weight: FontWeight.w800,
                                  ),
                                ),
                                Text(
                                  desc,
                                  style: vazir(
                                    12,
                                    value == current
                                        ? Colors.white.withValues(alpha: .65)
                                        : pal.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (value == current)
                            const HugeIcon(
                              icon: HugeIcons.strokeRoundedTick02,
                              size: 20,
                              color: BizColors.lime,
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
    if (picked != null && picked != current) await onPick(picked);
  }

  // ---------------------------------------------------------- راهنما و پشتیبانی
  Future<void> _showAddToHomeGuide() async {
    final pal = context.pal;
    Widget step(String title, String body) => Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: vazir(14, pal.textPrimary, weight: FontWeight.w800),
          ),
          const SizedBox(height: 3),
          Text(body, style: vazir(13, pal.textSecondary, height: 1.8)),
        ],
      ),
    );
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          'افزودن به صفحهٔ اصلی',
          style: lalezar(19, pal.textPrimary),
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'با افزودن اپ به صفحهٔ اصلی، بدون باز کردن مرورگر و '
                'مثل یک برنامهٔ گوشی به آن دسترسی دارید.',
                style: vazir(13, pal.textSecondary, height: 1.8),
              ),
              const SizedBox(height: 14),
              step(
                'اندروید (مرورگر کروم)',
                '۱. اپ را در کروم باز کنید.\n'
                    '۲. روی منوی سه‌نقطهٔ بالای صفحه بزنید.\n'
                    '۳. «افزودن به صفحهٔ اصلی» یا «نصب برنامه» را انتخاب کنید.\n'
                    '۴. روی «افزودن» بزنید؛ آیکن اپ روی صفحهٔ اصلی می‌نشیند.',
              ),
              step(
                'آیفون (مرورگر سافاری)',
                '۱. اپ را در سافاری باز کنید.\n'
                    '۲. روی دکمهٔ اشتراک‌گذاری (مربع و پیکان) بزنید.\n'
                    '۳. «افزودن به صفحهٔ اصلی» را انتخاب کنید.\n'
                    '۴. روی «افزودن» بزنید؛ آیکن اپ روی صفحهٔ اصلی می‌نشیند.',
              ),
              step(
                'رایانه (مرورگر کروم)',
                '۱. اپ را در کروم باز کنید.\n'
                    '۲. روی آیکن نصب در سمت راست نوار نشانی بزنید.\n'
                    '۳. «نصب» را تأیید کنید تا اپ در پنجرهٔ جدا باز شود.',
              ),
              Text(
                'اگر گزینهٔ نصب را نمی‌بینید، احتمالاً اپ قبلاً نصب شده '
                'یا مرورگر شما از نصب پشتیبانی نمی‌کند؛ مرورگر را به‌روز کنید.',
                style: vazir(12.5, pal.textMuted, height: 1.8),
              ),
            ],
          ),
        ),
        actions: [
          BizButton(label: 'متوجه شدم', onPressed: () => Navigator.pop(ctx)),
        ],
      ),
    );
  }

  Future<void> _showSupportDialog() async {
    final pal = context.pal;
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('پشتیبانی', style: lalezar(19, pal.textPrimary)),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'بیشتر پرسش‌ها در مرکز آموزش داخل اپ پاسخ داده شده‌اند؛ '
                'راهنمای هر بخش و چک‌لیست شروع سریع آنجاست.',
                style: vazir(13, pal.textSecondary, height: 1.8),
              ),
              const SizedBox(height: 10),
              Text(
                'اگر مشکلی در داده‌ها می‌بینید، پیش از هر کاری از بخش '
                'پشتیبان‌گیری یک نسخهٔ پشتیبان بگیرید تا داده‌هایتان '
                'در امان بماند. برای موضوع‌های اشتراک و لایسنس هم '
                'صفحهٔ اشتراک را بررسی کنید.',
                style: vazir(13, pal.textSecondary, height: 1.8),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text('بستن', style: vazir(13, pal.textSecondary)),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              context.push('/backup');
            },
            child: Text(
              'پشتیبان‌گیری',
              style: vazir(13, pal.textPrimary, weight: FontWeight.w700),
            ),
          ),
          BizButton(
            label: 'مرکز آموزش',
            onPressed: () {
              Navigator.pop(ctx);
              context.push('/help');
            },
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------- دسترسی‌های قبلی
  Widget _otherSettingsGrid() {
    final pal = context.pal;
    final items = <_SettingEntry>[
      _SettingEntry(
        'تعویض تم',
        'انتخاب تم کلی برنامه و تم مستقل فرم‌ها',
        HugeIcons.strokeRoundedPaintBoard,
        pal.primaryBright,
        '/settings/appearance',
      ),
      _SettingEntry(
        'اطلاعات مجموعه',
        'نام، تماس، آدرس و شبکه‌های اجتماعی',
        HugeIcons.strokeRoundedStore01,
        pal.primaryBright,
        '/settings/business',
      ),
      _SettingEntry(
        'پروفایل کسب‌وکار و سربرگ',
        'لوگو، مهر، امضا و قالب سربرگ فاکتور',
        HugeIcons.strokeRoundedInvoice01,
        pal.primaryBright,
        '/business-profile',
      ),
      _SettingEntry(
        'ساعات کاری و تعطیلات',
        'مدیریت شیفت‌ها و روزهای تعطیل',
        HugeIcons.strokeRoundedClock01,
        pal.accentGlow,
        '/settings/hours',
      ),
      _SettingEntry(
        'قواعد رزرو و لغو',
        'محدودیت لغو، جابه‌جایی و تداخل',
        HugeIcons.strokeRoundedCheckList,
        pal.success,
        '/settings/rules',
      ),
      _SettingEntry(
        'اطلاع‌رسانی',
        'پیامک‌های خودکار و زمان‌بندی',
        HugeIcons.strokeRoundedNotification01,
        pal.warning,
        '/settings/notifications',
      ),
      _SettingEntry(
        'موقعیت مکانی',
        'نقشه، مختصات و آدرس',
        HugeIcons.strokeRoundedLocation01,
        pal.danger,
        '/settings/location',
      ),
      _SettingEntry(
        'دسترسی‌ها و نقش‌ها',
        'مجوزهای پرسنل و نقش‌ها',
        HugeIcons.strokeRoundedShield01,
        pal.info,
        '/settings/permissions',
      ),
      _SettingEntry(
        'مدیریت پرسنل',
        'پرسنل، برنامه کاری و مجوزها',
        HugeIcons.strokeRoundedIdentification,
        pal.purple,
        '/employees',
      ),
      _SettingEntry(
        'ابری و همگام‌سازی',
        'اتصال ابری، به‌روزرسانی و پشتیبان‌گیری',
        HugeIcons.strokeRoundedCloudUpload,
        pal.info,
        '/cloud-settings',
      ),
      _SettingEntry(
        'قالب PDF',
        'اندازه صفحه، حاشیه، رنگ، شماره صفحه و واترمارک',
        HugeIcons.strokeRoundedPdf01,
        pal.danger,
        '/pdf-templates',
      ),
      _SettingEntry(
        'اعلان فشاری',
        'مجوز مرورگر، دسته‌های یادآوری و ساعت سکوت',
        HugeIcons.strokeRoundedNotification02,
        pal.warning,
        '/push-notifications',
      ),
      _SettingEntry(
        'پشتیبان‌گیری',
        'نسخهٔ پشتیبان و بازیابی داده‌ها',
        HugeIcons.strokeRoundedArchiveRestore,
        pal.success,
        '/backup',
      ),
      _SettingEntry(
        'گزارش‌های کسب‌وکار',
        'فروش، سود و خروجی گزارش',
        HugeIcons.strokeRoundedBarChart,
        pal.primaryBright,
        '/business-reports',
      ),
      if (context.watch<BusinessSuiteProvider>().aiSettings.enabled)
        _SettingEntry(
          'دستیار هوش مصنوعی',
          'فعال‌سازی با کلید خودتان؛ پیش‌فرض خاموش',
          HugeIcons.strokeRoundedSparkles,
          pal.purple,
          '/ai',
        ),
      _SettingEntry(
        'گزارش فعالیت‌ها',
        'ردگیری رویدادهای سیستم',
        HugeIcons.strokeRoundedClock01,
        pal.textSecondary,
        '/activity',
      ),
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final columns = width >= 1100 ? 3 : (width >= 700 ? 2 : 1);
        final itemWidth = (width - 10 * (columns - 1)) / columns;
        return Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final item in items)
              SizedBox(
                width: itemWidth,
                child: AppCard(
                  onTap: () => context.push(item.route),
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      IconTile(
                        icon: item.icon,
                        color: item.color,
                        size: 38,
                        radius: 12,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item.title,
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: pal.textPrimary,
                              ),
                            ),
                            Text(
                              item.subtitle,
                              style: TextStyle(
                                fontSize: 10,
                                color: pal.textMuted,
                                height: 1.6,
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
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
                ),
              ),
          ],
        );
      },
    );
  }

  // ---------------------------------------------------------- تب تنظیمات فاکتور
  Widget _invoiceTab(BusinessSuiteProvider provider) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _subTabChips(
          const ['چاپ', 'تسویه', 'قالب', 'مالی', 'سفارشی'],
          _invoiceSub,
          (i) => setState(() => _invoiceSub = i),
        ),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 200),
          child: KeyedSubtree(
            key: ValueKey(_invoiceSub),
            child: switch (_invoiceSub) {
              0 => _invoicePrintTab(provider),
              1 => _invoiceSettlementTab(provider),
              2 => _invoiceTemplateTab(provider),
              3 => _invoiceFinanceTab(provider),
              _ => _invoiceCustomTab(provider),
            },
          ),
        ),
      ],
    );
  }

  Future<void> _saveInvoice(
    BusinessSuiteProvider provider,
    InvoiceSettings value, {
    String? message,
  }) async {
    await provider.updateInvoiceSettings(value);
    if (mounted && message != null) showBizSnack(context, message);
  }

  Widget _toggleRow({
    required List<List<dynamic>> icon,
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    final pal = context.pal;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          _iconTile(icon),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: vazir(15, pal.textPrimary, weight: FontWeight.w800),
                ),
                Text(subtitle, style: vazir(12, pal.textSecondary)),
              ],
            ),
          ),
          Switch(
            value: value,
            activeThumbColor: BizColors.black,
            activeTrackColor: BizColors.lime,
            inactiveThumbColor: pal.surface,
            inactiveTrackColor: pal.border,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }

  // ---- چاپ
  Widget _invoicePrintTab(BusinessSuiteProvider provider) {
    final inv = provider.invoiceSettings;
    void toggle(InvoiceSettings next) => _saveInvoice(provider, next);
    final rows = <Widget>[
      _toggleRow(
        icon: HugeIcons.strokeRoundedPen01,
        title: 'امضای فروشنده',
        subtitle: 'پایین فاکتور، کنار مهر',
        value: inv.showSellerSignature,
        onChanged: (v) => toggle(inv.copyWith(showSellerSignature: v)),
      ),
      _toggleRow(
        icon: HugeIcons.strokeRoundedStamp,
        title: 'مهر فروشگاه',
        subtitle: 'پایین فاکتور، کنار امضا',
        value: inv.showStamp,
        onChanged: (v) => toggle(inv.copyWith(showStamp: v)),
      ),
      _toggleRow(
        icon: HugeIcons.strokeRoundedPercent,
        title: 'تفکیک مالیات',
        subtitle: 'ستون و سطر جدا برای مالیات',
        value: inv.showTaxBreakdown,
        onChanged: (v) => toggle(inv.copyWith(showTaxBreakdown: v)),
      ),
      _toggleRow(
        icon: HugeIcons.strokeRoundedCreditCard,
        title: 'جزئیات پرداخت',
        subtitle: 'کارت و شبا روی فاکتور',
        value: inv.showPaymentDetails,
        onChanged: (v) => toggle(inv.copyWith(showPaymentDetails: v)),
      ),
      _toggleRow(
        icon: HugeIcons.strokeRoundedBarCode01,
        title: 'بارکد کالا',
        subtitle: 'کنار هر ردیف کالا',
        value: inv.showItemBarcode,
        onChanged: (v) => toggle(inv.copyWith(showItemBarcode: v)),
      ),
      _toggleRow(
        icon: HugeIcons.strokeRoundedWallet01,
        title: 'مانده حساب مشتری',
        subtitle: 'بدهی قبلی زیر جمع کل',
        value: inv.showCustomerBalance,
        onChanged: (v) => toggle(inv.copyWith(showCustomerBalance: v)),
      ),
      _toggleRow(
        icon: HugeIcons.strokeRoundedCalendar03,
        title: 'تاریخ تسویه',
        subtitle: 'موعد پرداخت روی فاکتور',
        value: inv.showSettlementDate,
        onChanged: (v) => toggle(inv.copyWith(showSettlementDate: v)),
      ),
      _toggleRow(
        icon: HugeIcons.strokeRoundedMultiplicationSign,
        title: 'محاسبه واحد',
        subtitle: 'قیمت × تعداد در هر ردیف',
        value: inv.showUnitCalculation,
        onChanged: (v) => toggle(inv.copyWith(showUnitCalculation: v)),
      ),
      _toggleRow(
        icon: HugeIcons.strokeRoundedDiscount,
        title: 'نمایش تخفیف',
        subtitle: 'مبلغ تخفیف هر ردیف و کل',
        value: inv.showDiscount,
        onChanged: (v) => toggle(inv.copyWith(showDiscount: v)),
      ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _sectionHeader('روی فاکتور چاپ شود', sideNote: 'پیش‌نمایش'),
        BizCard(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: Column(
            children: [
              for (var i = 0; i < rows.length; i++) ...[
                if (i > 0) _divider(),
                rows[i],
              ],
            ],
          ),
        ),
        _sectionHeader('پیش‌فرض‌ها', sideNote: 'قابل تغییر در هر فاکتور'),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: _defaultBox(
                  title: 'تسویه پیش‌فرض',
                  value: inv.settlementMethod == SettlementMethod.byDays
                      ? 'تا ${FaNum.ofInt(inv.defaultSettlementDays)} روز'
                      : 'تاریخ مشخص',
                  subtitle: 'یادآوری موعد فعال',
                  onTap: () => setState(() => _invoiceSub = 1),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _defaultBox(
                  title: 'قالب چاپ',
                  value: inv.printTemplate.label,
                  subtitle: inv.defaultRoundingUnit > 0
                      ? 'رند ${FaNum.convert(amountText(inv.defaultRoundingUnit))} تومان'
                      : 'بدون رند',
                  onTap: () => setState(() => _invoiceSub = 2),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _defaultBox(
                  title: 'مالیات پیش‌فرض',
                  value: '${FaNum.convert(amountText(inv.defaultTaxPercent))}٪',
                  subtitle: 'ارزش افزوده',
                  onTap: () => setState(() => _invoiceSub = 3),
                ),
              ),
            ],
          ),
        ),
        _sectionHeader('لوگو، امضا و مهر', sideNote: 'آپلود در تب قالب'),
        BizCard(
          onTap: () => setState(() => _invoiceSub = 2),
          child: Row(
            children: [
              _iconTile(HugeIcons.strokeRoundedImage01),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'تصویر لوگو، امضا و مهر را در زیرتب «قالب» آپلود کنید؛ '
                  'با پیش‌نمایش شفاف و فشرده‌سازی خودکار.',
                  style: vazir(13, context.pal.textSecondary, height: 1.7),
                ),
              ),
              HugeIcon(
                icon: HugeIcons.strokeRoundedArrowLeft01,
                size: 18,
                color: context.pal.textMuted,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _defaultBox({
    required String title,
    required String value,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(22),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: BizColors.blackGlass,
          borderRadius: BorderRadius.circular(22),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: vazir(11.5, Colors.white.withValues(alpha: .6))),
            const SizedBox(height: 5),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerRight,
              child: Text(value, style: lalezar(18, Colors.white)),
            ),
            const SizedBox(height: 3),
            Text(
              subtitle,
              style: vazir(11, Colors.white.withValues(alpha: .55)),
            ),
          ],
        ),
      ),
    );
  }

  // ---- تسویه
  Widget _invoiceSettlementTab(BusinessSuiteProvider provider) {
    final pal = context.pal;
    final inv = provider.invoiceSettings;
    final days = parseAmount(_settlementDays.text).toInt();
    final duePreview = DateTime.now().add(
      Duration(days: days > 0 ? days : inv.defaultSettlementDays),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _sectionHeader('تسویهٔ پیش‌فرض فاکتور جدید', sideNote: 'روش و مدت'),
        BizCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'روش پیش‌فرض تسویه',
                style: vazir(13, pal.textSecondary, weight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  for (final method in SettlementMethod.values) ...[
                    if (method != SettlementMethod.values.first)
                      const SizedBox(width: 10),
                    Expanded(
                      child: _modeButton(
                        label: method.label,
                        selected: inv.settlementMethod == method,
                        onTap: () => _saveInvoice(
                          provider,
                          inv.copyWith(settlementMethod: method),
                          message: 'روش پیش‌فرض تسویه «${method.label}» شد.',
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 14),
              BizTextField(
                controller: _settlementDays,
                label: 'مدت پیش‌فرض تسویه',
                suffix: 'روز',
                keyboardType: TextInputType.number,
                onChanged: (_) => setState(() {}),
              ),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final preset in [7, 15, 30, 60, 90])
                    BizChip(
                      label: '${FaNum.ofInt(preset)} روز',
                      color: BizColors.limeDeep,
                      selected: days == preset,
                      onTap: () =>
                          setState(() => _settlementDays.text = '$preset'),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                inv.settlementMethod == SettlementMethod.byDays
                    ? 'فاکتور جدید با سررسید ${FaNum.ofInt(days > 0 ? days : inv.defaultSettlementDays)} '
                          'روز بعد از صدور ساخته می‌شود؛ در هر فاکتور قابل تغییر است.'
                    : 'در فاکتور جدید تاریخ تسویه از پیش روی '
                          '${FaNum.ofInt(days > 0 ? days : inv.defaultSettlementDays)} روز بعد تنظیم '
                          'می‌شود تا همان‌جا تاریخ دقیق را انتخاب کنید.',
                style: vazir(12.5, pal.textSecondary, height: 1.8),
              ),
            ],
          ),
        ),
        _sectionHeader('پیام یادآوری سررسید', sideNote: 'جای‌نگهدار دارد'),
        BizCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              BizTextField(
                controller: _reminder,
                label: 'متن پیام یادآوری',
                hint: defaultReminderMessage,
                maxLines: 3,
                onChanged: (_) => setState(() {}),
              ),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final token in [
                    '{مشتری}',
                    '{شماره}',
                    '{مبلغ}',
                    '{سررسید}',
                  ])
                    BizChip(
                      label: token,
                      color: BizColors.limeDeep,
                      onTap: () => setState(() {
                        _reminder.text = '${_reminder.text} $token';
                        _reminder.selection = TextSelection.collapsed(
                          offset: _reminder.text.length,
                        );
                      }),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: BizColors.blackGlass,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: .14),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'پیش‌نمایش پیام',
                      style: vazir(12, BizColors.lime, weight: FontWeight.w800),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      inv
                          .copyWith(reminderMessage: _reminder.text)
                          .renderReminder(
                            customerName: 'نام مشتری',
                            invoiceNumber: FaNum.convert('124'),
                            amountText: provider.generalSettings.formatMoney(
                              2080500,
                            ),
                            dueDateText: JalaliDate.fromDateTime(
                              duePreview,
                            ).long,
                          ),
                      style: vazir(
                        13,
                        Colors.white.withValues(alpha: .88),
                        height: 1.8,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              BizButton(
                label: 'ذخیرهٔ مدت و متن یادآوری',
                icon: HugeIcons.strokeRoundedFloppyDisk,
                expand: true,
                onPressed: () => _saveSettlement(provider),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _saveSettlement(BusinessSuiteProvider provider) async {
    final days = parseAmount(_settlementDays.text).toInt();
    if (days < 1 || days > 365) {
      showBizSnack(
        context,
        'مدت پیش‌فرض تسویه باید بین ۱ تا ۳۶۵ روز باشد.',
        error: true,
      );
      return;
    }
    final message = _reminder.text.trim();
    if (message.isEmpty) {
      showBizSnack(context, 'متن پیام یادآوری را وارد کنید.', error: true);
      return;
    }
    if (message.length > 500) {
      showBizSnack(
        context,
        'متن پیام یادآوری حداکثر ۵۰۰ نویسه باشد.',
        error: true,
      );
      return;
    }
    await _saveInvoice(
      provider,
      provider.invoiceSettings.copyWith(
        defaultSettlementDays: days,
        reminderMessage: message,
      ),
      message: 'تنظیمات تسویه ذخیره شد.',
    );
  }

  Widget _modeButton({
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    final pal = context.pal;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(vertical: 13),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? BizColors.blackGlass : pal.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: selected ? BizColors.blackGlass : pal.border,
          ),
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            label,
            maxLines: 1,
            style: vazir(
              13.5,
              selected ? BizColors.lime : pal.textSecondary,
              weight: FontWeight.w800,
            ),
          ),
        ),
      ),
    );
  }

  // ---- قالب
  Widget _invoiceTemplateTab(BusinessSuiteProvider provider) {
    final pal = context.pal;
    final inv = provider.invoiceSettings;
    final profile = provider.profile;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _sectionHeader('قالب چاپ فاکتور', sideNote: 'روی PDF اثر دارد'),
        for (final template in InvoicePrintTemplate.values)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: InkWell(
              onTap: () => _saveInvoice(
                provider,
                inv.copyWith(printTemplate: template),
                message: 'قالب چاپ «${template.label}» شد.',
              ),
              borderRadius: BorderRadius.circular(20),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: inv.printTemplate == template
                      ? BizColors.blackGlass
                      : pal.surface,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: inv.printTemplate == template
                        ? BizColors.blackGlass
                        : pal.border,
                  ),
                ),
                child: Row(
                  children: [
                    _iconTile(switch (template) {
                      InvoicePrintTemplate.bwLowInk =>
                        HugeIcons.strokeRoundedPrinter,
                      InvoicePrintTemplate.brandColor =>
                        HugeIcons.strokeRoundedPaintBoard,
                      InvoicePrintTemplate.englishLtr =>
                        HugeIcons.strokeRoundedGlobe02,
                    }, lime: inv.printTemplate == template),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            template.label,
                            style: vazir(
                              15,
                              inv.printTemplate == template
                                  ? BizColors.lime
                                  : pal.textPrimary,
                              weight: FontWeight.w800,
                            ),
                          ),
                          Text(
                            template.description,
                            style: vazir(
                              12.5,
                              inv.printTemplate == template
                                  ? Colors.white.withValues(alpha: .65)
                                  : pal.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (inv.printTemplate == template)
                      const HugeIcon(
                        icon: HugeIcons.strokeRoundedTick02,
                        size: 22,
                        color: BizColors.lime,
                      ),
                  ],
                ),
              ),
            ),
          ),
        _sectionHeader('رند شدن پیش‌فرض مبلغ', sideNote: 'فاکتور جدید'),
        BizCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final unit in [0, 100, 500, 1000, 5000])
                    BizChip(
                      label: unit == 0
                          ? 'بدون رند'
                          : '${FaNum.convert('$unit')} تومان',
                      color: BizColors.limeDeep,
                      selected: inv.defaultRoundingUnit == unit,
                      onTap: () => _saveInvoice(
                        provider,
                        inv.copyWith(defaultRoundingUnit: unit),
                        message: unit == 0
                            ? 'رند پیش‌فرض خاموش شد.'
                            : 'رند پیش‌فرض ${FaNum.convert('$unit')} تومان شد.',
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                'مبلغ نهایی فاکتور جدید به نزدیک‌ترین واحد انتخابی رند '
                'می‌شود؛ در هر فاکتور قابل تغییر است.',
                style: vazir(12.5, pal.textSecondary, height: 1.8),
              ),
            ],
          ),
        ),
        _sectionHeader('لوگو، امضا و مهر', sideNote: 'پیش‌نمایش شفاف'),
        BizCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _imageSlot(
                provider: provider,
                title: 'لوگوی کسب‌وکار',
                subtitle: 'بالای فاکتور، کنار نام مجموعه',
                value: profile.logoDataUrl,
                apply: (v) =>
                    profile.copyWith(logoDataUrl: v, clearLogo: v == null),
              ),
              _divider(),
              _imageSlot(
                provider: provider,
                title: 'امضای فروشنده',
                subtitle: 'پایین فاکتور، با سوییچ چاپ کنترل می‌شود',
                value: profile.signatureDataUrl,
                apply: (v) => profile.copyWith(
                  signatureDataUrl: v,
                  clearSignature: v == null,
                ),
              ),
              _divider(),
              _imageSlot(
                provider: provider,
                title: 'مهر فروشگاه',
                subtitle: 'پایین فاکتور، با سوییچ چاپ کنترل می‌شود',
                value: profile.stampDataUrl,
                apply: (v) =>
                    profile.copyWith(stampDataUrl: v, clearStamp: v == null),
              ),
              const SizedBox(height: 8),
              Text(
                'فقط PNG، JPEG یا WebP تا ۲ مگابایت؛ تصویر بزرگ خودکار '
                'فشرده می‌شود. پس‌زمینهٔ شطرنجی، شفافیت تصویر را نشان می‌دهد.',
                style: vazir(12, pal.textMuted, height: 1.8),
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// اسلات آپلود تصویر با پیش‌نمایش روی پس‌زمینهٔ شطرنجی شفاف.
  Widget _imageSlot({
    required BusinessSuiteProvider provider,
    required String title,
    required String subtitle,
    required String? value,
    required BusinessProfile Function(String?) apply,
  }) {
    final pal = context.pal;
    final image = bizImageProvider(value);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: [
          Container(
            width: 76,
            height: 76,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: pal.border),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  const CustomPaint(painter: _CheckerPainter()),
                  if (image != null)
                    Padding(
                      padding: const EdgeInsets.all(8),
                      child: Image(image: image, fit: BoxFit.contain),
                    )
                  else
                    Center(
                      child: HugeIcon(
                        icon: HugeIcons.strokeRoundedImage01,
                        size: 26,
                        color: pal.textMuted,
                      ),
                    ),
                ],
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
                  style: vazir(14.5, pal.textPrimary, weight: FontWeight.w800),
                ),
                Text(subtitle, style: vazir(12, pal.textSecondary)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: [
                    BizButton(
                      label: image == null ? 'آپلود تصویر' : 'تغییر تصویر',
                      icon: HugeIcons.strokeRoundedUpload01,
                      onPressed: () => _uploadImage(provider, title, apply),
                    ),
                    if (image != null)
                      TextButton.icon(
                        onPressed: () async {
                          await provider.updateProfile(apply(null));
                          if (mounted) {
                            showBizSnack(context, '$title حذف شد.');
                          }
                        },
                        icon: HugeIcon(
                          icon: HugeIcons.strokeRoundedDelete02,
                          size: 17,
                          color: pal.danger,
                        ),
                        label: Text(
                          'حذف',
                          style: vazir(13, pal.danger, weight: FontWeight.w700),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _uploadImage(
    BusinessSuiteProvider provider,
    String title,
    BusinessProfile Function(String?) apply,
  ) async {
    String? dataUrl;
    if (imagePickSupported) {
      dataUrl = await pickImageDataUrl();
      if (dataUrl == null) return; // کاربر انتخاب را لغو کرد
    } else {
      dataUrl = await _askImageLink(title);
      if (dataUrl == null || dataUrl.trim().isEmpty) return;
      final trimmed = dataUrl.trim();
      if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
        await provider.updateProfile(apply(trimmed));
        if (mounted) showBizSnack(context, '$title ذخیره شد.');
        return;
      }
      dataUrl = trimmed;
    }
    final result = await processSettingsImage(dataUrl);
    if (!mounted) return;
    if (!result.ok) {
      showBizSnack(context, result.error!, error: true);
      return;
    }
    await provider.updateProfile(apply(result.dataUrl));
    if (mounted) {
      showBizSnack(
        context,
        result.compressed
            ? '$title آپلود و خودکار فشرده شد.'
            : '$title آپلود شد.',
      );
    }
  }

  /// در پلتفرم‌های بدون انتخاب‌گر فایل، لینک یا data URL گرفته می‌شود.
  Future<String?> _askImageLink(String title) async {
    final controller = TextEditingController();
    final pal = context.pal;
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title, style: lalezar(18, pal.textPrimary)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'در این پلتفرم انتخاب فایل در دسترس نیست؛ لینک مستقیم '
              'تصویر یا data URL آن را وارد کنید. در نسخهٔ وب می‌توانید '
              'فایل را مستقیم آپلود کنید.',
              style: vazir(13, pal.textSecondary, height: 1.8),
            ),
            const SizedBox(height: 12),
            BizTextField(
              controller: controller,
              label: 'لینک یا data URL تصویر',
              hint: 'https://…',
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text('لغو', style: vazir(13, pal.textSecondary)),
          ),
          BizButton(
            label: 'ذخیره',
            onPressed: () => Navigator.pop(ctx, controller.text),
          ),
        ],
      ),
    );
    controller.dispose();
    return result;
  }

  // ---- مالی
  Widget _invoiceFinanceTab(BusinessSuiteProvider provider) {
    final pal = context.pal;
    final inv = provider.invoiceSettings;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _sectionHeader('ردیف‌های فاکتور', sideNote: 'فرم فاکتور جدید'),
        BizCard(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: Column(
            children: [
              _toggleRow(
                icon: HugeIcons.strokeRoundedDiscount,
                title: 'تخفیف ردیف',
                subtitle: 'فیلد درصد تخفیف برای هر کالا/خدمت',
                value: inv.enableRowDiscount,
                onChanged: (v) =>
                    _saveInvoice(provider, inv.copyWith(enableRowDiscount: v)),
              ),
              _divider(),
              _toggleRow(
                icon: HugeIcons.strokeRoundedPercent,
                title: 'مالیات ردیف',
                subtitle: 'فیلد درصد مالیات برای هر کالا/خدمت',
                value: inv.enableRowTax,
                onChanged: (v) =>
                    _saveInvoice(provider, inv.copyWith(enableRowTax: v)),
              ),
            ],
          ),
        ),
        _sectionHeader('مالیات پیش‌فرض', sideNote: 'فاکتور جدید'),
        Row(
          children: [
            Expanded(
              child: _defaultBox(
                title: 'درصد فعلی ذخیره‌شده',
                value: '${FaNum.convert(amountText(inv.defaultTaxPercent))}٪',
                subtitle: 'ارزش افزوده',
                onTap: () => setState(
                  () => _taxPercent.text = amountText(inv.defaultTaxPercent),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        BizCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              BizTextField(
                controller: _taxPercent,
                label: 'درصد مالیات پیش‌فرض',
                suffix: '٪',
                keyboardType: TextInputType.number,
                onChanged: (_) => setState(() {}),
              ),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final preset in [0, 5, 9, 10])
                    BizChip(
                      label: '${FaNum.ofInt(preset)}٪',
                      color: BizColors.limeDeep,
                      selected: parseAmount(_taxPercent.text) == preset,
                      onTap: () => setState(() => _taxPercent.text = '$preset'),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                'این درصد در فاکتور جدید از پیش پر می‌شود و روی مبلغ '
                'پس از تخفیف‌ها حساب می‌شود؛ در هر فاکتور قابل تغییر است. '
                'برای فاکتور بدون مالیات، صفر بگذارید.',
                style: vazir(12.5, pal.textSecondary, height: 1.8),
              ),
              const SizedBox(height: 14),
              BizButton(
                label: 'ذخیرهٔ درصد مالیات',
                icon: HugeIcons.strokeRoundedFloppyDisk,
                expand: true,
                onPressed: () async {
                  final value = parseAmount(_taxPercent.text);
                  if (value < 0 || value > 100) {
                    showBizSnack(
                      context,
                      'درصد مالیات باید بین صفر تا صد باشد.',
                      error: true,
                    );
                    return;
                  }
                  await _saveInvoice(
                    provider,
                    provider.invoiceSettings.copyWith(defaultTaxPercent: value),
                    message:
                        'مالیات پیش‌فرض ${FaNum.convert(amountText(value))}٪ ذخیره شد.',
                  );
                },
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ---- سفارشی
  Widget _invoiceCustomTab(BusinessSuiteProvider provider) {
    final pal = context.pal;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _sectionHeader('متن‌های سفارشی فاکتور', sideNote: 'روی PDF چاپ می‌شود'),
        BizCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              BizTextField(
                controller: _headerTitle,
                label: 'عنوان بالای فاکتور',
                hint: 'خالی = «فاکتور فروش»',
                onChanged: (_) => setState(() {}),
              ),
              BizTextField(
                controller: _footerTitle,
                label: 'عنوان پایین فاکتور',
                hint: 'مثلاً: از خرید شما سپاسگزاریم',
                onChanged: (_) => setState(() {}),
              ),
              BizTextField(
                controller: _paymentLine1,
                label: 'اطلاعات پرداخت — سطر ۱',
                hint: 'مثلاً: شماره کارت … به نام …',
                onChanged: (_) => setState(() {}),
              ),
              BizTextField(
                controller: _paymentLine2,
                label: 'اطلاعات پرداخت — سطر ۲',
                hint: 'مثلاً: شماره شبا …',
                onChanged: (_) => setState(() {}),
              ),
              BizTextField(
                controller: _sellerAddress,
                label: 'آدرس فروشنده روی فاکتور',
                hint: 'خالی = آدرس پروفایل کسب‌وکار',
                maxLines: 2,
                onChanged: (_) => setState(() {}),
              ),
              Text(
                'سطرهای اطلاعات پرداخت وقتی چاپ می‌شوند که سوییچ '
                '«جزئیات پرداخت» در زیرتب چاپ روشن باشد.',
                style: vazir(12, pal.textMuted, height: 1.8),
              ),
              const SizedBox(height: 14),
              BizButton(
                label: 'ذخیرهٔ متن‌های سفارشی',
                icon: HugeIcons.strokeRoundedFloppyDisk,
                expand: true,
                onPressed: () => _saveCustom(provider),
              ),
            ],
          ),
        ),
        _sectionHeader('پیش‌نمایش متن‌ها'),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: BizColors.blackGlass,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: Colors.white.withValues(alpha: .14)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                _headerTitle.text.trim().isEmpty
                    ? 'فاکتور فروش'
                    : _headerTitle.text.trim(),
                style: lalezar(19, BizColors.lime),
              ),
              if (_sellerAddress.text.trim().isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  _sellerAddress.text.trim(),
                  style: vazir(12.5, Colors.white.withValues(alpha: .7)),
                ),
              ],
              if (_paymentLine1.text.trim().isNotEmpty ||
                  _paymentLine2.text.trim().isNotEmpty) ...[
                const SizedBox(height: 12),
                if (_paymentLine1.text.trim().isNotEmpty)
                  Text(
                    _paymentLine1.text.trim(),
                    style: vazir(13, Colors.white.withValues(alpha: .88)),
                  ),
                if (_paymentLine2.text.trim().isNotEmpty)
                  Text(
                    _paymentLine2.text.trim(),
                    style: vazir(13, Colors.white.withValues(alpha: .88)),
                  ),
              ],
              if (_footerTitle.text.trim().isNotEmpty) ...[
                const SizedBox(height: 14),
                Text(
                  _footerTitle.text.trim(),
                  textAlign: TextAlign.center,
                  style: lalezar(16, Colors.white),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _saveCustom(BusinessSuiteProvider provider) async {
    String? error;
    if (_headerTitle.text.trim().length > 80) {
      error = 'عنوان بالای فاکتور حداکثر ۸۰ نویسه باشد.';
    } else if (_footerTitle.text.trim().length > 80) {
      error = 'عنوان پایین فاکتور حداکثر ۸۰ نویسه باشد.';
    } else if (_paymentLine1.text.trim().length > 160 ||
        _paymentLine2.text.trim().length > 160) {
      error = 'هر سطر اطلاعات پرداخت حداکثر ۱۶۰ نویسه باشد.';
    } else if (_sellerAddress.text.trim().length > 240) {
      error = 'آدرس فروشنده حداکثر ۲۴۰ نویسه باشد.';
    }
    if (error != null) {
      showBizSnack(context, error, error: true);
      return;
    }
    await _saveInvoice(
      provider,
      provider.invoiceSettings.copyWith(
        headerTitle: _headerTitle.text.trim(),
        footerTitle: _footerTitle.text.trim(),
        paymentInfoLine1: _paymentLine1.text.trim(),
        paymentInfoLine2: _paymentLine2.text.trim(),
        sellerAddress: _sellerAddress.text.trim(),
      ),
      message: 'متن‌های سفارشی فاکتور ذخیره شد.',
    );
  }

  // ---------------------------------------------------------- تب تگ رنگی
  Widget _tagsTab(BusinessSuiteProvider provider) {
    final pal = context.pal;
    // (کلید، نام enum، برچسب پیش‌فرض، رنگ ثابت)
    final entries = switch (_tagSub) {
      0 => [
        for (final t in InvoiceTag.values)
          if (t != InvoiceTag.none)
            ('invoice:${t.name}', t.name, t.label, t.colorValue),
      ],
      1 => [
        for (final t in CustomerTag.values)
          ('customer:${t.name}', t.name, t.label, t.colorValue),
      ],
      _ => [
        for (final t in FollowUpTag.values)
          ('followUp:${t.name}', t.name, t.label, t.colorValue),
      ],
    };
    final title = switch (_tagSub) {
      0 => 'تگ‌های رنگی فاکتور',
      1 => 'تگ‌های رنگی مشتری',
      _ => 'تگ‌های رنگی پیگیری',
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _subTabChips(
          const ['تگ فاکتور', 'تگ مشتری', 'تگ پیگیری'],
          _tagSub,
          (i) => setState(() => _tagSub = i),
        ),
        _sectionHeader(title, sideNote: 'رنگ ثابت، برچسب با تو'),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final (key, _, defaultLabel, colorValue) in entries)
              TagChip(
                label: _tagControllers[key]?.text.trim().isNotEmpty == true
                    ? _tagControllers[key]!.text.trim()
                    : defaultLabel,
                colorValue: colorValue,
              ),
          ],
        ),
        const SizedBox(height: 14),
        BizCard(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          child: Column(
            children: [
              for (var i = 0; i < entries.length; i++) ...[
                if (i > 0) _divider(),
                _tagLabelRow(entries[i]),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),
        Text(
          'رنگ هر تگ ثابت است و فقط برچسبش عوض می‌شود. فیلد خالی یعنی '
          'برچسب پیش‌فرض. برچسب تازه در فرم‌ها، فیلترها و لیست‌ها '
          'همان لحظه بعد از ذخیره دیده می‌شود.',
          style: vazir(12.5, pal.textSecondary, height: 1.8),
        ),
        const SizedBox(height: 14),
        BizButton(
          label: 'ذخیرهٔ برچسب‌ها',
          icon: HugeIcons.strokeRoundedFloppyDisk,
          expand: true,
          onPressed: () => _saveTagLabels(provider),
        ),
      ],
    );
  }

  Widget _tagLabelRow((String, String, String, int) entry) {
    final pal = context.pal;
    final (key, _, defaultLabel, colorValue) = entry;
    final controller = _tagControllers[key]!;
    final hasCustom = controller.text.trim().isNotEmpty;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          Container(
            width: 14,
            height: 14,
            decoration: BoxDecoration(
              color: Color(colorValue),
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 10),
          SizedBox(
            width: 92,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  defaultLabel,
                  style: vazir(13.5, pal.textPrimary, weight: FontWeight.w800),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  hasCustom ? 'برچسب سفارشی' : 'پیش‌فرض',
                  style: vazir(
                    11,
                    hasCustom ? BizColors.limeDeep : pal.textMuted,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: TextField(
              controller: controller,
              onChanged: (_) => setState(() {}),
              style: vazir(14, pal.textPrimary),
              decoration: InputDecoration(
                hintText: 'برچسب دلخواه؛ خالی = $defaultLabel',
                hintStyle: vazir(12.5, pal.textMuted),
                filled: true,
                fillColor: pal.surfaceAlt,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide(color: pal.border),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide(color: pal.border),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: const BorderSide(
                    color: BizColors.limeDeep,
                    width: 1.6,
                  ),
                ),
              ),
            ),
          ),
          if (hasCustom)
            IconButton(
              tooltip: 'بازگرداندن به برچسب پیش‌فرض',
              onPressed: () => setState(() => controller.clear()),
              icon: HugeIcon(
                icon: HugeIcons.strokeRoundedRefresh,
                size: 19,
                color: pal.textSecondary,
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _saveTagLabels(BusinessSuiteProvider provider) async {
    Map<String, String> collect(String kind) {
      final result = <String, String>{};
      for (final entry in _tagControllers.entries) {
        if (!entry.key.startsWith('$kind:')) continue;
        final value = entry.value.text.trim();
        if (value.length > 30) {
          throw FormatException(
            'برچسب «$value» بلند است؛ حداکثر ۳۰ نویسه باشد.',
          );
        }
        if (value.isNotEmpty) {
          result[entry.key.substring(kind.length + 1)] = value;
        }
      }
      return result;
    }

    try {
      final tags = TagLabelSettings(
        invoice: collect('invoice'),
        customer: collect('customer'),
        followUp: collect('followUp'),
      );
      await provider.updateTagLabels(tags);
      if (mounted) showBizSnack(context, 'برچسب‌های تگ ذخیره شد.');
    } on FormatException catch (e) {
      if (mounted) showBizSnack(context, e.message, error: true);
    }
  }
}

class _SettingEntry {
  const _SettingEntry(
    this.title,
    this.subtitle,
    this.icon,
    this.color,
    this.route,
  );

  final String title;
  final String subtitle;
  final List<List<dynamic>> icon;
  final Color color;
  final String route;
}

/// پس‌زمینهٔ شطرنجی برای نشان دادن شفافیت لوگو/امضا/مهر.
class _CheckerPainter extends CustomPainter {
  const _CheckerPainter();

  @override
  void paint(Canvas canvas, Size size) {
    const cell = 9.0;
    final light = Paint()..color = const Color(0xFFF4F4F0);
    final dark = Paint()..color = const Color(0xFFD8D8D2);
    canvas.drawRect(Offset.zero & size, light);
    for (var y = 0; y < size.height / cell; y++) {
      for (var x = 0; x < size.width / cell; x++) {
        if ((x + y).isEven) continue;
        canvas.drawRect(Rect.fromLTWH(x * cell, y * cell, cell, cell), dark);
      }
    }
  }

  @override
  bool shouldRepaint(_CheckerPainter oldDelegate) => false;
}

/// تنظیمات حضور و غیاب؛ فعال/غیرفعال‌کردن ثبت حضور با QR اینجاست و
/// صفحهٔ حضور فقط نتیجهٔ آن را نشان می‌دهد. مقدار در BusinessSuiteProvider
/// ذخیرهٔ ماندگار می‌شود.
class _AttendanceSettingsCard extends StatelessWidget {
  const _AttendanceSettingsCard();

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final provider = context.watch<BusinessSuiteProvider>();
    final enabled = provider.qrAttendanceEnabled;
    return GlassPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 5,
                height: 30,
                decoration: BoxDecoration(
                  color: BizColors.lime,
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('حضور و غیاب', style: lalezar(19, pal.textPrimary)),
                    Text(
                      'روش ثبت ورود و خروج پرسنل',
                      style: vazir(12, pal.textSecondary),
                    ),
                  ],
                ),
              ),
              const Biz3dIcon('attendance', size: 44),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: enabled ? BizColors.lime : BizColors.black,
                  borderRadius: BorderRadius.circular(15),
                ),
                alignment: Alignment.center,
                child: HugeIcon(
                  icon: HugeIcons.strokeRoundedQrCode,
                  color: enabled ? BizColors.onLime : BizColors.lime,
                  size: 24,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'ثبت حضور با QR',
                      style: vazir(
                        15,
                        pal.textPrimary,
                        weight: FontWeight.w900,
                      ),
                    ),
                    Text(
                      enabled
                          ? 'فعال است؛ در صفحهٔ حضور، QR و کد دستی امروز نمایش داده می‌شود.'
                          : 'غیرفعال است؛ در صفحهٔ حضور فقط دکمهٔ ثبت دستی نمایش داده می‌شود.',
                      style: vazir(12.5, pal.textSecondary),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                children: [
                  Switch(
                    value: enabled,
                    activeThumbColor: BizColors.onLime,
                    activeTrackColor: BizColors.lime,
                    inactiveThumbColor: pal.textMuted,
                    inactiveTrackColor: pal.surfaceAlt,
                    onChanged: (value) async {
                      await provider.setQrAttendanceEnabled(value);
                      if (context.mounted) {
                        showBizSnack(
                          context,
                          value
                              ? 'ثبت حضور با QR فعال شد.'
                              : 'ثبت حضور با QR غیرفعال شد؛ از این پس فقط دکمهٔ دستی نمایش داده می‌شود.',
                        );
                      }
                    },
                  ),
                  Text(
                    enabled ? 'فعال' : 'غیرفعال',
                    style: vazir(
                      11.5,
                      enabled ? BizColors.limeDeep : pal.textMuted,
                      weight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}
