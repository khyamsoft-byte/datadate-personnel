import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:provider/provider.dart';

import '../../../../app/theme/app_palette.dart';
import '../../../../core/motion/app_motion.dart';
import '../../../../core/responsive/app_shell.dart';
import '../../../../core/widgets/app_top_bar.dart';
import '../../../../core/widgets/glass_search_bar.dart';
import '../../../settings/presentation/providers/settings_provider.dart';
import '../../../../core/utils/fa_num.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/utils/jalali.dart';
import '../../../business/business_models.dart';
import '../../../business/widgets.dart'
    show BlackGlassContainer, ClearGlassCircle, GlassPanel;
import '../providers/dashboard_provider.dart';

const _black = Color(0xFF141416);
const _lime = Color(0xFFBFE35C);
const _limeDeep = Color(0xFF5C7A1E);

/// پیشخوان دیتادیت — مطابق کانسپت تأییدشده، با دادهٔ واقعی.
class DashboardPage extends StatelessWidget {
  const DashboardPage({super.key});

  @override
  Widget build(BuildContext context) {
    final dashboard = context.watch<DashboardProvider>();
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        bottom: false,
        child: !dashboard.loaded
            ? _LoadingOrError(dashboard: dashboard)
            : LayoutBuilder(
                builder: (context, constraints) {
                  final wide = constraints.maxWidth >= 860;
                  final hPad = wide ? 28.0 : 16.0;
                  return SingleChildScrollView(
                    padding: EdgeInsets.fromLTRB(
                      hPad,
                      14,
                      hPad,
                      wide ? 36 : 124,
                    ),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 1180),
                        child: _DashboardBody(dashboard: dashboard, wide: wide),
                      ),
                    ),
                  );
                },
              ),
      ),
    );
  }
}

class _LoadingOrError extends StatelessWidget {
  const _LoadingOrError({required this.dashboard});
  final DashboardProvider dashboard;

  @override
  Widget build(BuildContext context) {
    final error = dashboard.loadError;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Image.asset('assets/icons3d/dashboard.png', width: 72, height: 72),
            const SizedBox(height: 18),
            if (!error) ...[
              const CircularProgressIndicator(color: _limeDeep),
              const SizedBox(height: 16),
              Text(
                'در حال بارگذاری پیشخوان…',
                style: TextStyle(fontSize: 14, color: context.pal.textMuted),
              ),
            ] else ...[
              Text(
                'بارگذاری داده‌های پیشخوان ناموفق بود.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: context.pal.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'اتصال یا حافظهٔ دستگاه را بررسی کنید و دوباره تلاش کنید.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12.5, color: context.pal.textMuted),
              ),
            ],
            const SizedBox(height: 18),
            FilledButton.icon(
              onPressed: dashboard.retry,
              style: FilledButton.styleFrom(
                backgroundColor: _black,
                foregroundColor: _lime,
                padding: const EdgeInsets.symmetric(
                  horizontal: 22,
                  vertical: 12,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              icon: const HugeIcon(
                icon: HugeIcons.strokeRoundedRefresh,
                size: 18,
              ),
              label: const Text('تلاش دوباره'),
            ),
          ],
        ),
      ),
    );
  }
}

class _DashboardBody extends StatelessWidget {
  const _DashboardBody({required this.dashboard, required this.wide});
  final DashboardProvider dashboard;
  final bool wide;

  @override
  Widget build(BuildContext context) {
    var index = 0;
    Widget section(Widget child) =>
        StaggeredEntrance(index: index++, child: child);

    final bento = _BentoRow(dashboard: dashboard, wide: wide);
    final overdue = _OverdueCard(dashboard: dashboard);
    final invoices = _OpenInvoices(dashboard: dashboard);
    final followUps = _FollowUps(dashboard: dashboard);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        section(_Header(dashboard: dashboard, wide: wide)),
        const SizedBox(height: 16),
        section(_Hero(dashboard: dashboard)),
        const SizedBox(height: 12),
        section(const _DatadateGlassSearchBar()),
        const SizedBox(height: 12),
        section(_PeriodChips(dashboard: dashboard)),
        const SizedBox(height: 14),
        section(const _QuickActions()),
        const SizedBox(height: 14),
        section(_KpiCard(dashboard: dashboard)),
        const SizedBox(height: 6),
        section(_Presence(dashboard: dashboard)),
        const SizedBox(height: 14),
        section(bento),
        const SizedBox(height: 14),
        if (wide)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(flex: 3, child: section(invoices)),
              const SizedBox(width: 14),
              Expanded(
                flex: 2,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    section(overdue),
                    const SizedBox(height: 14),
                    section(followUps),
                  ],
                ),
              ),
            ],
          )
        else ...[
          section(overdue),
          section(invoices),
          section(followUps),
        ],
      ],
    );
  }
}

// ------------------------------------------------------------------ هدر
class _Header extends StatelessWidget {
  const _Header({required this.dashboard, required this.wide});
  final DashboardProvider dashboard;
  final bool wide;

  @override
  Widget build(BuildContext context) {
    final name = dashboard.accountName.trim();
    final initial = name.isEmpty ? '؟' : String.fromCharCode(name.runes.first);
    return Row(
      children: [
        if (!wide) ...[
          AppBarMenuButton(
            onTap: () => ShellMenuScope.maybeOf(context)?.openDrawer(),
          ),
          const SizedBox(width: 12),
        ],
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'دیتادیت',
                style: TextStyle(
                  fontFamily: 'Lalezar',
                  fontSize: 27,
                  height: 1.1,
                  color: context.pal.brandTitle,
                ),
              ),
              Text(
                'مدیریت پرسنل و کسب‌وکار',
                style: TextStyle(fontSize: 11.5, color: context.pal.textMuted),
              ),
            ],
          ),
        ),
        const _ThemeToggleButton(),
        const SizedBox(width: 10),
        Material(
          color: _lime,
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: () => context.push('/settings'),
            child: SizedBox(
              width: 48,
              height: 48,
              child: Center(
                child: Text(
                  initial,
                  style: const TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                    color: _black,
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// دکمهٔ روز/شب روبه‌روی عنوان دیتادیت (سمت چپ هدر)؛
/// آفتاب در تم روشن و ماه در تم تاریک، با پاشش رنگ.
class _ThemeToggleButton extends StatelessWidget {
  const _ThemeToggleButton();

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsProvider>();
    final dark = context.pal.isDark;
    return Material(
      color: dark ? _lime : _black,
      shape: const CircleBorder(),
      child: InkWell(
        key: const ValueKey('dashboard-theme-toggle'),
        customBorder: const CircleBorder(),
        onTapDown: (d) => settings.setPalette(
          dark ? 'light' : 'dark',
          splashOrigin: d.globalPosition,
        ),
        child: SizedBox(
          width: 48,
          height: 48,
          child: Center(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 350),
              transitionBuilder: (child, anim) => RotationTransition(
                turns: Tween(begin: .6, end: 1.0).animate(anim),
                child: FadeTransition(opacity: anim, child: child),
              ),
              child: HugeIcon(
                key: ValueKey(dark),
                icon: dark
                    ? HugeIcons.strokeRoundedMoon01
                    : HugeIcons.strokeRoundedSun01,
                color: dark ? _black : _lime,
                size: 23,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// نوار جستجوی سراسری گلس لیکوئید زیر کانتینر اول پیشخوان؛
/// با هیرو انیمیشن به صفحهٔ جستجو می‌رود.
class _DatadateGlassSearchBar extends StatelessWidget {
  const _DatadateGlassSearchBar();

  @override
  Widget build(BuildContext context) => DatadateGlassSearchBar(
    key: const ValueKey('dashboard-glass-search'),
    onTap: () => context.push('/search'),
  );
}

// ------------------------------------------------------------------ هیرو
class _Hero extends StatelessWidget {
  const _Hero({required this.dashboard});
  final DashboardProvider dashboard;

  @override
  Widget build(BuildContext context) {
    final jalali = JalaliDate.today();
    final account = dashboard.accountName.trim();
    final greeting = (account.isEmpty || account == 'مدیر کسب‌وکار')
        ? 'سلام'
        : 'سلام ${account.split(RegExp(r'\s+')).first}';
    final salesLabel = dashboard.period == DashboardPeriod.today
        ? 'فروش امروز'
        : 'فروش ${dashboard.period.label}';
    // زبانهٔ لیمویی زیر کانتینر اول: تاریخ جلالی و خلاصهٔ امروز کسب‌وکار
    // با دادهٔ واقعی (فاکتور و فروش امروز و پرسنل حاضر).
    final summary =
        '${FaNum.ofInt(dashboard.todayInvoiceCount)} فاکتور · '
        'فروش ${_moneyShort(dashboard.todaySales.toDouble())} · '
        '${FaNum.ofInt(dashboard.presentCount)} از '
        '${FaNum.ofInt(dashboard.totalEmployees)} حاضر';
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned(
          left: 14,
          right: 14,
          bottom: 0,
          child: Container(
            key: const ValueKey('dashboard-lime-tab'),
            height: 76,
            alignment: Alignment.bottomCenter,
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
            decoration: BoxDecoration(
              color: _lime,
              borderRadius: const BorderRadius.vertical(
                bottom: Radius.circular(24),
              ),
              boxShadow: [
                BoxShadow(
                  color: _lime.withValues(alpha: .45),
                  blurRadius: 22,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: _LimeTabText(
              dateLabel: '${jalali.weekdayName} ${jalali.long}',
              summary: summary,
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(bottom: 46),
          child: BlackGlassContainer(
            radius: 28,
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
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
                            greeting,
                            style: const TextStyle(
                              fontFamily: 'Lalezar',
                              fontSize: 29,
                              height: 1.15,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${jalali.weekdayName} ${jalali.long} · خلاصه امروز کسب‌وکارت',
                            style: const TextStyle(fontSize: 12, color: _lime),
                          ),
                        ],
                      ),
                    ),
                    ClearGlassCircle(
                      size: 84,
                      child: Image.asset(
                        'assets/icons3d/dashboard.png',
                        width: 64,
                        height: 64,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    _HeroStat(
                      label: salesLabel,
                      value: dashboard.periodSales.toDouble(),
                      format: _moneyShort,
                      limeValue: true,
                    ),
                    const SizedBox(width: 10),
                    _HeroStat(
                      label: 'پرسنل حاضر',
                      value: dashboard.presentCount.toDouble(),
                      format: (v) =>
                          '${FaNum.ofInt(v.round())} از ${FaNum.ofInt(dashboard.totalEmployees)} نفر',
                    ),
                    const SizedBox(width: 10),
                    _HeroStat(
                      label: 'فاکتور باز',
                      value: dashboard.openInvoiceCount.toDouble(),
                      format: (v) => '${FaNum.ofInt(v.round())} فاکتور',
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// متن زبانهٔ لیمویی: تاریخ جلالی و ساعت زنده (هر ثانیه به‌روز می‌شود)
/// در خط اول و خلاصهٔ امروز کسب‌وکار در خط دوم.
class _LimeTabText extends StatefulWidget {
  const _LimeTabText({required this.dateLabel, required this.summary});
  final String dateLabel;
  final String summary;

  @override
  State<_LimeTabText> createState() => _LimeTabTextState();
}

class _LimeTabTextState extends State<_LimeTabText> {
  Timer? _timer;
  DateTime _now = DateTime.now();

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _now = DateTime.now());
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  String get _clock {
    String two(int v) => v.toString().padLeft(2, '0');
    return FaNum.convert(
      '${two(_now.hour)}:${two(_now.minute)}:${two(_now.second)}',
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const HugeIcon(
              icon: HugeIcons.strokeRoundedSparkles,
              size: 15,
              color: _black,
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                '${widget.dateLabel} · ساعت $_clock',
                key: const ValueKey('dashboard-lime-tab-clock'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w900,
                  color: _black,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 2),
        Text(
          widget.summary,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: Color(0xFF2E3A12),
          ),
        ),
      ],
    );
  }
}

class _HeroStat extends StatelessWidget {
  const _HeroStat({
    required this.label,
    required this.value,
    required this.format,
    this.limeValue = false,
  });

  final String label;
  final double value;
  final String Function(double) format;
  final bool limeValue;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GlassPanel(
        dark: true,
        radius: 18,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 10.5, color: Color(0xFFC9C9CE)),
            ),
            const SizedBox(height: 4),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerRight,
              child: CounterUp(
                value: value,
                format: format,
                style: TextStyle(
                  fontSize: 16.5,
                  fontWeight: FontWeight.w800,
                  color: limeValue ? _lime : Colors.white,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ------------------------------------------------------------ فیلتر دوره
class _PeriodChips extends StatelessWidget {
  _PeriodChips({required this.dashboard});
  final DashboardProvider dashboard;

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
      decoration: BoxDecoration(
        color: pal.surface,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: pal.border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: .05),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        children: [
          for (var i = 0; i < DashboardPeriod.values.length; i++) ...[
            if (i > 0) const SizedBox(width: 4),
            Expanded(
              child: _PeriodChip(
                label: DashboardPeriod.values[i].label,
                selected: dashboard.period == DashboardPeriod.values[i],
                onTap: () => dashboard.setPeriod(DashboardPeriod.values[i]),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _PeriodChip extends StatelessWidget {
  const _PeriodChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = Text(
      label,
      maxLines: 1,
      textAlign: TextAlign.center,
      style: TextStyle(
        fontSize: 12,
        fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
        color: selected ? _lime : context.pal.textMuted,
      ),
    );
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: onTap,
        child: AnimatedSwitcher(
          duration: AppMotion.fast,
          switchInCurve: Curves.easeOutBack,
          switchOutCurve: Curves.easeIn,
          transitionBuilder: (child, animation) => FadeTransition(
            opacity: animation,
            child: ScaleTransition(
              scale: Tween<double>(begin: .92, end: 1).animate(animation),
              child: child,
            ),
          ),
          child: selected
              ? BlackGlassContainer(
                  key: const ValueKey('selected-period'),
                  radius: 999,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 10,
                  ),
                  child: Center(child: text),
                )
              : Container(
                  key: const ValueKey('unselected-period'),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: context.pal.surface,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Center(child: text),
                ),
        ),
      ),
    );
  }
}

// ------------------------------------------------------------ اقدامات سریع
class _QuickActions extends StatelessWidget {
  const _QuickActions();

  @override
  Widget build(BuildContext context) {
    const items = <(String, String, String)>[
      ('فاکتور جدید', 'assets/icons3d/invoice.png', '/invoices/new'),
      ('ثبت حضور', 'assets/icons3d/attendance.png', '/attendance'),
      ('افزودن پرسنل', 'assets/icons3d/personnel.png', '/employees/new'),
      ('ثبت چک', 'assets/icons3d/payroll.png', '/checks'),
    ];
    return Row(
      children: [
        for (var i = 0; i < items.length; i++) ...[
          if (i > 0) const SizedBox(width: 10),
          Expanded(
            child: PressScale(
              onTap: () => context.push(items[i].$3),
              child: _WhiteCard(
                padding: const EdgeInsets.symmetric(
                  vertical: 14,
                  horizontal: 4,
                ),
                child: Column(
                  children: [
                    Image.asset(items[i].$2, width: 46, height: 46),
                    const SizedBox(height: 7),
                    Text(
                      items[i].$1,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: context.pal.textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

// ------------------------------------------------------------ شاخص‌های دوره
class _KpiCard extends StatelessWidget {
  const _KpiCard({required this.dashboard});
  final DashboardProvider dashboard;

  @override
  Widget build(BuildContext context) {
    final cells = <(String, double, String Function(double), Color)>[
      (
        'تعداد فاکتور',
        dashboard.periodInvoiceCount.toDouble(),
        (v) => FaNum.ofInt(v.round()),
        context.pal.textPrimary,
      ),
      ('فروش', dashboard.periodSales.toDouble(), _moneyShort, _limeDeep),
      (
        'دریافتی',
        dashboard.periodCollected.toDouble(),
        _moneyShort,
        const Color(0xFF2E7D5B),
      ),
      (
        'مانده',
        dashboard.periodRemaining.toDouble(),
        _moneyShort,
        dashboard.periodRemaining > 0
            ? const Color(0xFFC25E2E)
            : context.pal.textPrimary,
      ),
    ];
    return _WhiteCard(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'شاخص‌های ${dashboard.period.label}',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              color: context.pal.textPrimary,
            ),
          ),
          SizedBox(height: 10),
          Row(
            children: [
              for (var i = 0; i < cells.length; i++) ...[
                if (i > 0)
                  Container(width: 1, height: 38, color: context.pal.border),
                Expanded(
                  child: Column(
                    children: [
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: CounterUp(
                          value: cells[i].$2,
                          format: cells[i].$3,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: cells[i].$4,
                          ),
                        ),
                      ),
                      SizedBox(height: 3),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          cells[i].$1,
                          maxLines: 1,
                          style: TextStyle(
                            fontSize: 10,
                            color: context.pal.textMuted,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

// ------------------------------------------------------------ حضور امروز
class _Presence extends StatelessWidget {
  const _Presence({required this.dashboard});
  final DashboardProvider dashboard;

  @override
  Widget build(BuildContext context) {
    final presence = dashboard.presence;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SectionHeader(
          title: 'پرسنل حاضر امروز',
          linkLabel: 'همه پرسنل',
          onLink: () => context.go('/employees'),
        ),
        _WhiteCard(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          child: presence.isEmpty
              ? _EmptyRow(
                  icon: HugeIcons.strokeRoundedUserGroup,
                  text: dashboard.totalEmployees == 0
                      ? 'هنوز پرسنلی ثبت نشده است.'
                      : 'هنوز حضور امروز ثبت نشده است.',
                  actionLabel: dashboard.totalEmployees == 0
                      ? 'افزودن پرسنل'
                      : 'ثبت حضور',
                  onAction: () => context.push(
                    dashboard.totalEmployees == 0
                        ? '/employees/new'
                        : '/attendance',
                  ),
                )
              : SizedBox(
                  height: 84,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: presence.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 6),
                    itemBuilder: (context, i) =>
                        _PresenceAvatar(item: presence[i]),
                  ),
                ),
        ),
      ],
    );
  }
}

class _PresenceAvatar extends StatelessWidget {
  const _PresenceAvatar({required this.item});
  final PresenceItem item;

  @override
  Widget build(BuildContext context) {
    final present = item.state == PresenceState.present;
    return SizedBox(
      width: 66,
      child: Column(
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              CircleAvatar(
                radius: 24,
                backgroundColor: present
                    ? const Color(0xFFEFF6DC)
                    : const Color(0xFFF0F0EC),
                child: Text(
                  item.initial,
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: present ? _limeDeep : const Color(0xFF9A9AA2),
                  ),
                ),
              ),
              Positioned(
                bottom: 1,
                left: 1,
                child: Container(
                  width: 13,
                  height: 13,
                  decoration: BoxDecoration(
                    color: present
                        ? const Color(0xFF4CAF7D)
                        : const Color(0xFFC9C9CE),
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 2.5),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            present ? item.firstName : '${item.firstName} · مرخصی',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 10.5, color: Color(0xFF55555E)),
          ),
        ],
      ),
    );
  }
}

// ------------------------------------------------------------ بنتو: هفته + چک
class _BentoRow extends StatelessWidget {
  const _BentoRow({required this.dashboard, required this.wide});
  final DashboardProvider dashboard;
  final bool wide;

  @override
  Widget build(BuildContext context) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            flex: wide ? 3 : 11,
            child: _WeekChart(dashboard: dashboard),
          ),
          const SizedBox(width: 12),
          Expanded(
            flex: wide ? 2 : 9,
            child: _ChecksCard(dashboard: dashboard),
          ),
        ],
      ),
    );
  }
}

class _WeekChart extends StatelessWidget {
  const _WeekChart({required this.dashboard});
  final DashboardProvider dashboard;

  @override
  Widget build(BuildContext context) {
    final days = dashboard.weekSales;
    final maxTotal = days
        .fold<num>(0, (m, d) => d.total > m ? d.total : m)
        .toDouble();
    final counts = dashboard.paymentStatusCounts;
    final statusTotal = counts.paid + counts.partial + counts.unpaid;
    return _WhiteCard(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'فروش هفته',
            style: TextStyle(fontSize: 11.5, color: context.pal.textMuted),
          ),
          const SizedBox(height: 3),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerRight,
            child: CounterUp(
              value: dashboard.weekSalesTotal.toDouble(),
              format: (v) => Fmt.compactMoney(v),
              style: TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.w800,
                color: context.pal.textPrimary,
              ),
            ),
          ),
          const SizedBox(height: 14),
          SizedBox(
            height: 86,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (var i = 0; i < days.length; i++) ...[
                  if (i > 0) const SizedBox(width: 7),
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        _ChartBar(
                          fraction: maxTotal <= 0
                              ? 0
                              : (days[i].total / maxTotal).toDouble(),
                          highlighted:
                              days[i].isToday ||
                              days[i].total == maxTotal && maxTotal > 0,
                          index: i,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          days[i].dayLetter,
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: days[i].isToday
                                ? FontWeight.w800
                                : FontWeight.w500,
                            color: days[i].isToday
                                ? (context.pal.isDark ? _lime : _limeDeep)
                                : context.pal.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
          SizedBox(height: 14),
          Divider(height: 1, color: context.pal.border),
          SizedBox(height: 10),
          Text(
            'وضعیت پرداخت ${dashboard.period.label}',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: context.pal.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          _StatusBar(
            label: 'پرداخت‌شده',
            count: counts.paid,
            fraction: statusTotal == 0 ? 0 : counts.paid / statusTotal,
            color: const Color(0xFF4CAF7D),
          ),
          _StatusBar(
            label: 'نیمه‌پرداخت',
            count: counts.partial,
            fraction: statusTotal == 0 ? 0 : counts.partial / statusTotal,
            color: const Color(0xFFE8A33D),
          ),
          _StatusBar(
            label: 'پرداخت‌نشده',
            count: counts.unpaid,
            fraction: statusTotal == 0 ? 0 : counts.unpaid / statusTotal,
            color: const Color(0xFFD96C5F),
          ),
        ],
      ),
    );
  }
}

class _ChartBar extends StatelessWidget {
  const _ChartBar({
    required this.fraction,
    required this.highlighted,
    required this.index,
  });

  final double fraction;
  final bool highlighted;
  final int index;

  @override
  Widget build(BuildContext context) {
    const maxHeight = 62.0;
    final target = 7 + (maxHeight - 7) * fraction.clamp(0, 1);
    Widget bar(double height) => Container(
      height: height,
      decoration: BoxDecoration(
        gradient: highlighted
            ? const LinearGradient(
                colors: [Color(0xFFD2F47E), Color(0xFF9DBE3F)],
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
              )
            : null,
        color: highlighted ? null : const Color(0xFFE6EDCE),
        borderRadius: BorderRadius.circular(7),
      ),
    );
    if (AppMotion.reduced(context)) return bar(target);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 7, end: target),
      duration: Duration(milliseconds: 650 + index * 70),
      curve: Curves.easeOutCubic,
      builder: (context, height, _) => bar(height),
    );
  }
}

class _StatusBar extends StatelessWidget {
  const _StatusBar({
    required this.label,
    required this.count,
    required this.fraction,
    required this.color,
  });

  final String label;
  final int count;
  final double fraction;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          SizedBox(
            width: 74,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerRight,
              child: Text(
                label,
                maxLines: 1,
                style: TextStyle(fontSize: 10.5, color: context.pal.textMuted),
              ),
            ),
          ),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: LinearProgressIndicator(
                value: fraction.clamp(0, 1),
                minHeight: 7,
                backgroundColor: context.pal.surfaceAlt,
                valueColor: AlwaysStoppedAnimation(color),
              ),
            ),
          ),
          SizedBox(width: 8),
          Text(
            FaNum.ofInt(count),
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              color: context.pal.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}

class _ChecksCard extends StatelessWidget {
  const _ChecksCard({required this.dashboard});
  final DashboardProvider dashboard;

  @override
  Widget build(BuildContext context) {
    final checks = dashboard.upcomingChecks;
    return PressScale(
      onTap: () => context.push('/checks'),
      child: BlackGlassContainer(
        radius: 24,
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'چک‌های نزدیک',
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: _lime,
              ),
            ),
            const SizedBox(height: 3),
            CounterUp(
              value: checks.length.toDouble(),
              format: (v) => '${FaNum.ofInt(v.round())} چک',
              style: const TextStyle(
                fontSize: 21,
                fontWeight: FontWeight.w800,
                color: Colors.white,
              ),
            ),
            if (checks.isNotEmpty) ...[
              const SizedBox(height: 2),
              Text(
                'جمع نزدیک و گذشته: ${Fmt.money(dashboard.upcomingChecksTotal)}'
                '${dashboard.overdueChecksCount > 0 ? ' · ${FaNum.ofInt(dashboard.overdueChecksCount)} سررسیدگذشته' : ''}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: dashboard.overdueChecksCount > 0
                      ? const Color(0xFFFF9D9D)
                      : Colors.white60,
                ),
              ),
            ],
            const SizedBox(height: 12),
            if (checks.isEmpty)
              const Expanded(
                child: Align(
                  alignment: Alignment.topRight,
                  child: Text(
                    'چکی نزدیک سررسید نیست.',
                    style: TextStyle(fontSize: 11.5, color: Colors.white60),
                  ),
                ),
              )
            else
              for (final check in checks.take(3))
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          JalaliDate.fromDateTime(check.dueAt).relativeLabel(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12,
                            color: Colors.white,
                          ),
                        ),
                      ),
                      Text(
                        _shortAmount(check.amount),
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: Colors.white70,
                        ),
                      ),
                    ],
                  ),
                ),
            const Spacer(),
            const Row(
              children: [
                Text(
                  'همه چک‌ها',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: _lime,
                  ),
                ),
                SizedBox(width: 4),
                HugeIcon(
                  icon: HugeIcons.strokeRoundedArrowLeft01,
                  color: _lime,
                  size: 15,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  static String _shortAmount(num amount) {
    if (amount >= 1000000) {
      final v = amount / 1000000;
      final text = v.toStringAsFixed(v.truncateToDouble() == v ? 0 : 1);
      return '${FaNum.convert(text.replaceAll('.', '٫'))} م';
    }
    return Fmt.compactMoneyShort(amount);
  }
}

// ------------------------------------------------------------ سررسیدگذشته
class _OverdueCard extends StatelessWidget {
  const _OverdueCard({required this.dashboard});
  final DashboardProvider dashboard;

  @override
  Widget build(BuildContext context) {
    final overdue = dashboard.overdueInvoices;
    final hasOverdue = overdue.isNotEmpty;
    return PressScale(
      onTap: () => context.push('/invoices'),
      child: _WhiteCard(
        padding: EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        // ته‌رنگ لیمویی ملایم روی کل باکس سررسیدهای گذشته، در هر دو تم.
        tint: _lime.withValues(alpha: context.pal.isDark ? 0.16 : 0.22),
        borderColor: _lime.withValues(alpha: context.pal.isDark ? 0.55 : 0.7),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: hasOverdue
                    ? const Color(0xFFF9E7E3)
                    : const Color(0xFFE2F2E6),
                shape: BoxShape.circle,
              ),
              child: HugeIcon(
                icon: hasOverdue
                    ? HugeIcons.strokeRoundedAlertCircle
                    : HugeIcons.strokeRoundedCheckmarkCircle01,
                color: hasOverdue
                    ? const Color(0xFFC0392B)
                    : const Color(0xFF2E7D5B),
                size: 22,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'فاکتورهای سررسیدگذشته',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: context.pal.textPrimary,
                    ),
                  ),
                  SizedBox(height: 3),
                  Text(
                    hasOverdue
                        ? '${FaNum.ofInt(overdue.length)} فاکتور · مانده ${Fmt.compactMoney(dashboard.overdueRemaining)}'
                        : 'فاکتور سررسیدگذشته‌ای ندارید.',
                    style: TextStyle(
                      fontSize: 11.5,
                      color: context.pal.textMuted,
                    ),
                  ),
                ],
              ),
            ),
            HugeIcon(
              icon: HugeIcons.strokeRoundedArrowLeft01,
              color: context.pal.textMuted,
              size: 18,
            ),
          ],
        ),
      ),
    );
  }
}

// ------------------------------------------------------------ فاکتورهای باز
class _OpenInvoices extends StatelessWidget {
  const _OpenInvoices({required this.dashboard});
  final DashboardProvider dashboard;

  @override
  Widget build(BuildContext context) {
    final invoices = dashboard.openInvoices;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SectionHeader(
          title: 'فاکتورهای باز',
          linkLabel: 'همه فاکتورها',
          onLink: () => context.go('/invoices'),
        ),
        _WhiteCard(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          child: invoices.isEmpty
              ? Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: _EmptyRow(
                    icon: HugeIcons.strokeRoundedInvoice01,
                    text: 'فاکتور بازی وجود ندارد.',
                    actionLabel: 'فاکتور جدید',
                    onAction: () => context.push('/invoices/new'),
                  ),
                )
              : Column(
                  children: [
                    for (var i = 0; i < invoices.length && i < 5; i++) ...[
                      if (i > 0) Divider(height: 1, color: context.pal.border),
                      _InvoiceRow(invoice: invoices[i]),
                    ],
                  ],
                ),
        ),
      ],
    );
  }
}

class _InvoiceRow extends StatelessWidget {
  const _InvoiceRow({required this.invoice});
  final Invoice invoice;

  @override
  Widget build(BuildContext context) {
    final partial = invoice.effectiveStatus == InvoiceStatus.partial;
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: () => context.push('/invoices/${invoice.id}/edit'),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 11),
        child: Row(
          children: [
            Image.asset('assets/icons3d/invoice.png', width: 42, height: 42),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    invoice.customerName.trim().isEmpty
                        ? 'مشتری بدون نام'
                        : invoice.customerName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                      color: context.pal.textPrimary,
                    ),
                  ),
                  SizedBox(height: 3),
                  Text(
                    'فاکتور ${FaNum.convert(invoice.number)} · مانده ${Fmt.compactMoney(invoice.remaining)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
                      color: context.pal.textMuted,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: partial
                    ? const Color(0xFFFBF0DC)
                    : const Color(0xFFF9E7E3),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                partial ? 'نیمه‌پرداخت' : 'پرداخت‌نشده',
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  color: partial
                      ? const Color(0xFF9A6B14)
                      : const Color(0xFFB03A2E),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ------------------------------------------------------------ پیگیری‌ها
class _FollowUps extends StatelessWidget {
  const _FollowUps({required this.dashboard});
  final DashboardProvider dashboard;

  @override
  Widget build(BuildContext context) {
    final upcoming = dashboard.upcomingFollowUps;
    final latest = dashboard.latestFollowUps;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SectionHeader(
          title: 'پیگیری مشتری‌ها',
          linkLabel: 'همه پیگیری‌ها',
          onLink: () => context.push('/follow-ups'),
        ),
        _WhiteCard(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
          child: upcoming.isEmpty && latest.isEmpty
              ? Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: _EmptyRow(
                    icon: HugeIcons.strokeRoundedCustomerSupport,
                    text: 'پیگیری ثبت‌شده‌ای وجود ندارد.',
                    actionLabel: 'ثبت پیگیری',
                    onAction: () => context.push('/follow-ups'),
                  ),
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (upcoming.isNotEmpty) ...[
                      const Text(
                        'پیش رو در ۱۴ روز آینده',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: _limeDeep,
                        ),
                      ),
                      SizedBox(height: 4),
                      for (final item in upcoming.take(3))
                        _FollowUpRow(item: item),
                    ],
                    if (latest.isNotEmpty) ...[
                      if (upcoming.isNotEmpty)
                        Divider(height: 18, color: context.pal.border),
                      Text(
                        'آخرین پیگیری‌ها',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: context.pal.textMuted,
                        ),
                      ),
                      const SizedBox(height: 4),
                      for (final item in latest) _FollowUpRow(item: item),
                    ],
                  ],
                ),
        ),
      ],
    );
  }
}

class _FollowUpRow extends StatelessWidget {
  const _FollowUpRow({required this.item});
  final CustomerFollowUp item;

  @override
  Widget build(BuildContext context) {
    final jalali = JalaliDate.fromDateTime(item.scheduledAt);
    final initial = item.customerName.trim().isEmpty
        ? '؟'
        : String.fromCharCode(item.customerName.trim().runes.first);
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () => context.push('/follow-ups'),
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            CircleAvatar(
              radius: 19,
              backgroundColor: context.pal.purpleSoft,
              child: Text(
                initial,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: _limeDeep,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.customerName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: context.pal.textPrimary,
                    ),
                  ),
                  SizedBox(height: 2),
                  Text(
                    '${jalali.relativeLabel()} ${jalali.short} · ${Fmt.clock(item.scheduledAt)}',
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: 10.5,
                      color: context.pal.textMuted,
                    ),
                  ),
                ],
              ),
            ),
            _FollowUpChip(status: item.status),
          ],
        ),
      ),
    );
  }
}

class _FollowUpChip extends StatelessWidget {
  const _FollowUpChip({required this.status});
  final FollowUpStatus status;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (status) {
      FollowUpStatus.pending => (
        const Color(0xFFFBF0DC),
        const Color(0xFF9A6B14),
      ),
      FollowUpStatus.successful => (
        const Color(0xFFE2F2E6),
        const Color(0xFF2E7D5B),
      ),
      FollowUpStatus.unsuccessful => (
        const Color(0xFFF9E7E3),
        const Color(0xFFB03A2E),
      ),
      FollowUpStatus.followUp => (const Color(0xFFEFF6DC), _limeDeep),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        status.label,
        style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: fg),
      ),
    );
  }
}

// ------------------------------------------------------------ اجزای مشترک
class _WhiteCard extends StatelessWidget {
  const _WhiteCard({
    required this.child,
    this.padding,
    this.borderColor,
    this.tint,
  });

  final Widget child;
  final EdgeInsets? padding;
  final Color? borderColor;
  final Color? tint;

  @override
  Widget build(BuildContext context) {
    // کارت‌های پیشخوان (KPI، اقدام سریع، بنتو، لیست‌ها) لیکوئید گلس‌اند؛
    // رنگ شیری نیمه‌شفاف خوانایی متن تیره را حفظ می‌کند.
    final panel = GlassPanel(
      radius: 24,
      padding: padding ?? const EdgeInsets.all(16),
      tint:
          tint ??
          (borderColor == null
              ? (context.pal.isDark
                    ? context.pal.surface.withValues(alpha: 0.88)
                    : Colors.white.withValues(alpha: 0.66))
              : borderColor!.withValues(alpha: 0.35)),
      child: child,
    );
    if (tint == null || borderColor == null) return panel;
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: borderColor!, width: 1.2),
      ),
      child: panel,
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    required this.title,
    required this.linkLabel,
    required this.onLink,
  });

  final String title;
  final String linkLabel;
  final VoidCallback onLink;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 14, 2, 9),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: context.pal.textPrimary,
              ),
            ),
          ),
          InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: onLink,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
              child: Text(
                linkLabel,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: _limeDeep,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyRow extends StatelessWidget {
  const _EmptyRow({
    required this.icon,
    required this.text,
    required this.actionLabel,
    required this.onAction,
  });

  final List<List<dynamic>> icon;
  final String text;
  final String actionLabel;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            color: context.pal.surfaceAlt,
            shape: BoxShape.circle,
          ),
          child: HugeIcon(icon: icon, color: context.pal.textMuted, size: 20),
        ),
        SizedBox(width: 11),
        Expanded(
          child: Text(
            text,
            style: TextStyle(fontSize: 12.5, color: context.pal.textMuted),
          ),
        ),
        TextButton(
          onPressed: onAction,
          style: TextButton.styleFrom(foregroundColor: _limeDeep),
          child: Text(
            actionLabel,
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
          ),
        ),
      ],
    );
  }
}

/// مبلغ خلاصه؛ صفر با واحد نمایش داده می‌شود تا خوانا باشد.
String _moneyShort(double value) =>
    value == 0 ? '۰ تومان' : Fmt.compactMoneyShort(value);
