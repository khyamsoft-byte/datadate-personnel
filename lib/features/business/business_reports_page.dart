import 'dart:math' as math;
import 'dart:typed_data';

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:provider/provider.dart';

import '../../app/theme/app_palette.dart';
import '../../core/utils/fa_num.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/jalali.dart';
import '../../data/local/app_database.dart';
import '../../data/models/employee.dart';
import 'business_provider.dart';
import 'invoice_pdf.dart';
import 'report_export_filters.dart';
import 'widgets.dart';

/// گزارش‌های کسب‌وکار: فروش، حقوق، حضور؛ نمودار میله‌ای متحرک و خروجی CSV و Excel (xlsx).
class BusinessReportsPage extends StatefulWidget {
  const BusinessReportsPage({super.key});

  @override
  State<BusinessReportsPage> createState() => _BusinessReportsPageState();
}

class _BusinessReportsPageState extends State<BusinessReportsPage> {
  ReportExportType _exportType = ReportExportType.all;
  ReportExportRange _exportRange = ReportExportRange.all;

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final provider = context.watch<BusinessSuiteProvider>();
    final db = context.watch<AppDatabase>();

    if (!provider.loaded) {
      return const BizScaffold(title: 'گزارش‌ها', body: BizSkeletonList());
    }

    // فروش ۷ روز اخیر بر اساس تاریخ صدور فاکتور.
    final now = DateTime.now();
    final days = List.generate(
      7,
      (i) => DateTime(
        now.year,
        now.month,
        now.day,
      ).subtract(Duration(days: 6 - i)),
    );
    final salesByDay = [
      for (final day in days)
        provider.invoices
            .where(
              (inv) =>
                  inv.issuedAt.year == day.year &&
                  inv.issuedAt.month == day.month &&
                  inv.issuedAt.day == day.day,
            )
            .fold<num>(0, (s, inv) => s + inv.grandTotal),
    ];
    final maxSales = salesByDay.fold<num>(0, math.max);
    final employees = db.employees.where((e) => e.isActive).toList();
    final totalPayroll = employees.fold<num>(
      0,
      (s, e) =>
          s +
          provider
              .payrollResultFor(
                e.id,
                workWeekdays: {
                  for (final en in e.schedule.entries)
                    if (en.value.isNotEmpty) en.key,
                },
              )
              .net,
    );
    final monthAttendance = provider.attendance
        .where((e) => e.checkIn.isAfter(now.subtract(const Duration(days: 30))))
        .toList();
    final totalLate = monthAttendance.fold<int>(0, (s, e) => s + e.lateMinutes);
    final totalOvertime = monthAttendance.fold<int>(
      0,
      (s, e) => s + e.overtimeMinutes,
    );
    final pending = provider.pendingRequests.length;

    return BizScaffold(
      title: 'گزارش‌های کسب‌وکار',
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 124),
        children: [
          const BizHero(
            title: 'نمای کلی کسب‌وکار',
            subtitle: 'فروش، حقوق و حضور در یک نگاه',
            trailing: Biz3dIcon('reports-hero', size: 96),
          ),
          const SizedBox(height: 14),
          // ردیف‌های ثابت به‌جای GridView تودرتو: GridView با shrinkWrap
          // داخل ListView روی بعضی گوشی‌ها ارتفاع رزروشدهٔ اضافه می‌ساخت و
          // بین کارت‌ها و نمودار فضای خالی بزرگ می‌ماند.
          _statRow(
            context,
            _stat(context, 'فروش کل', provider.totalSales, money: true),
            _stat(context, 'دریافت‌شده', provider.totalCollected, money: true),
          ),
          const SizedBox(height: 10),
          _statRow(
            context,
            _stat(context, 'مانده طلب', provider.totalReceivable, money: true),
            _stat(context, 'جمع حقوق خالص', totalPayroll, money: true),
          ),
          const SizedBox(height: 10),
          _statRow(
            context,
            _stat(context, 'تأخیر ۳۰ روز (دقیقه)', totalLate),
            _stat(context, 'اضافه‌کاری ۳۰ روز (دقیقه)', totalOvertime),
          ),
          const SectionTitle('فروش ۷ روز اخیر'),
          BizCard(
            child: provider.invoices.isEmpty
                ? const BizEmptyState(
                    icon3d: 'reports',
                    title: 'داده فروشی برای نمودار نیست',
                    message:
                        'با صدور اولین فاکتور، نمودار فروش اینجا ساخته می‌شود.',
                  )
                : SizedBox(
                    height: 184,
                    child: BarChart(
                      BarChartData(
                        maxY: maxSales <= 0 ? 1 : maxSales * 1.2,
                        minY: 0,
                        alignment: BarChartAlignment.spaceAround,
                        gridData: FlGridData(
                          show: true,
                          horizontalInterval: maxSales <= 0 ? 1 : maxSales / 3,
                          drawVerticalLine: false,
                          getDrawingHorizontalLine: (_) =>
                              FlLine(color: pal.border, strokeWidth: .7),
                        ),
                        borderData: FlBorderData(show: false),
                        titlesData: FlTitlesData(
                          topTitles: const AxisTitles(
                            sideTitles: SideTitles(showTitles: false),
                          ),
                          rightTitles: const AxisTitles(
                            sideTitles: SideTitles(showTitles: false),
                          ),
                          leftTitles: AxisTitles(
                            sideTitles: SideTitles(
                              showTitles: true,
                              reservedSize: 46,
                              getTitlesWidget: (value, _) => Text(
                                Fmt.compactMoneyShort(value),
                                style: vazir(9.5, pal.textMuted),
                              ),
                            ),
                          ),
                          bottomTitles: AxisTitles(
                            sideTitles: SideTitles(
                              showTitles: true,
                              getTitlesWidget: (value, _) {
                                final i = value.toInt();
                                if (i < 0 || i >= days.length) {
                                  return const SizedBox.shrink();
                                }
                                final j = JalaliDate.fromDateTime(days[i]);
                                return Padding(
                                  padding: const EdgeInsets.only(top: 6),
                                  child: Text(
                                    JalaliDate.weekdayShortNames[j.weekday],
                                    style: vazir(
                                      11,
                                      pal.textSecondary,
                                      weight: FontWeight.w700,
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                        ),
                        barTouchData: BarTouchData(
                          touchTooltipData: BarTouchTooltipData(
                            getTooltipColor: (_) => BizColors.black,
                            getTooltipItem: (group, _, rod, _) =>
                                BarTooltipItem(
                                  Fmt.money(rod.toY),
                                  vazir(
                                    12,
                                    BizColors.lime,
                                    weight: FontWeight.w800,
                                  ),
                                ),
                          ),
                        ),
                        barGroups: [
                          for (var i = 0; i < days.length; i++)
                            BarChartGroupData(
                              x: i,
                              barRods: [
                                BarChartRodData(
                                  toY: salesByDay[i].toDouble(),
                                  width: 18,
                                  borderRadius: const BorderRadius.vertical(
                                    top: Radius.circular(8),
                                  ),
                                  gradient: const LinearGradient(
                                    colors: [
                                      BizColors.limeDeep,
                                      BizColors.lime,
                                    ],
                                    begin: Alignment.bottomCenter,
                                    end: Alignment.topCenter,
                                  ),
                                ),
                              ],
                            ),
                        ],
                      ),
                      duration: const Duration(milliseconds: 700),
                      curve: Curves.easeOutCubic,
                    ),
                  ),
          ),
          const SectionTitle('ترکیب دریافت‌ها'),
          BizCard(child: _collectionDonut(context, provider)),
          const SectionTitle('خلاصه عملیاتی'),
          BizCard(
            child: Column(
              children: [
                _line(
                  context,
                  'تعداد فاکتور',
                  FaNum.ofInt(provider.invoices.length),
                ),
                _overdueLine(
                  context,
                  FaNum.ofInt(
                    provider.invoices.where((i) => i.isOverdue).length,
                  ),
                ),
                _line(
                  context,
                  'حضور امروز',
                  FaNum.ofInt(
                    provider.todayEntries.where((e) => e.isOpen).length,
                  ),
                ),
                _line(context, 'درخواست‌های در انتظار', FaNum.ofInt(pending)),
                _line(context, 'پرسنل فعال', FaNum.ofInt(employees.length)),
              ],
            ),
          ),
          const SectionTitle('خروجی گزارش‌ها (CSV و Excel)'),
          _exportFilters(context),
          const SizedBox(height: 12),
          BizCard(child: _exportRows(context, provider, employees)),
        ],
      ),
    );
  }

  Widget _exportFilters(BuildContext context) {
    final pal = context.pal;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'نوع خروجی',
          style: vazir(12.5, pal.textSecondary, weight: FontWeight.w800),
        ),
        const SizedBox(height: 7),
        ChipFilterRow(
          children: [
            for (final type in ReportExportType.values)
              _filterTab(
                context,
                label: type.label,
                selected: _exportType == type,
                onTap: () => setState(() => _exportType = type),
              ),
          ],
        ),
        const SizedBox(height: 12),
        Text(
          'بازه زمانی',
          style: vazir(12.5, pal.textSecondary, weight: FontWeight.w800),
        ),
        const SizedBox(height: 7),
        ChipFilterRow(
          children: [
            for (final range in ReportExportRange.values)
              _filterTab(
                context,
                label: range.label,
                selected: _exportRange == range,
                onTap: () => setState(() => _exportRange = range),
              ),
          ],
        ),
        const SizedBox(height: 7),
        Text(
          '«این هفته» یعنی ۷ روز اخیر با امروز و «این ماه» یعنی ماه شمسی جاری.',
          style: vazir(11, pal.textMuted),
        ),
      ],
    );
  }

  Widget _filterTab(
    BuildContext context, {
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    final pal = context.pal;
    final background = selected
        ? (pal.isDark ? BizColors.lime : BizColors.blackGlass)
        : Colors.transparent;
    final foreground = selected
        ? (pal.isDark ? Colors.white : BizColors.lime)
        : pal.textSecondary;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(99),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: background,
            borderRadius: BorderRadius.circular(99),
            border: Border.all(
              color: selected
                  ? (pal.isDark ? BizColors.lime : Colors.white24)
                  : pal.border,
            ),
          ),
          child: Text(
            label,
            maxLines: 1,
            style: vazir(12.5, foreground, weight: FontWeight.w800),
          ),
        ),
      ),
    );
  }

  Widget _exportRows(
    BuildContext context,
    BusinessSuiteProvider provider,
    List<Employee> employees,
  ) {
    final payrollEmployees = [
      for (final e in employees)
        (
          id: e.id,
          name: e.fullName,
          workWeekdays: <int>{
            for (final en in e.schedule.entries)
              if (en.value.isNotEmpty) en.key,
          },
        ),
    ];
    final suffix = _exportRange.fileSuffix;
    final exports =
        <
          ({
            ReportExportType type,
            String title,
            String csvName,
            String Function() csv,
            String xlsxName,
            List<int> Function() xlsx,
            String? note,
          })
        >[
          (
            type: ReportExportType.invoices,
            title: ReportExportType.invoices.label,
            csvName: 'invoices-$suffix.csv',
            csv: () => provider.csvInvoices(range: _exportRange),
            xlsxName: 'invoices-$suffix.xlsx',
            xlsx: () => provider.xlsxInvoices(range: _exportRange),
            note: null,
          ),
          (
            type: ReportExportType.attendance,
            title: ReportExportType.attendance.label,
            csvName: 'attendance-$suffix.csv',
            csv: () => provider.csvAttendance(range: _exportRange),
            xlsxName: 'attendance-$suffix.xlsx',
            xlsx: () => provider.xlsxAttendance(range: _exportRange),
            note: null,
          ),
          (
            type: ReportExportType.payroll,
            title: ReportExportType.payroll.label,
            csvName: 'payroll-current-jalali-month.csv',
            csv: () => provider.csvPayroll(payrollEmployees),
            xlsxName: 'payroll-current-jalali-month.xlsx',
            xlsx: () => provider.xlsxPayroll(payrollEmployees),
            note: _exportRange == ReportExportRange.month
                ? null
                : 'حقوق ذاتاً ماهانه است؛ این خروجی همیشه ماه شمسی جاری است و فیلتر زمانی روی آن اعمال نمی‌شود.',
          ),
          (
            type: ReportExportType.projects,
            title: ReportExportType.projects.label,
            csvName: 'projects-$suffix.csv',
            csv: () => provider.csvProjectsReport(range: _exportRange),
            xlsxName: 'projects-$suffix.xlsx',
            xlsx: () => provider.xlsxProjectsReport(range: _exportRange),
            note: null,
          ),
          (
            type: ReportExportType.inventory,
            title: ReportExportType.inventory.label,
            csvName: 'inventory-$suffix.csv',
            csv: () => provider.csvInventory(range: _exportRange),
            xlsxName: 'inventory-$suffix.xlsx',
            xlsx: () => provider.xlsxInventory(range: _exportRange),
            note: _exportRange == ReportExportRange.all
                ? null
                : 'در بازه محدود، کالاهای دارای گردش انبار در همان بازه می‌آیند؛ موجودی و ارزش‌ها وضعیت فعلی‌اند.',
          ),
        ];
    final visible = _exportType == ReportExportType.all
        ? exports
        : exports.where((item) => item.type == _exportType).toList();
    return Column(
      children: [
        for (var i = 0; i < visible.length; i++)
          _exportRow(
            context,
            title: visible[i].title,
            csvName: visible[i].csvName,
            csv: visible[i].csv,
            xlsxName: visible[i].xlsxName,
            xlsx: visible[i].xlsx,
            note: visible[i].note,
            last: i == visible.length - 1,
          ),
      ],
    );
  }

  Widget _collectionDonut(
    BuildContext context,
    BusinessSuiteProvider provider,
  ) {
    final pal = context.pal;
    final collected = math.max<num>(0, provider.totalCollected).toDouble();
    final receivable = math.max<num>(0, provider.totalReceivable).toDouble();
    final total = collected + receivable;
    if (total <= 0) {
      return Row(
        children: [
          const Biz3dIcon('reports', size: 58),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'داده‌ای برای چارت دایره‌ای نیست',
                  style: vazir(13, pal.textPrimary, weight: FontWeight.w800),
                ),
                const SizedBox(height: 3),
                Text(
                  'با ثبت اولین فاکتور، سهم دریافت‌شده و مانده طلب اینجا نمایش داده می‌شود.',
                  style: vazir(11.5, pal.textSecondary),
                ),
              ],
            ),
          ),
        ],
      );
    }

    final items = <_DonutSegment>[
      _DonutSegment(
        label: 'دریافت‌شده',
        value: collected,
        color: BizColors.limeDeep,
        pattern: _DonutPattern.diagonalStripes,
      ),
      _DonutSegment(
        label: 'مانده طلب',
        value: receivable,
        color: const Color(0xFFE4572E),
        pattern: _DonutPattern.checker,
      ),
    ].where((item) => item.value > 0).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          label:
              'چارت دایره‌ای ترکیب دریافت‌ها: ${items.map((item) => '${item.label} ${FaNum.convert((item.value / total * 100).toStringAsFixed(0))} درصد').join('، ')}',
          child: SizedBox(
            width: double.infinity,
            height: 218,
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: 1),
              duration: const Duration(milliseconds: 650),
              curve: Curves.easeOutCubic,
              builder: (context, progress, _) => Stack(
                alignment: Alignment.center,
                children: [
                  Positioned.fill(
                    child: CustomPaint(
                      painter: _PatternDonutPainter(
                        segments: items,
                        total: total,
                        progress: progress,
                        labelColor: pal.textPrimary,
                        leaderColor: pal.textMuted,
                      ),
                    ),
                  ),
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'جمع فاکتورها',
                        style: vazir(10.5, pal.textSecondary),
                      ),
                      Text(
                        Fmt.compactMoneyShort(total),
                        style: lalezar(17, pal.textPrimary),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            for (var i = 0; i < items.length; i++) ...[
              if (i > 0) const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 11,
                          height: 11,
                          decoration: BoxDecoration(
                            color: items[i].color,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 7),
                        Expanded(
                          child: Text(
                            items[i].label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: vazir(
                              12.5,
                              pal.textPrimary,
                              weight: FontWeight.w800,
                            ),
                          ),
                        ),
                        Text(
                          '${FaNum.convert((items[i].value / total * 100).toStringAsFixed(0))}٪',
                          style: vazir(
                            12.5,
                            pal.textPrimary,
                            weight: FontWeight.w900,
                          ),
                        ),
                      ],
                    ),
                    Padding(
                      padding: const EdgeInsetsDirectional.only(
                        start: 18,
                        top: 2,
                      ),
                      child: Text(
                        Fmt.money(items[i].value),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: vazir(11.5, pal.textSecondary),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }

  Widget _exportRow(
    BuildContext context, {
    required String title,
    required String csvName,
    required String Function() csv,
    required String xlsxName,
    required List<int> Function() xlsx,
    String? note,
    bool last = false,
  }) {
    final pal = context.pal;
    return Padding(
      padding: EdgeInsets.only(bottom: last ? 0 : 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: vazir(13.5, pal.textPrimary, weight: FontWeight.w800),
                ),
              ),
              BizButton(
                label: 'CSV',
                icon: HugeIcons.strokeRoundedDownload04,
                dark: true,
                onPressed: () =>
                    shareTextFile(csvName, csv(), subject: 'گزارش $title'),
              ),
              const SizedBox(width: 8),
              BizButton(
                label: 'Excel',
                icon: HugeIcons.strokeRoundedFileSpreadsheet,
                onPressed: () => shareBytesFile(
                  xlsxName,
                  Uint8List.fromList(xlsx()),
                  mimeType:
                      'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
                  subject: 'گزارش $title',
                ),
              ),
            ],
          ),
          if (note != null) ...[
            const SizedBox(height: 6),
            Text(note, style: vazir(11, pal.textMuted)),
          ],
        ],
      ),
    );
  }

  Widget _statRow(BuildContext context, Widget first, Widget second) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: first),
          const SizedBox(width: 10),
          Expanded(child: second),
        ],
      ),
    );
  }

  Widget _stat(
    BuildContext context,
    String label,
    num value, {
    bool money = false,
  }) {
    final pal = context.pal;
    return BizCard(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(label, style: vazir(12, pal.textSecondary)),
          const SizedBox(height: 4),
          CounterText(
            value: value,
            money: money,
            style: lalezar(17.5, pal.textPrimary),
          ),
        ],
      ),
    );
  }

  Widget _overdueLine(BuildContext context, String value) {
    final pal = context.pal;
    final red = const Color(0xFFD96C5F);
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 4),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: red.withValues(alpha: pal.isDark ? 0.18 : 0.13),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: red.withValues(alpha: pal.isDark ? 0.48 : 0.38),
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              HugeIcon(
                icon: HugeIcons.strokeRoundedCalendarBlock01,
                color: pal.isDark
                    ? const Color(0xFFFFB4A8)
                    : const Color(0xFFB84A3F),
                size: 18,
              ),
              const SizedBox(width: 8),
              Text('فاکتورهای سررسیدگذشته', style: vazir(13, pal.textPrimary)),
            ],
          ),
          Text(
            value,
            style: vazir(13.5, pal.textPrimary, weight: FontWeight.w900),
          ),
        ],
      ),
    );
  }

  Widget _line(BuildContext context, String label, String value) {
    final pal = context.pal;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              const HugeIcon(
                icon: HugeIcons.strokeRoundedChartColumn,
                color: BizColors.limeDeep,
                size: 17,
              ),
              const SizedBox(width: 8),
              Text(label, style: vazir(13, pal.textPrimary)),
            ],
          ),
          Text(
            value,
            style: vazir(13.5, pal.textPrimary, weight: FontWeight.w900),
          ),
        ],
      ),
    );
  }
}

enum _DonutPattern { diagonalStripes, checker }

class _DonutSegment {
  const _DonutSegment({
    required this.label,
    required this.value,
    required this.color,
    required this.pattern,
  });

  final String label;
  final double value;
  final Color color;
  final _DonutPattern pattern;
}

/// دونات جداشده با گوشه‌های گرد و بافت سبک؛ بدون شیدر و با نقاشی ایستا.
class _PatternDonutPainter extends CustomPainter {
  const _PatternDonutPainter({
    required this.segments,
    required this.total,
    required this.progress,
    required this.labelColor,
    required this.leaderColor,
  });

  final List<_DonutSegment> segments;
  final double total;
  final double progress;
  final Color labelColor;
  final Color leaderColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (segments.isEmpty || total <= 0) return;
    final center = Offset(size.width / 2, size.height / 2);
    final outerRadius = math.min(size.width, size.height) * .34;
    final innerRadius = outerRadius * .56;
    final gap = segments.length > 1 ? .11 : 0.0;
    var startAngle = -math.pi / 2;

    for (final segment in segments) {
      final fullSweep = segment.value / total * math.pi * 2;
      final sweep = math.max(0.0, (fullSweep - gap) * progress);
      if (sweep > .01) {
        final path = _sectorPath(
          center,
          innerRadius + 3.5,
          outerRadius - 3.5,
          startAngle + gap / 2,
          sweep,
        );
        final fill = Paint()
          ..color = segment.color
          ..style = PaintingStyle.fill;
        final roundedEdge = Paint()
          ..color = segment.color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 7
          ..strokeJoin = StrokeJoin.round;
        canvas.drawPath(path, fill);
        canvas.drawPath(path, roundedEdge);
        _drawPattern(canvas, path, segment);
      }
      _drawLabel(
        canvas,
        size,
        center,
        outerRadius,
        startAngle + fullSweep / 2,
        segment,
      );
      startAngle += fullSweep;
    }
  }

  Path _sectorPath(
    Offset center,
    double innerRadius,
    double outerRadius,
    double startAngle,
    double sweep,
  ) {
    final outerRect = Rect.fromCircle(center: center, radius: outerRadius);
    final innerRect = Rect.fromCircle(center: center, radius: innerRadius);
    final outerStart = Offset(
      center.dx + math.cos(startAngle) * outerRadius,
      center.dy + math.sin(startAngle) * outerRadius,
    );
    final innerEnd = Offset(
      center.dx + math.cos(startAngle + sweep) * innerRadius,
      center.dy + math.sin(startAngle + sweep) * innerRadius,
    );
    return Path()
      ..moveTo(outerStart.dx, outerStart.dy)
      ..arcTo(outerRect, startAngle, sweep, false)
      ..lineTo(innerEnd.dx, innerEnd.dy)
      ..arcTo(innerRect, startAngle + sweep, -sweep, false)
      ..close();
  }

  void _drawPattern(Canvas canvas, Path path, _DonutSegment segment) {
    final bounds = path.getBounds().inflate(8);
    canvas.save();
    canvas.clipPath(path);
    switch (segment.pattern) {
      case _DonutPattern.diagonalStripes:
        final paint = Paint()
          ..color = Colors.white.withValues(alpha: .20)
          ..strokeWidth = 3;
        for (var x = bounds.left - bounds.height; x < bounds.right; x += 9) {
          canvas.drawLine(
            Offset(x, bounds.bottom),
            Offset(x + bounds.height, bounds.top),
            paint,
          );
        }
      case _DonutPattern.checker:
        final paint = Paint()
          ..color = Colors.black.withValues(alpha: .13)
          ..style = PaintingStyle.fill;
        const cell = 8.0;
        var row = 0;
        for (var y = bounds.top; y < bounds.bottom; y += cell, row++) {
          var col = 0;
          for (var x = bounds.left; x < bounds.right; x += cell, col++) {
            if ((row + col).isEven) {
              canvas.drawRect(Rect.fromLTWH(x, y, cell, cell), paint);
            }
          }
        }
    }
    canvas.restore();
  }

  void _drawLabel(
    Canvas canvas,
    Size size,
    Offset center,
    double outerRadius,
    double angle,
    _DonutSegment segment,
  ) {
    final direction = Offset(math.cos(angle), math.sin(angle));
    final anchor = center + direction * (outerRadius + 5);
    final elbow = center + direction * (outerRadius + 20);
    final onRight = direction.dx >= 0;
    final lineEnd = Offset(
      (elbow.dx + (onRight ? 18 : -18)).clamp(8, size.width - 8),
      elbow.dy.clamp(18, size.height - 18),
    );
    final leader = Paint()
      ..color = leaderColor.withValues(alpha: .75)
      ..strokeWidth = 1;
    canvas.drawLine(anchor, Offset(elbow.dx, lineEnd.dy), leader);
    canvas.drawLine(Offset(elbow.dx, lineEnd.dy), lineEnd, leader);

    final percent = FaNum.convert(
      (segment.value / total * 100).toStringAsFixed(0),
    );
    final painter = TextPainter(
      text: TextSpan(
        text: '$percent٪ ${segment.label}',
        style: vazir(11.5, labelColor, weight: FontWeight.w800),
      ),
      textDirection: TextDirection.rtl,
      maxLines: 1,
    )..layout(maxWidth: 104);
    final x = onRight
        ? math.min(lineEnd.dx + 5, size.width - painter.width)
        : math.max(0.0, lineEnd.dx - painter.width - 5);
    final y = (lineEnd.dy - painter.height / 2).clamp(
      0.0,
      size.height - painter.height,
    );
    painter.paint(canvas, Offset(x, y));
  }

  @override
  bool shouldRepaint(covariant _PatternDonutPainter oldDelegate) {
    return oldDelegate.segments != segments ||
        oldDelegate.total != total ||
        oldDelegate.progress != progress ||
        oldDelegate.labelColor != labelColor ||
        oldDelegate.leaderColor != leaderColor;
  }
}
