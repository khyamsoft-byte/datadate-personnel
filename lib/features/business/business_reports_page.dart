import 'dart:math' as math;
import 'dart:typed_data';

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:provider/provider.dart';

import '../../app/theme/app_palette.dart';
import '../../core/utils/fa_num.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/jalali.dart';
import '../../data/local/app_database.dart';
import 'business_provider.dart';
import 'invoice_pdf.dart';
import 'widgets.dart';

/// گزارش‌های کسب‌وکار: فروش، حقوق، حضور؛ نمودار میله‌ای متحرک و خروجی CSV و Excel (xlsx).
class BusinessReportsPage extends StatelessWidget {
  const BusinessReportsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final provider = context.watch<BusinessSuiteProvider>();
    final db = context.watch<AppDatabase>();

    if (!provider.loaded) {
      return const BizScaffold(title: 'گزارش‌ها', body: BizSkeletonList());
    }

    if (!provider.reportsAllowed) {
      return BizScaffold(
        title: 'گزارش‌ها',
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const BizHero(
              title: 'گزارش‌های پیشرفته',
              subtitle: 'با لایسنس سالانه یا دورهٔ آزمایشی فعال است.',
              trailing: Biz3dIcon('reports', size: 88),
            ),
            BizEmptyState(
              icon3d: 'license',
              title: 'گزارش‌ها هنوز فعال نشده‌اند',
              message:
                  'با دورهٔ آزمایشی یا لایسنس سالانه، گزارش فروش، حقوق و حضور و خروجی CSV و Excel باز می‌شود.',
              actionLabel: 'مشاهده پلن‌ها',
              onAction: () => context.push('/subscription'),
            ),
          ],
        ),
      );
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
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 36),
        children: [
          const BizHero(
            title: 'نمای کلی کسب‌وکار',
            subtitle: 'فروش، حقوق و حضور در یک نگاه',
            trailing: Biz3dIcon('reports', size: 88),
          ),
          const SizedBox(height: 14),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 1.55,
            children: [
              _stat(context, 'فروش کل', provider.totalSales, money: true),
              _stat(
                context,
                'دریافت‌شده',
                provider.totalCollected,
                money: true,
              ),
              _stat(
                context,
                'مانده طلب',
                provider.totalReceivable,
                money: true,
              ),
              _stat(context, 'جمع حقوق خالص', totalPayroll, money: true),
              _stat(context, 'تأخیر ۳۰ روز (دقیقه)', totalLate),
              _stat(context, 'اضافه‌کاری ۳۰ روز (دقیقه)', totalOvertime),
            ],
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
                    height: 220,
                    child: BarChart(
                      BarChartData(
                        maxY: maxSales <= 0 ? 1 : maxSales * 1.2,
                        minY: 0,
                        alignment: BarChartAlignment.spaceAround,
                        gridData: FlGridData(
                          show: true,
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
                              reservedSize: 52,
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
                                  width: 20,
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
          const SectionTitle('خلاصه عملیاتی'),
          BizCard(
            child: Column(
              children: [
                _line(
                  context,
                  'تعداد فاکتور',
                  FaNum.ofInt(provider.invoices.length),
                ),
                _line(
                  context,
                  'فاکتورهای سررسیدگذشته',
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
          BizCard(
            child: Column(
              children: [
                _exportRow(
                  context,
                  title: 'فاکتورها',
                  csvName: 'invoices.csv',
                  csv: provider.csvInvoices,
                  xlsxName: 'invoices.xlsx',
                  xlsx: provider.xlsxInvoices,
                ),
                _exportRow(
                  context,
                  title: 'حضور و غیاب',
                  csvName: 'attendance.csv',
                  csv: provider.csvAttendance,
                  xlsxName: 'attendance.xlsx',
                  xlsx: provider.xlsxAttendance,
                ),
                _exportRow(
                  context,
                  title: 'حقوق و پورسانت',
                  csvName: 'payroll.csv',
                  csv: () => provider.csvPayroll([
                    for (final e in employees)
                      (
                        id: e.id,
                        name: e.fullName,
                        workWeekdays: {
                          for (final en in e.schedule.entries)
                            if (en.value.isNotEmpty) en.key,
                        },
                      ),
                  ]),
                  xlsxName: 'payroll.xlsx',
                  xlsx: () => provider.xlsxPayroll([
                    for (final e in employees)
                      (
                        id: e.id,
                        name: e.fullName,
                        workWeekdays: {
                          for (final en in e.schedule.entries)
                            if (en.value.isNotEmpty) en.key,
                        },
                      ),
                  ]),
                ),
                _exportRow(
                  context,
                  title: 'پروژه‌ها و سود',
                  csvName: 'projects.csv',
                  csv: provider.csvProjectsReport,
                  xlsxName: 'projects.xlsx',
                  xlsx: provider.xlsxProjectsReport,
                ),
                _exportRow(
                  context,
                  title: 'کالا و انبارداری',
                  csvName: 'inventory.csv',
                  csv: provider.csvInventory,
                  xlsxName: 'inventory.xlsx',
                  xlsx: provider.xlsxInventory,
                  last: true,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _exportRow(
    BuildContext context, {
    required String title,
    required String csvName,
    required String Function() csv,
    required String xlsxName,
    required List<int> Function() xlsx,
    bool last = false,
  }) {
    final pal = context.pal;
    return Padding(
      padding: EdgeInsets.only(bottom: last ? 0 : 12),
      child: Row(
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
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(label, style: vazir(12, pal.textSecondary)),
          const SizedBox(height: 4),
          CounterText(
            value: value,
            money: money,
            style: lalezar(19, pal.textPrimary),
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
