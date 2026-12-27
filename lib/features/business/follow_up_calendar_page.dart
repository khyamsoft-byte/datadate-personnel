import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:provider/provider.dart';

import '../../app/theme/app_palette.dart';
import '../../core/utils/fa_num.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/jalali.dart';
import 'business_models.dart';
import 'business_provider.dart';
import 'follow_ups_page.dart';
import 'widgets.dart';

/// رنگ‌های نقطه‌های تقویم روزانه (مطابق کانسپت مرحله ۵).
class _DotColors {
  const _DotColors._();
  static const followUp = Color(0xFF8FB83A);
  static const invoiceDue = Color(0xFFE8A33D);
  static const overdue = Color(0xFFD96C5F);
  static const check = Color(0xFF5B8DEF);
}

/// برنامه یک روز: پیگیری‌ها + سررسید فاکتورها + چک‌ها.
class _DayAgenda {
  const _DayAgenda({
    required this.followUps,
    required this.invoices,
    required this.checks,
  });

  final List<CustomerFollowUp> followUps;
  final List<Invoice> invoices;
  final List<BizCheck> checks;

  bool get isEmpty => followUps.isEmpty && invoices.isEmpty && checks.isEmpty;
}

/// تقویم شمسی پیگیری روزانه: ناوبری ماه، نقطه‌های رنگی پیگیری/سررسید
/// فاکتور/سررسید گذشته/چک، خلاصه ماه و برنامه روز انتخاب‌شده.
/// همه اعداد از داده واقعی [BusinessSuiteProvider] می‌آیند.
class FollowUpCalendarPage extends StatefulWidget {
  const FollowUpCalendarPage({super.key, this.autoAdd = false});

  final bool autoAdd;

  @override
  State<FollowUpCalendarPage> createState() => _FollowUpCalendarPageState();
}

class _FollowUpCalendarPageState extends State<FollowUpCalendarPage> {
  late JalaliDate _visibleMonth;
  late JalaliDate _selected;

  @override
  void initState() {
    super.initState();
    final today = JalaliDate.today();
    _visibleMonth = JalaliDate(today.year, today.month, 1);
    _selected = today;
    if (widget.autoAdd) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _addFollowUp());
    }
  }

  void _goToday() {
    final today = JalaliDate.today();
    setState(() {
      _visibleMonth = JalaliDate(today.year, today.month, 1);
      _selected = today;
    });
  }

  void _shiftMonth(int delta) {
    setState(() {
      _visibleMonth = _visibleMonth.addMonths(delta);
      // روز انتخاب‌شده داخل ماه جدید می‌ماند (با سقف طول ماه).
      final day = _selected.day > _visibleMonth.monthLength
          ? _visibleMonth.monthLength
          : _selected.day;
      _selected = JalaliDate(_visibleMonth.year, _visibleMonth.month, day);
    });
  }

  Future<void> _addFollowUp() =>
      showFollowUpFormDialog(context, initialDate: _selected.toDateTime());

  bool _sameDay(DateTime date, JalaliDate day) =>
      JalaliDate.fromDateTime(date).sameDay(day);

  bool _inVisibleMonth(DateTime date) {
    final j = JalaliDate.fromDateTime(date);
    return j.year == _visibleMonth.year && j.month == _visibleMonth.month;
  }

  _DayAgenda _agendaFor(BusinessSuiteProvider provider, JalaliDate day) {
    return _DayAgenda(
      followUps:
          provider.followUps.where((f) => _sameDay(f.scheduledAt, day)).toList()
            ..sort((a, b) => a.scheduledAt.compareTo(b.scheduledAt)),
      invoices: provider.invoicesWithDueBalance
          .where((i) => _sameDay(i.dueAt!, day))
          .toList(),
      checks: provider.checks
          .where(
            (c) => c.status == CheckStatus.pending && _sameDay(c.dueAt, day),
          )
          .toList(),
    );
  }

  /// نقطه‌های یک روز: پیگیری (سبز)، سررسید فاکتور (نارنجی)،
  /// سررسید گذشته (قرمز)، چک (آبی).
  List<Color> _dotsFor(BusinessSuiteProvider provider, JalaliDate day) {
    final today = JalaliDate.today();
    final isPast = day.isBefore(today);
    final agenda = _agendaFor(provider, day);
    final hasOverdue =
        isPast &&
        (agenda.invoices.isNotEmpty ||
            agenda.checks.isNotEmpty ||
            agenda.followUps.any((f) => f.status.isOpen));
    return [
      if (agenda.followUps.isNotEmpty && !(isPast && hasOverdue))
        _DotColors.followUp,
      if (agenda.invoices.isNotEmpty && !isPast) _DotColors.invoiceDue,
      if (hasOverdue) _DotColors.overdue,
      if (agenda.checks.isNotEmpty && !isPast) _DotColors.check,
    ];
  }

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final provider = context.watch<BusinessSuiteProvider>();
    final today = JalaliDate.today();
    final monthFollowUps = provider.followUps
        .where((f) => _inVisibleMonth(f.scheduledAt))
        .toList();
    final monthInvoiceDues = provider.invoicesWithDueBalance
        .where((i) => _inVisibleMonth(i.dueAt!))
        .toList();
    final todayFollowUps = provider.followUps
        .where((f) => _sameDay(f.scheduledAt, today))
        .length;
    final overdueInvoices = provider.invoicesWithDueBalance
        .where((i) => JalaliDate.fromDateTime(i.dueAt!).isBefore(today))
        .length;
    final successfulThisMonth = monthFollowUps
        .where((f) => f.status == FollowUpStatus.successful)
        .length;
    final agenda = _agendaFor(provider, _selected);

    return BizScaffold(
      title: 'پیگیری روزانه',
      actions: [
        _addPill('پیگیری جدید', _addFollowUp),
        IconButton(
          tooltip: 'همه پیگیری‌ها',
          onPressed: () => context.push('/follow-ups'),
          icon: HugeIcon(
            icon: HugeIcons.strokeRoundedCustomerSupport,
            color: pal.textPrimary,
            size: 22,
          ),
        ),
      ],
      body: !provider.loaded
          ? const BizSkeletonList()
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
              children: [
                BizHero(
                  title: 'خلاصه ${_visibleMonth.monthName}‌ماه',
                  trailing: const Biz3dIcon('attendance', size: 70),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        '${FaNum.ofInt(monthFollowUps.length)} پیگیری · '
                        '${FaNum.ofInt(monthInvoiceDues.length)} سررسید فاکتور',
                        style: lalezar(23, BizColors.lime),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          _heroGlassBox(
                            'امروز',
                            '${FaNum.ofInt(todayFollowUps)} پیگیری',
                            HugeIcons.strokeRoundedCall02,
                          ),
                          const SizedBox(width: 9),
                          _heroGlassBox(
                            'سررسید گذشته',
                            '${FaNum.ofInt(overdueInvoices)} فاکتور',
                            HugeIcons.strokeRoundedAlert02,
                            danger: overdueInvoices > 0,
                          ),
                          const SizedBox(width: 9),
                          _heroGlassBox(
                            'موفق این ماه',
                            '${FaNum.ofInt(successfulThisMonth)} مورد',
                            HugeIcons.strokeRoundedCheckmarkCircle02,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                _calendarCard(provider, today),
                SectionTitle(
                  _selected.sameDay(today)
                      ? 'برنامه امروز · ${_selected.weekdayName} ${FaNum.ofInt(_selected.day)} ${_selected.monthName}'
                      : 'برنامه ${_selected.weekdayName} ${FaNum.ofInt(_selected.day)} ${_selected.monthName}',
                  action: TextButton(
                    onPressed: () => context.push('/follow-ups'),
                    child: Text(
                      'همه پیگیری‌ها',
                      style: vazir(
                        12,
                        BizColors.limeDeep,
                        weight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
                if (agenda.isEmpty)
                  BizEmptyState(
                    icon3d: 'shifts',
                    title: 'برای این روز برنامه‌ای نیست',
                    message:
                        'پیگیری، سررسید فاکتور یا چکی در این روز ثبت نشده است.',
                    actionLabel: 'ثبت پیگیری برای این روز',
                    onAction: _addFollowUp,
                  )
                else
                  BizCard(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 6,
                    ),
                    child: Column(
                      children: [
                        for (final f in agenda.followUps)
                          _agendaRow(
                            icon: HugeIcons.strokeRoundedCall02,
                            title: 'تماس با ${f.customerName}',
                            subtitle:
                                '${f.tag == null ? '' : '${provider.followUpTagLabel(f.tag!)} · '}'
                                '${f.note.isEmpty ? 'پیگیری مشتری' : f.note}'
                                ' · ساعت ${Fmt.clock(f.scheduledAt)}',
                            chipLabel: f.status.label,
                            chipColor: followUpStatusColor(f.status),
                            chipIcon: followUpStatusIcon(f.status),
                            onTap: () =>
                                showFollowUpFormDialog(context, existing: f),
                            trailing: f.status.isOpen
                                ? IconButton(
                                    tooltip: 'ثبت به‌عنوان موفق',
                                    onPressed: () => provider.setFollowUpStatus(
                                      f.id,
                                      FollowUpStatus.successful,
                                    ),
                                    icon: const HugeIcon(
                                      icon: HugeIcons
                                          .strokeRoundedCheckmarkCircle02,
                                      color: BizColors.limeDeep,
                                      size: 21,
                                    ),
                                  )
                                : null,
                          ),
                        for (final inv in agenda.invoices)
                          _agendaRow(
                            icon: HugeIcons.strokeRoundedInvoice01,
                            title: 'سررسید فاکتور ${inv.customerName}',
                            subtitle:
                                'فاکتور ${FaNum.convert(inv.number)} · مانده '
                                '${Fmt.money(inv.remaining)}'
                                '${_selected.isBefore(today)
                                    ? ' · سررسید گذشته'
                                    : _selected.sameDay(today)
                                    ? ' · امروز'
                                    : ''}',
                            chipLabel: _selected.isBefore(today)
                                ? 'سررسید گذشته'
                                : 'سررسید',
                            chipColor: _selected.isBefore(today)
                                ? pal.danger
                                : _DotColors.invoiceDue,
                            chipIcon: HugeIcons.strokeRoundedCalendar03,
                            onTap: () =>
                                context.push('/invoices/${inv.id}/edit'),
                          ),
                        for (final check in agenda.checks)
                          _agendaRow(
                            icon: HugeIcons.strokeRoundedBanknote,
                            title:
                                'چک ${check.direction.label}'
                                '${check.customerName.isEmpty ? '' : ' ${check.customerName}'}',
                            subtitle:
                                '${Fmt.money(check.amount)}'
                                '${check.bank.isEmpty ? '' : ' · بانک ${check.bank}'}'
                                ' · ${JalaliDate.fromDateTime(check.dueAt).short}',
                            chipLabel: check.isOverdue ? 'گذشته' : 'چک',
                            chipColor: check.isOverdue
                                ? pal.danger
                                : _DotColors.check,
                            chipIcon: HugeIcons.strokeRoundedMoney01,
                            onTap: () => context.push('/checks'),
                          ),
                      ],
                    ),
                  ),
              ],
            ),
    );
  }

  Widget _addPill(String label, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(99),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFFD2F47E), Color(0xFF9DBE3F)],
          ),
          borderRadius: BorderRadius.circular(99),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const HugeIcon(
              icon: HugeIcons.strokeRoundedAdd01,
              color: BizColors.onLime,
              size: 15,
            ),
            const SizedBox(width: 4),
            Text(
              label,
              style: vazir(12, BizColors.onLime, weight: FontWeight.w800),
            ),
          ],
        ),
      ),
    );
  }

  Widget _heroGlassBox(
    String label,
    String value,
    List<List<dynamic>> icon, {
    bool danger = false,
  }) {
    return Expanded(
      child: GlassPanel(
        dark: true,
        radius: 16,
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                HugeIcon(
                  icon: icon,
                  color: danger ? const Color(0xFFFF9D9D) : BizColors.lime,
                  size: 15,
                ),
                const SizedBox(width: 5),
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerRight,
                    child: Text(
                      label,
                      maxLines: 1,
                      style: vazir(10.5, Colors.white.withValues(alpha: .65)),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerRight,
              child: Text(
                value,
                maxLines: 1,
                style: vazir(
                  15,
                  danger ? const Color(0xFFFFB4B4) : Colors.white,
                  weight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _calendarCard(BusinessSuiteProvider provider, JalaliDate today) {
    final pal = context.pal;
    final first = JalaliDate(_visibleMonth.year, _visibleMonth.month, 1);
    final leading = first.weekday; // ۰ = شنبه
    final cells = <JalaliDate?>[
      for (var i = 0; i < leading; i++) null,
      for (var d = 1; d <= first.monthLength; d++)
        JalaliDate(first.year, first.month, d),
    ];
    while (cells.length % 7 != 0) {
      cells.add(null);
    }

    return BizCard(
      glass: true,
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              _monthButton(
                icon: HugeIcons.strokeRoundedArrowRight01,
                tooltip: 'ماه قبل',
                onTap: () => _shiftMonth(-1),
              ),
              Expanded(
                child: Text(
                  '${_visibleMonth.monthName} ${FaNum.ofInt(_visibleMonth.year)}',
                  textAlign: TextAlign.center,
                  style: lalezar(19, pal.textPrimary),
                ),
              ),
              BizChip(
                label: 'امروز',
                icon: HugeIcons.strokeRoundedCalendar03,
                color: BizColors.limeDeep,
                selected:
                    _visibleMonth.year == today.year &&
                    _visibleMonth.month == today.month &&
                    _selected.sameDay(today),
                onTap: _goToday,
              ),
              const SizedBox(width: 8),
              _monthButton(
                icon: HugeIcons.strokeRoundedArrowLeft01,
                tooltip: 'ماه بعد',
                onTap: () => _shiftMonth(1),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              for (final name in JalaliDate.weekdayNames)
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      name,
                      style: vazir(
                        10.5,
                        pal.textMuted,
                        weight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          for (var week = 0; week < cells.length ~/ 7; week++)
            Row(
              children: [
                for (var i = 0; i < 7; i++)
                  _dayCell(provider, cells[week * 7 + i], today),
              ],
            ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 14,
            runSpacing: 6,
            alignment: WrapAlignment.center,
            children: [
              _legend(
                _DotColors.followUp,
                'پیگیری',
                HugeIcons.strokeRoundedCall02,
              ),
              _legend(
                _DotColors.invoiceDue,
                'سررسید فاکتور',
                HugeIcons.strokeRoundedInvoice01,
              ),
              _legend(
                _DotColors.overdue,
                'گذشته',
                HugeIcons.strokeRoundedAlert02,
              ),
              _legend(_DotColors.check, 'چک', HugeIcons.strokeRoundedBanknote),
            ],
          ),
        ],
      ),
    );
  }

  Widget _monthButton({
    required List<List<dynamic>> icon,
    required String tooltip,
    required VoidCallback onTap,
  }) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(99),
        child: Container(
          width: 38,
          height: 38,
          decoration: const BoxDecoration(
            color: BizColors.black,
            shape: BoxShape.circle,
          ),
          alignment: Alignment.center,
          child: HugeIcon(icon: icon, color: BizColors.lime, size: 19),
        ),
      ),
    );
  }

  Widget _dayCell(
    BusinessSuiteProvider provider,
    JalaliDate? day,
    JalaliDate today,
  ) {
    if (day == null) return const Expanded(child: SizedBox(height: 43));
    final pal = context.pal;
    final selected = day.sameDay(_selected);
    final isToday = day.sameDay(today);
    final dots = _dotsFor(provider, day);
    final hasOverdue = dots.contains(_DotColors.overdue);
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.all(2.5),
        child: InkWell(
          onTap: () => setState(() => _selected = day),
          borderRadius: BorderRadius.circular(14),
          child: Container(
            height: 38,
            decoration: BoxDecoration(
              color: selected
                  ? BizColors.black
                  : hasOverdue
                  ? pal.danger.withValues(alpha: .1)
                  : isToday
                  ? BizColors.lime.withValues(alpha: .22)
                  : pal.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: selected
                    ? BizColors.black
                    : isToday
                    ? BizColors.limeDeep
                    : pal.border.withValues(alpha: .6),
                width: isToday && !selected ? 1.6 : 1,
              ),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  FaNum.ofInt(day.day),
                  style: vazir(
                    13.5,
                    selected
                        ? BizColors.lime
                        : hasOverdue
                        ? pal.danger
                        : pal.textPrimary,
                    weight: FontWeight.w800,
                  ),
                ),
                SizedBox(
                  height: 8,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      for (final color in dots.take(4))
                        Container(
                          width: 6,
                          height: 6,
                          margin: const EdgeInsets.symmetric(horizontal: 1.5),
                          decoration: BoxDecoration(
                            color: color,
                            shape: BoxShape.circle,
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _legend(Color color, String label, List<List<dynamic>> icon) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        HugeIcon(icon: icon, color: color, size: 14),
        const SizedBox(width: 4),
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Text(label, style: vazir(11, context.pal.textSecondary)),
      ],
    );
  }

  Widget _agendaRow({
    required List<List<dynamic>> icon,
    required String title,
    required String subtitle,
    required String chipLabel,
    required Color chipColor,
    required List<List<dynamic>> chipIcon,
    required VoidCallback onTap,
    Widget? trailing,
  }) {
    final pal = context.pal;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 9),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: BizColors.black,
                borderRadius: BorderRadius.circular(14),
              ),
              alignment: Alignment.center,
              child: HugeIcon(icon: icon, color: BizColors.lime, size: 21),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: vazir(
                      13.5,
                      pal.textPrimary,
                      weight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: vazir(11.5, pal.textSecondary),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            BizChip(label: chipLabel, icon: chipIcon, color: chipColor),
            ?trailing,
          ],
        ),
      ),
    );
  }
}
