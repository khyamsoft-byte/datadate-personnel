import 'dart:typed_data';

import 'package:file_saver/file_saver.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:hugeicons/hugeicons.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:provider/provider.dart';

import '../../app/theme/app_palette.dart';
import '../../core/utils/fa_num.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/jalali.dart';
import '../../data/local/app_database.dart';
import '../../data/models/employee.dart';
import 'business_models.dart';
import 'business_provider.dart';
import 'invoice_pdf.dart' show sharePdfBytes, shareTextFile;
import 'widgets.dart';

/// مرکز حقوق و دستمزد: جمع خالص پرداختی تیم، فیش حقوقی هر پرسنل با ریز
/// شفاف اثر حضور/غیبت/مرخصی با حقوق و بدون حقوق و ساعتی/تأخیر/اضافه‌کاری،
/// تنظیمات حقوق (نرخ اضافه‌کاری، سهمیه مرخصی، پورسانت اختصاصی هر خدمت)،
/// دانلود و اشتراک‌گذاری PDF فیش و خروجی CSV تیم.
///
/// مبنای فروش و پورسانت فقط فاکتورهای پرداخت‌شدهٔ منتسب به پرسنل است
/// (از طریق [BusinessSuiteProvider.payrollResultFor])؛ هیچ فروشی از
/// رزروها در این صفحه محاسبه نمی‌شود.
class PayrollHubPage extends StatelessWidget {
  const PayrollHubPage({super.key});

  // ---------------------------------------------------------- قالب‌بندی
  static String _numFa(num value) {
    final text = value == value.roundToDouble()
        ? '${value.round()}'
        : value.toStringAsFixed(1);
    return FaNum.convert(text.replaceAll('.', '٫'));
  }

  static String _hoursFa(int minutes) => _numFa(minutes / 60);

  /// مبلغ با علامت +/− به سبک کانسپت فیش (بدون واحد؛ واحد کنار خالص می‌آید).
  static String _signed(num value, String sign) => value == 0
      ? Fmt.money(0, withUnit: false)
      : '${Fmt.money(value.abs(), withUnit: false)}$sign';

  static String get _monthLabel {
    final today = JalaliDate.today();
    return '${today.monthName} ماه ${FaNum.ofInt(today.year)}';
  }

  /// روزهای کاری هفته طبق شیفت پرسنل (۰=شنبه تا ۶=جمعه) برای تشخیص غیبت.
  static Set<int> workWeekdaysOf(Employee employee) => {
    for (final entry in employee.schedule.entries)
      if (entry.value.isNotEmpty) entry.key,
  };

  // ---------------------------------------------------------- تنظیمات حقوق
  Future<void> _editSettings(
    BuildContext context,
    Employee employee,
    PayrollAdjustment current,
  ) async {
    final saved = await showModalBottomSheet<PayrollAdjustment>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) =>
          _PayrollSettingsSheet(employee: employee, current: current),
    );
    if (saved == null || !context.mounted) return;
    try {
      await context.read<BusinessSuiteProvider>().setPayrollAdjustment(saved);
      if (context.mounted) {
        showBizSnack(context, 'تنظیمات حقوق ${employee.fullName} ذخیره شد.');
      }
    } catch (_) {
      if (context.mounted) {
        showBizSnack(
          context,
          'ذخیرهٔ تنظیمات حقوق ناموفق بود؛ دوباره تلاش کنید.',
          error: true,
        );
      }
    }
  }

  // ---------------------------------------------------------- فیش حقوقی
  void _showPayslip(
    BuildContext context,
    Employee employee,
    PayrollAdjustment adj,
    PayrollResult result,
    String businessName,
  ) {
    var busy = false;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) {
          final pal = ctx.pal;

          Future<void> run(bool download) async {
            if (busy) return;
            setLocal(() => busy = true);
            try {
              final bytes = await _buildPayslipPdf(
                employee: employee,
                adj: adj,
                result: result,
                businessName: businessName,
              );
              if (download) {
                await FileSaver.instance.saveFile(
                  name: 'payslip-${employee.id}',
                  bytes: bytes,
                  fileExtension: 'pdf',
                  mimeType: MimeType.custom,
                  customMimeType: 'application/pdf',
                );
                if (ctx.mounted) {
                  showBizSnack(ctx, 'فایل PDF فیش حقوقی آماده شد.');
                }
              } else {
                await sharePdfBytes(
                  'payslip-${employee.id}.pdf',
                  bytes,
                  'فیش حقوقی ${employee.fullName} — $_monthLabel',
                );
              }
            } catch (_) {
              if (ctx.mounted) {
                showBizSnack(
                  ctx,
                  download
                      ? 'دانلود فیش حقوقی ناموفق بود؛ دوباره تلاش کنید.'
                      : 'اشتراک‌گذاری فیش حقوقی ناموفق بود؛ دوباره تلاش کنید.',
                  error: true,
                );
              }
            } finally {
              if (ctx.mounted) setLocal(() => busy = false);
            }
          }

          return Directionality(
            textDirection: TextDirection.rtl,
            child: Padding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.viewInsetsOf(ctx).bottom,
              ),
              child: Container(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.sizeOf(ctx).height * .92,
                ),
                decoration: BoxDecoration(
                  color: pal.background,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(28),
                  ),
                ),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(18, 14, 18, 24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        textDirection: TextDirection.rtl,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'فیش حقوقی $_monthLabel',
                                  textAlign: TextAlign.right,
                                  style: lalezar(20, pal.textPrimary),
                                ),
                                Text(
                                  businessName.isEmpty
                                      ? employee.fullName
                                      : '${employee.fullName} · $businessName',
                                  textAlign: TextAlign.right,
                                  style: vazir(
                                    12.5,
                                    BizColors.limeDeep,
                                    weight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const Biz3dIcon('payroll', size: 52),
                          const SizedBox(width: 4),
                          IconButton(
                            tooltip: 'بستن',
                            onPressed: () => Navigator.pop(ctx),
                            style: IconButton.styleFrom(
                              backgroundColor: pal.dangerSoft,
                              foregroundColor: pal.danger,
                              shape: const CircleBorder(),
                            ),
                            icon: HugeIcon(
                              icon: HugeIcons.strokeRoundedCancel01,
                              color: pal.danger,
                              size: 20,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      BizCard(
                        radius: 24,
                        padding: const EdgeInsets.fromLTRB(18, 14, 18, 16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            ..._breakdownRows(ctx, adj: adj, result: result),
                            Divider(height: 24, color: pal.border),
                            _netRow(ctx, result.net, grand: true),
                            const SizedBox(height: 6),
                            Text(
                              'به حروف: ${moneyInWords(result.net)}',
                              style: vazir(
                                12,
                                pal.textSecondary,
                                weight: FontWeight.w700,
                              ),
                            ),
                            if (adj.serviceCommissionRates.isNotEmpty) ...[
                              const SizedBox(height: 12),
                              Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                children: [
                                  for (final entry
                                      in adj.serviceCommissionRates.entries)
                                    BizChip(
                                      label:
                                          'پورسانت ${entry.key}: ${Fmt.percent(entry.value)}',
                                      color: BizColors.limeDeep,
                                      icon: HugeIcons.strokeRoundedPercent,
                                    ),
                                ],
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Expanded(
                            child: BizButton(
                              label: busy ? 'در حال ساخت…' : 'دانلود فیش PDF',
                              icon: HugeIcons.strokeRoundedPdf01,
                              dark: true,
                              expand: true,
                              onPressed: busy ? null : () => run(true),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: BizButton(
                              label: 'اشتراک‌گذاری',
                              icon: HugeIcons.strokeRoundedShare08,
                              expand: true,
                              onPressed: busy ? null : () => run(false),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  /// ساخت PDF فیش با همهٔ ردیف‌ها (کمکی آمادهٔ invoice_pdf اضافه‌کاری و
  /// کسر مرخصی بدون حقوق را ندارد، پس همین‌جا با pdf ساخته می‌شود).
  Future<Uint8List> _buildPayslipPdf({
    required Employee employee,
    required PayrollAdjustment adj,
    required PayrollResult result,
    required String businessName,
  }) async {
    Future<pw.Font> font(String asset) async =>
        pw.Font.ttf(await rootBundle.load(asset));
    final vazirFont = await font('assets/fonts/Vazirmatn-Regular.ttf');
    pw.Font lalezarFont;
    try {
      lalezarFont = await font('assets/fonts/Lalezar-Regular.ttf');
    } catch (_) {
      lalezarFont = vazirFont;
    }

    const black = PdfColor.fromInt(0xFF141416);
    const lime = PdfColor.fromInt(0xFFBFE35C);
    const limeDeep = PdfColor.fromInt(0xFF6E9426);
    const ink = PdfColor.fromInt(0xFF1C1C1E);
    const grey = PdfColor.fromInt(0xFF6B7280);

    pw.TextStyle st(
      double size, {
      PdfColor color = ink,
      bool bold = false,
      bool display = false,
    }) => pw.TextStyle(
      font: display ? lalezarFont : vazirFont,
      fontSize: size,
      color: color,
      fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
    );

    pw.Widget row(String label, String amount, {bool grand = false}) =>
        pw.Padding(
          padding: const pw.EdgeInsets.symmetric(vertical: 4),
          child: pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Expanded(
                child: pw.Text(
                  label,
                  style: st(
                    grand ? 13 : 11,
                    color: grand ? ink : grey,
                    bold: grand,
                  ),
                ),
              ),
              pw.Text(
                amount,
                style: st(
                  grand ? 14 : 11,
                  color: grand ? limeDeep : ink,
                  bold: true,
                  display: grand,
                ),
              ),
            ],
          ),
        );

    final doc = pw.Document(
      theme: pw.ThemeData.withFont(base: vazirFont, bold: vazirFont),
    );
    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a5,
        margin: const pw.EdgeInsets.all(28),
        build: (context) => pw.Directionality(
          textDirection: pw.TextDirection.rtl,
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.stretch,
            children: [
              pw.Container(
                padding: const pw.EdgeInsets.all(14),
                decoration: const pw.BoxDecoration(
                  color: black,
                  border: pw.Border(
                    bottom: pw.BorderSide(color: lime, width: 3),
                  ),
                ),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      'فیش حقوقی $_monthLabel',
                      style: st(19, color: PdfColors.white, display: true),
                    ),
                    pw.Text(
                      [
                        if (businessName.isNotEmpty) businessName,
                        employee.fullName,
                        if (employee.title.isNotEmpty) employee.title,
                        JalaliDate.today().long,
                      ].join(' | '),
                      style: st(10.5, color: PdfColors.white),
                    ),
                  ],
                ),
              ),
              pw.SizedBox(height: 16),
              row(
                'حقوق ثابت (نرخ روزانه ${Fmt.money(result.dailyRate, withUnit: false)} تومان)',
                Fmt.money(result.baseSalary, withUnit: false),
              ),
              row(
                'پورسانت ${Fmt.percent(adj.commissionRatePercent)} از فروش '
                '${Fmt.compactMoney(result.sales)}',
                _signed(result.commission, '+'),
              ),
              row(
                'حضور (${_numFa(result.presentDays)} روز) و اضافه‌کاری '
                '(${_hoursFa(result.overtimeMinutes)} ساعت)',
                _signed(result.overtimePay, '+'),
              ),
              row(
                'کسر غیبت (${_numFa(result.absentDays)} روز)',
                _signed(result.absenceDeduction, '-'),
              ),
              row(
                'مرخصی با حقوق (${_numFa(result.paidLeaveDays)} روز؛ '
                '${_numFa(result.paidLeaveWithinQuotaDays)} روز داخل سهمیه)',
                _signed(0, '+'),
              ),
              row(
                'کسر مرخصی مازاد بر سهمیه '
                '(${_numFa(result.paidLeaveExcessDays)} روز)',
                _signed(result.paidLeaveExcessDeduction, '-'),
              ),
              row(
                'کسر مرخصی بدون حقوق (${_numFa(result.unpaidLeaveDays)} روز)',
                _signed(result.unpaidLeaveDeduction, '-'),
              ),
              row(
                'کسر مرخصی ساعتی (${_numFa(result.hourlyLeaveHours)} ساعت)',
                _signed(result.hourlyLeaveDeduction, '-'),
              ),
              row(
                adj.lateDeductionHourlyRate > 0
                    ? 'کسر تأخیر (${_numFa(result.lateMinutes)} دقیقه)'
                    : 'تأخیر (${_numFa(result.lateMinutes)} دقیقه؛ نرخ کسر تنظیم نشده)',
                _signed(result.lateDeduction, '-'),
              ),
              row('پاداش', _signed(result.bonus, '+')),
              row('کسورات دستی', _signed(result.deductions, '-')),
              pw.Divider(height: 20),
              row('خالص پرداختی', Fmt.money(result.net), grand: true),
              pw.SizedBox(height: 8),
              pw.Text(
                'مبلغ به حروف: ${moneyInWords(result.net)}',
                style: st(11, bold: true),
              ),
              if (adj.serviceCommissionRates.isNotEmpty) ...[
                pw.SizedBox(height: 12),
                pw.Text(
                  'پورسانت اختصاصی خدمات: '
                  '${adj.serviceCommissionRates.entries.map((e) => '${e.key} ${Fmt.percent(e.value)}').join(' · ')}',
                  style: st(10, color: grey),
                ),
              ],
              pw.SizedBox(height: 14),
              pw.Text(
                'نرخ روزانه = حقوق ثابت ÷ ۳۰. غیبت، مرخصی بدون حقوق و مازاد '
                'بر سهمیه با نرخ روزانه و مرخصی ساعتی متناسب با ساعت کسر '
                'می‌شود؛ مرخصی با حقوق داخل سهمیه کسری ندارد.',
                style: st(9.5, color: grey),
              ),
            ],
          ),
        ),
      ),
    );
    return doc.save();
  }

  // ---------------------------------------------------------- خروجی CSV تیم
  Future<void> _exportCsv(
    BuildContext context,
    BusinessSuiteProvider provider,
    List<Employee> employees,
  ) async {
    String cell(Object? value) => '"${'$value'.replaceAll('"', '""')}"';
    final rows = <List<Object?>>[
      [
        'پرسنل',
        'سمت',
        'حقوق ثابت',
        'فروش پرداخت‌شده فاکتورها',
        'فروش این ماه',
        'درصد پورسانت',
        'پورسانت',
        'نرخ روزانه',
        'روز حضور',
        'روز غیبت',
        'کسر غیبت',
        'مرخصی با حقوق (روز)',
        'داخل سهمیه (روز)',
        'مازاد بر سهمیه (روز)',
        'کسر مازاد مرخصی',
        'مرخصی بدون حقوق این ماه (روز)',
        'کسر مرخصی بدون حقوق',
        'مرخصی ساعتی (ساعت)',
        'کسر مرخصی ساعتی',
        'تأخیر (دقیقه)',
        'کسر تأخیر',
        'اضافه‌کاری (دقیقه)',
        'مبلغ اضافه‌کاری',
        'پاداش',
        'کسورات دستی',
        'خالص پرداختی',
      ],
      for (final e in employees)
        () {
          final adj = provider.payrollFor(e.id);
          final r = provider.payrollResultFor(
            e.id,
            workWeekdays: workWeekdaysOf(e),
          );
          return <Object?>[
            e.fullName,
            e.title.isEmpty ? e.role.label : e.title,
            r.baseSalary.round(),
            r.sales.round(),
            provider.monthSalesForStaff(e.id).round(),
            adj.commissionRatePercent,
            r.commission.round(),
            r.dailyRate.round(),
            r.presentDays,
            r.absentDays,
            r.absenceDeduction.round(),
            r.paidLeaveDays,
            r.paidLeaveWithinQuotaDays,
            r.paidLeaveExcessDays,
            r.paidLeaveExcessDeduction.round(),
            r.unpaidLeaveDays,
            r.unpaidLeaveDeduction.round(),
            r.hourlyLeaveHours,
            r.hourlyLeaveDeduction.round(),
            r.lateMinutes,
            r.lateDeduction.round(),
            r.overtimeMinutes,
            r.overtimePay.round(),
            r.bonus.round(),
            r.deductions.round(),
            r.net.round(),
          ];
        }(),
    ];
    final csv = '\uFEFF${rows.map((r) => r.map(cell).join(',')).join('\r\n')}';
    final today = JalaliDate.today();
    try {
      await shareTextFile(
        'payroll-${today.year}-${today.month}.csv',
        csv,
        subject: 'گزارش حقوق تیم — $_monthLabel',
      );
    } catch (_) {
      if (context.mounted) {
        showBizSnack(
          context,
          'ساخت خروجی CSV حقوق ناموفق بود؛ دوباره تلاش کنید.',
          error: true,
        );
      }
    }
  }

  // ---------------------------------------------------------- صفحه
  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final provider = context.watch<BusinessSuiteProvider>();
    final db = context.watch<AppDatabase>();
    final employees = db.employees.where((e) => e.isActive).toList()
      ..sort(
        (a, b) => provider
            .payrollResultFor(b.id, workWeekdays: workWeekdaysOf(b))
            .net
            .compareTo(
              provider
                  .payrollResultFor(a.id, workWeekdays: workWeekdaysOf(a))
                  .net,
            ),
      );

    final results = {
      for (final e in employees)
        e.id: provider.payrollResultFor(e.id, workWeekdays: workWeekdaysOf(e)),
    };
    num sum(num Function(PayrollResult r) pick) =>
        results.values.fold<num>(0, (s, r) => s + pick(r));
    final totalNet = sum((r) => r.net);
    final totalCommission = sum((r) => r.commission);
    final totalOvertime = sum((r) => r.overtimePay);
    final monthSales = employees.fold<num>(
      0,
      (s, e) => s + provider.monthSalesForStaff(e.id),
    );
    final unpaidDaysTotal = sum((r) => r.unpaidLeaveDays);
    final absentDaysTotal = sum((r) => r.absentDays);
    final unconfigured = employees.where((e) {
      final adj = provider.payrollFor(e.id);
      return adj.baseSalary <= 0 &&
          adj.commissionRatePercent <= 0 &&
          adj.overtimeHourlyRate <= 0;
    }).length;

    return BizScaffold(
      title: 'حقوق و دستمزد',
      actions: [
        IconButton(
          tooltip: 'خروجی CSV حقوق تیم',
          onPressed: employees.isEmpty
              ? null
              : () => _exportCsv(context, provider, employees),
          icon: HugeIcon(
            icon: HugeIcons.strokeRoundedDownload04,
            color: employees.isEmpty ? pal.textMuted : pal.textPrimary,
            size: 22,
          ),
        ),
      ],
      body: !provider.loaded
          ? const BizSkeletonList()
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 36),
              children: [
                BizHero(
                  title: 'جمع خالص پرداختی تیم این ماه',
                  subtitle:
                      'فیش حقوقی $_monthLabel · پورسانت از فروش پرداخت‌شدهٔ فاکتورها',
                  trailing: const Biz3dIcon('payroll', size: 84),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      CounterText(
                        value: totalNet,
                        money: true,
                        style: lalezar(32, BizColors.lime),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          _heroBox(
                            icon: HugeIcons.strokeRoundedUserGroup,
                            label: 'تعداد پرسنل',
                            value: '${FaNum.ofInt(employees.length)} نفر',
                          ),
                          const SizedBox(width: 10),
                          _heroBox(
                            icon: HugeIcons.strokeRoundedPercent,
                            label: 'پورسانت کل',
                            value: Fmt.compactMoney(totalCommission),
                          ),
                          const SizedBox(width: 10),
                          _heroBox(
                            icon: HugeIcons.strokeRoundedClock01,
                            label: 'اضافه‌کاری کل',
                            value: Fmt.compactMoney(totalOvertime),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                ChipFilterRow(
                  children: [
                    BizChip(
                      label:
                          'فروش فاکتورهای این ماه: ${Fmt.compactMoney(monthSales)}',
                      color: BizColors.limeDeep,
                      icon: HugeIcons.strokeRoundedInvoice,
                    ),
                    BizChip(
                      label:
                          'مرخصی بدون حقوق این ماه: ${_numFa(unpaidDaysTotal)} روز',
                      color: pal.warning,
                      icon: HugeIcons.strokeRoundedBeach02,
                    ),
                    BizChip(
                      label: 'غیبت این ماه: ${_numFa(absentDaysTotal)} روز',
                      color: pal.danger,
                      icon: HugeIcons.strokeRoundedCancelCircle,
                    ),
                    if (unconfigured > 0)
                      BizChip(
                        label:
                            'حقوق ${FaNum.ofInt(unconfigured)} نفر تنظیم نشده',
                        color: pal.danger,
                        icon: HugeIcons.strokeRoundedAlertCircle,
                      ),
                  ],
                ),
                SectionTitle(
                  'فیش حقوقی $_monthLabel',
                  action: employees.isEmpty
                      ? null
                      : TextButton.icon(
                          onPressed: () =>
                              _exportCsv(context, provider, employees),
                          icon: const HugeIcon(
                            icon: HugeIcons.strokeRoundedFileDownload,
                            color: BizColors.limeDeep,
                            size: 17,
                          ),
                          label: Text(
                            'خروجی CSV',
                            style: vazir(
                              12.5,
                              BizColors.limeDeep,
                              weight: FontWeight.w800,
                            ),
                          ),
                        ),
                ),
                if (employees.isEmpty)
                  const BizEmptyState(
                    icon3d: 'payroll',
                    title: 'پرسنلی برای محاسبهٔ حقوق نیست',
                    message:
                        'ابتدا پرسنل فعال را اضافه کنید تا حقوق، پورسانت و '
                        'فیش حقوقی‌شان اینجا محاسبه شود.',
                  )
                else
                  for (var i = 0; i < employees.length; i++) ...[
                    StaggeredEntrance(
                      index: i,
                      child: _employeeCard(
                        context,
                        employees[i],
                        provider,
                        results[employees[i].id]!,
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                if (employees.isNotEmpty)
                  Text(
                    'نرخ روزانه = حقوق ثابت ÷ ۳۰. غیبت و مرخصی بدون حقوق و '
                    'مازاد بر سهمیه با نرخ روزانه، مرخصی ساعتی متناسب با ساعت '
                    'و تأخیر با نرخ تنظیم‌شده از حقوق ماه شمسی کم می‌شود؛ '
                    'مرخصی با حقوق داخل سهمیه کسری ندارد.',
                    style: vazir(11.5, pal.textMuted),
                  ),
              ],
            ),
    );
  }

  Widget _heroBox({
    required List<List<dynamic>> icon,
    required String label,
    required String value,
  }) {
    return Expanded(
      child: FrostedBox(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                HugeIcon(icon: icon, color: BizColors.lime, size: 15),
                const SizedBox(width: 5),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: vazir(11, Colors.white.withValues(alpha: .65)),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: lalezar(16, Colors.white),
            ),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------- کارت هر پرسنل
  Widget _employeeCard(
    BuildContext context,
    Employee employee,
    BusinessSuiteProvider provider,
    PayrollResult result,
  ) {
    final pal = context.pal;
    final adj = provider.payrollFor(employee.id);
    final unpaidDays = result.unpaidLeaveDays;
    final monthSales = provider.monthSalesForStaff(employee.id);
    final configured =
        adj.baseSalary > 0 ||
        adj.commissionRatePercent > 0 ||
        adj.overtimeHourlyRate > 0;

    return BizCard(
      radius: 24,
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 22,
                backgroundColor: BizColors.black,
                child: Text(
                  employee.initials,
                  style: lalezar(16, BizColors.lime),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      employee.fullName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: vazir(
                        15,
                        pal.textPrimary,
                        weight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      employee.title.isEmpty
                          ? employee.role.label
                          : '${employee.title} | ${employee.role.label}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: vazir(12, pal.textSecondary),
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    Fmt.money(result.net),
                    style: lalezar(16, BizColors.limeDeep),
                  ),
                  Text('خالص پرداختی', style: vazir(11, pal.textMuted)),
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),
          ..._breakdownRows(context, adj: adj, result: result),
          Divider(height: 22, color: pal.border),
          _netRow(context, result.net),
          const SizedBox(height: 12),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              BizChip(
                label: 'فروش این ماه: ${Fmt.compactMoney(monthSales)}',
                color: BizColors.limeDeep,
                icon: HugeIcons.strokeRoundedInvoice,
              ),
              if (unpaidDays > 0)
                BizChip(
                  label: 'مرخصی بدون حقوق: ${_numFa(unpaidDays)} روز',
                  color: pal.warning,
                  icon: HugeIcons.strokeRoundedBeach02,
                ),
              if (result.absentDays > 0)
                BizChip(
                  label: 'غیبت: ${_numFa(result.absentDays)} روز',
                  color: pal.danger,
                  icon: HugeIcons.strokeRoundedCancelCircle,
                ),
              if (result.paidLeaveDays > 0)
                BizChip(
                  label:
                      'مرخصی با حقوق: ${_numFa(result.paidLeaveDays)} روز '
                      '(${_numFa(result.paidLeaveWithinQuotaDays)} داخل سهمیه)',
                  color: pal.success,
                  icon: HugeIcons.strokeRoundedBeach02,
                ),
              if (result.hourlyLeaveHours > 0)
                BizChip(
                  label: 'مرخصی ساعتی: ${_numFa(result.hourlyLeaveHours)} ساعت',
                  color: pal.warning,
                  icon: HugeIcons.strokeRoundedClock01,
                ),
              BizChip(
                label:
                    'سهمیه مرخصی سالانه: ${_numFa(adj.annualLeaveQuotaDays)} روز',
                color: pal.textSecondary,
                icon: HugeIcons.strokeRoundedCalendar03,
              ),
              if (adj.overtimeHourlyRate > 0)
                BizChip(
                  label:
                      'نرخ اضافه‌کاری: ${Fmt.compactMoney(adj.overtimeHourlyRate)}/ساعت',
                  color: pal.textSecondary,
                  icon: HugeIcons.strokeRoundedClock01,
                ),
              for (final entry in adj.serviceCommissionRates.entries)
                BizChip(
                  label: '${entry.key}: ${Fmt.percent(entry.value)}',
                  color: pal.success,
                  icon: HugeIcons.strokeRoundedPercent,
                ),
              if (!configured)
                BizChip(
                  label: 'حقوق تنظیم نشده',
                  color: pal.warning,
                  icon: HugeIcons.strokeRoundedAlertCircle,
                ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: BizButton(
                  label: 'فیش حقوقی',
                  icon: HugeIcons.strokeRoundedReceiptText,
                  dark: true,
                  expand: true,
                  onPressed: () => _showPayslip(
                    context,
                    employee,
                    adj,
                    result,
                    provider.profile.name,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: BizButton(
                  label: configured ? 'ویرایش تنظیمات' : 'تنظیم حقوق',
                  icon: HugeIcons.strokeRoundedSettings01,
                  expand: true,
                  onPressed: () => _editSettings(context, employee, adj),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  List<Widget> _breakdownRows(
    BuildContext context, {
    required PayrollAdjustment adj,
    required PayrollResult result,
  }) {
    return [
      _row(
        context,
        'حقوق ثابت (نرخ روزانه ${Fmt.money(result.dailyRate, withUnit: false)} تومان)',
        Fmt.money(result.baseSalary, withUnit: false),
      ),
      _row(
        context,
        'پورسانت ${Fmt.percent(adj.commissionRatePercent)} از فروش '
        '${Fmt.compactMoney(result.sales)}',
        _signed(result.commission, '+'),
      ),
      _row(
        context,
        'حضور (${_numFa(result.presentDays)} روز) و اضافه‌کاری '
        '(${_hoursFa(result.overtimeMinutes)} ساعت)',
        _signed(result.overtimePay, '+'),
      ),
      _row(
        context,
        'کسر غیبت (${_numFa(result.absentDays)} روز)',
        _signed(result.absenceDeduction, '-'),
      ),
      _row(
        context,
        'مرخصی با حقوق (${_numFa(result.paidLeaveDays)} روز؛ '
        '${_numFa(result.paidLeaveWithinQuotaDays)} روز داخل سهمیه)',
        _signed(0, '+'),
      ),
      _row(
        context,
        'کسر مرخصی مازاد بر سهمیه (${_numFa(result.paidLeaveExcessDays)} روز)',
        _signed(result.paidLeaveExcessDeduction, '-'),
      ),
      _row(
        context,
        'کسر مرخصی بدون حقوق (${_numFa(result.unpaidLeaveDays)} روز)',
        _signed(result.unpaidLeaveDeduction, '-'),
      ),
      _row(
        context,
        'کسر مرخصی ساعتی (${_numFa(result.hourlyLeaveHours)} ساعت)',
        _signed(result.hourlyLeaveDeduction, '-'),
      ),
      _row(
        context,
        adj.lateDeductionHourlyRate > 0
            ? 'کسر تأخیر (${_numFa(result.lateMinutes)} دقیقه)'
            : 'تأخیر (${_numFa(result.lateMinutes)} دقیقه؛ نرخ کسر تنظیم نشده)',
        _signed(result.lateDeduction, '-'),
      ),
      _row(context, 'پاداش', _signed(result.bonus, '+')),
      _row(context, 'کسورات دستی', _signed(result.deductions, '-')),
    ];
  }

  Widget _row(BuildContext context, String label, String amount) {
    final pal = context.pal;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3.5),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: vazir(13, pal.textSecondary, weight: FontWeight.w500),
            ),
          ),
          const SizedBox(width: 12),
          Text(
            amount,
            style: vazir(13.5, pal.textPrimary, weight: FontWeight.w700),
          ),
        ],
      ),
    );
  }

  Widget _netRow(BuildContext context, num net, {bool grand = false}) {
    final pal = context.pal;
    return Row(
      children: [
        Expanded(
          child: Text(
            'خالص پرداختی',
            style: vazir(
              grand ? 14.5 : 13.5,
              pal.textPrimary,
              weight: FontWeight.w800,
            ),
          ),
        ),
        Text(
          Fmt.money(net),
          style: lalezar(grand ? 21 : 18, BizColors.limeDeep),
        ),
      ],
    );
  }
}

/// شیت ویرایش تنظیمات حقوق یک پرسنل؛ نتیجه را با [PayrollAdjustment]
/// برمی‌گرداند تا صفحه آن را در پرووایدر ذخیره کند.
class _PayrollSettingsSheet extends StatefulWidget {
  const _PayrollSettingsSheet({required this.employee, required this.current});

  final Employee employee;
  final PayrollAdjustment current;

  @override
  State<_PayrollSettingsSheet> createState() => _PayrollSettingsSheetState();
}

class _PayrollSettingsSheetState extends State<_PayrollSettingsSheet> {
  late final _salary = TextEditingController(
    text: amountText(widget.current.baseSalary),
  );
  late final _rate = TextEditingController(
    text: amountText(widget.current.commissionRatePercent),
  );
  late final _overtimeRate = TextEditingController(
    text: amountText(widget.current.overtimeHourlyRate),
  );
  late final _bonus = TextEditingController(
    text: amountText(widget.current.bonus),
  );
  late final _deductions = TextEditingController(
    text: amountText(widget.current.deductions),
  );
  late final _lateRate = TextEditingController(
    text: amountText(widget.current.lateDeductionHourlyRate),
  );
  late final _standardHours = TextEditingController(
    text: amountText(widget.current.standardWorkHoursPerDay),
  );
  late final _leaveQuota = TextEditingController(
    text: amountText(widget.current.annualLeaveQuotaDays),
  );
  late final List<({TextEditingController name, TextEditingController rate})>
  _serviceRows = [
    for (final entry in widget.current.serviceCommissionRates.entries)
      (
        name: TextEditingController(text: entry.key),
        rate: TextEditingController(text: amountText(entry.value)),
      ),
  ];
  String? _error;

  @override
  void dispose() {
    for (final controller in [
      _salary,
      _rate,
      _overtimeRate,
      _bonus,
      _deductions,
      _lateRate,
      _standardHours,
      _leaveQuota,
    ]) {
      controller.dispose();
    }
    for (final row in _serviceRows) {
      row.name.dispose();
      row.rate.dispose();
    }
    super.dispose();
  }

  /// عدد ورودی فارسی/لاتین؛ خالی = صفر، نامعتبر = null.
  num? _parse(String raw) {
    final cleaned = FaNum.toLatin(
      raw,
    ).replaceAll(RegExp(r'[,٬\s]'), '').replaceAll('٫', '.');
    if (cleaned.isEmpty) return 0;
    return num.tryParse(cleaned);
  }

  void _save() {
    String? fail(String message) {
      setState(() => _error = message);
      return null;
    }

    final salary = _parse(_salary.text);
    final rate = _parse(_rate.text);
    final overtimeRate = _parse(_overtimeRate.text);
    final bonus = _parse(_bonus.text);
    final deductions = _parse(_deductions.text);
    final lateRate = _parse(_lateRate.text);
    final standardHours = _parse(_standardHours.text);
    final leaveQuota = _parse(_leaveQuota.text);

    if ([
      salary,
      rate,
      overtimeRate,
      bonus,
      deductions,
      lateRate,
      standardHours,
      leaveQuota,
    ].any((v) => v == null)) {
      fail('یکی از عددها درست وارد نشده است؛ فقط عدد وارد کنید.');
      return;
    }
    if (salary! < 0 ||
        overtimeRate! < 0 ||
        bonus! < 0 ||
        deductions! < 0 ||
        lateRate! < 0) {
      fail('مبلغ‌ها نمی‌توانند منفی باشند.');
      return;
    }
    if (rate! < 0 || rate > 100) {
      fail('درصد پورسانت کلی باید بین صفر تا صد باشد.');
      return;
    }
    if (standardHours! <= 0 || standardHours > 24) {
      fail('ساعت کاری استاندارد روزانه باید بین ۱ تا ۲۴ ساعت باشد.');
      return;
    }
    if (_leaveQuota.text.trim().isEmpty || leaveQuota! < 0) {
      fail('سهمیهٔ مرخصی سالانه را به روز وارد کنید (صفر یا بیشتر).');
      return;
    }

    final serviceRates = <String, num>{};
    for (final row in _serviceRows) {
      final name = row.name.text.trim();
      final serviceRate = _parse(row.rate.text);
      if (name.isEmpty && row.rate.text.trim().isEmpty) continue;
      if (name.isEmpty) {
        fail('نام خدمتِ دارای پورسانت را وارد کنید.');
        return;
      }
      if (serviceRate == null || row.rate.text.trim().isEmpty) {
        fail('درصد پورسانت خدمت «$name» را وارد کنید.');
        return;
      }
      if (serviceRate < 0 || serviceRate > 100) {
        fail('درصد پورسانت خدمت «$name» باید بین صفر تا صد باشد.');
        return;
      }
      if (serviceRates.containsKey(name)) {
        fail('خدمت «$name» دوبار وارد شده است؛ یکی را حذف کنید.');
        return;
      }
      serviceRates[name] = serviceRate;
    }

    Navigator.pop(
      context,
      PayrollAdjustment(
        employeeId: widget.employee.id,
        baseSalary: salary,
        commissionRatePercent: rate,
        bonus: bonus,
        deductions: deductions,
        overtimeHourlyRate: overtimeRate,
        lateDeductionHourlyRate: lateRate,
        standardWorkHoursPerDay: standardHours,
        annualLeaveQuotaDays: leaveQuota,
        serviceCommissionRates: serviceRates,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    const decimal = TextInputType.numberWithOptions(decimal: true);
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * .92,
        ),
        decoration: BoxDecoration(
          color: pal.background,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'تنظیمات حقوق ${widget.employee.fullName}',
                          style: lalezar(20, pal.textPrimary),
                        ),
                        Text(
                          'پورسانت از فروش پرداخت‌شدهٔ فاکتورها محاسبه می‌شود.',
                          style: vazir(12, pal.textSecondary),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'بستن',
                    onPressed: () => Navigator.pop(context),
                    icon: HugeIcon(
                      icon: HugeIcons.strokeRoundedCancel01,
                      color: pal.textMuted,
                      size: 20,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              BizTextField(
                controller: _salary,
                label: 'حقوق ثابت ماهانه',
                suffix: 'تومان',
                keyboardType: decimal,
              ),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: BizTextField(
                      controller: _rate,
                      label: 'پورسانت کلی از فروش',
                      suffix: '٪',
                      keyboardType: decimal,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: BizTextField(
                      controller: _overtimeRate,
                      label: 'نرخ اضافه‌کاری ساعتی',
                      suffix: 'تومان',
                      keyboardType: decimal,
                    ),
                  ),
                ],
              ),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: BizTextField(
                      controller: _bonus,
                      label: 'پاداش این ماه',
                      suffix: 'تومان',
                      keyboardType: decimal,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: BizTextField(
                      controller: _deductions,
                      label: 'کسورات این ماه',
                      suffix: 'تومان',
                      keyboardType: decimal,
                    ),
                  ),
                ],
              ),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: BizTextField(
                      controller: _lateRate,
                      label: 'نرخ کسر تأخیر ساعتی (صفر = بدون کسر)',
                      suffix: 'تومان',
                      keyboardType: decimal,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: BizTextField(
                      controller: _standardHours,
                      label: 'ساعت کاری استاندارد روزانه',
                      suffix: 'ساعت',
                      keyboardType: decimal,
                    ),
                  ),
                ],
              ),
              BizTextField(
                controller: _leaveQuota,
                label: 'سهمیهٔ مرخصی سالانه',
                suffix: 'روز',
                keyboardType: decimal,
              ),
              const SectionTitle('پورسانت اختصاصی هر خدمت'),
              if (_serviceRows.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(
                    'هنوز پورسانت اختصاصی برای خدمتی ثبت نشده است. '
                    'برای هر خدمت یک ردیف اضافه کنید.',
                    style: vazir(12.5, pal.textMuted),
                  ),
                )
              else
                for (var i = 0; i < _serviceRows.length; i++)
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        flex: 3,
                        child: BizTextField(
                          controller: _serviceRows[i].name,
                          label: 'نام خدمت',
                          hint: 'مثلاً اصلاح مو',
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        flex: 2,
                        child: BizTextField(
                          controller: _serviceRows[i].rate,
                          label: 'پورسانت',
                          suffix: '٪',
                          keyboardType: decimal,
                        ),
                      ),
                      IconButton(
                        tooltip: 'حذف این خدمت',
                        onPressed: () => setState(() {
                          final removed = _serviceRows.removeAt(i);
                          removed.name.dispose();
                          removed.rate.dispose();
                        }),
                        icon: HugeIcon(
                          icon: HugeIcons.strokeRoundedDelete02,
                          color: pal.danger,
                          size: 20,
                        ),
                      ),
                    ],
                  ),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton.icon(
                  onPressed: () => setState(
                    () => _serviceRows.add((
                      name: TextEditingController(),
                      rate: TextEditingController(),
                    )),
                  ),
                  icon: const HugeIcon(
                    icon: HugeIcons.strokeRoundedAdd01,
                    color: BizColors.limeDeep,
                    size: 18,
                  ),
                  label: Text(
                    'افزودن خدمت',
                    style: vazir(
                      13,
                      BizColors.limeDeep,
                      weight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
              Text(
                'نرخ اختصاصی هر خدمت روی فیش نمایش داده و ذخیره می‌شود؛ '
                'مبلغ پورسانت فیش با درصد کلی از فروش پرداخت‌شدهٔ فاکتورها '
                'محاسبه می‌شود.',
                style: vazir(11.5, pal.textMuted),
              ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: pal.dangerSoft,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: pal.danger.withValues(alpha: .4)),
                  ),
                  child: Row(
                    children: [
                      HugeIcon(
                        icon: HugeIcons.strokeRoundedAlertCircle,
                        color: pal.danger,
                        size: 19,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _error!,
                          style: vazir(
                            12.5,
                            pal.textPrimary,
                            weight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: BizButton(
                      label: 'ذخیرهٔ تنظیمات',
                      icon: HugeIcons.strokeRoundedTick02,
                      expand: true,
                      onPressed: _save,
                    ),
                  ),
                  const SizedBox(width: 10),
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: Text('لغو', style: vazir(13.5, pal.textSecondary)),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
