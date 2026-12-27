import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:provider/provider.dart';

import '../../app/theme/app_palette.dart';
import '../../core/utils/fa_num.dart';
import '../../core/utils/formatters.dart';
import '../../data/mock/app_database.dart';
import '../../data/models/employee.dart';
import '../../data/models/enums.dart';
import 'business_models.dart';
import 'business_provider.dart';
import 'invoice_pdf.dart';
import 'widgets.dart';

/// مرکز حقوق و پورسانت: تنظیمات هر پرسنل، محاسبه از فاکتورهای پرداخت‌شده
/// و نوبت‌های تکمیل‌شده، فیش حقوقی و خروجی CSV.
class PayrollHubPage extends StatelessWidget {
  const PayrollHubPage({super.key});

  num _appointmentSales(AppDatabase db, String employeeId) => db.appointments
      .where(
        (a) =>
            a.employeeId == employeeId &&
            a.status == AppointmentStatus.completed,
      )
      .fold<num>(0, (s, a) => s + a.price);

  Future<void> _editAdjustment(
    BuildContext context,
    Employee employee,
    PayrollAdjustment current,
  ) async {
    final salary = TextEditingController(text: amountText(current.baseSalary));
    final rate = TextEditingController(
      text: amountText(current.commissionRatePercent),
    );
    final bonus = TextEditingController(text: amountText(current.bonus));
    final deductions = TextEditingController(
      text: amountText(current.deductions),
    );
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          'تنظیمات حقوق ${employee.fullName}',
          style: lalezar(18, ctx.pal.textPrimary),
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              BizTextField(
                controller: salary,
                label: 'حقوق پایه ماهانه',
                suffix: 'تومان',
                keyboardType: TextInputType.number,
              ),
              BizTextField(
                controller: rate,
                label: 'درصد پورسانت از فروش پرداخت‌شده',
                suffix: '٪',
                keyboardType: TextInputType.number,
              ),
              BizTextField(
                controller: bonus,
                label: 'پاداش',
                suffix: 'تومان',
                keyboardType: TextInputType.number,
              ),
              BizTextField(
                controller: deductions,
                label: 'کسورات',
                suffix: 'تومان',
                keyboardType: TextInputType.number,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text('لغو', style: vazir(13, ctx.pal.textSecondary)),
          ),
          BizButton(label: 'ذخیره', onPressed: () => Navigator.pop(ctx, true)),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    final rateValue = parseAmount(rate.text);
    if (rateValue < 0 || rateValue > 100) {
      showBizSnack(
        context,
        'درصد پورسانت باید بین صفر تا صد باشد.',
        error: true,
      );
      return;
    }
    await context.read<BusinessSuiteProvider>().setPayrollAdjustment(
      PayrollAdjustment(
        employeeId: employee.id,
        baseSalary: parseAmount(salary.text),
        commissionRatePercent: rateValue,
        bonus: parseAmount(bonus.text),
        deductions: parseAmount(deductions.text),
      ),
    );
    if (context.mounted) showBizSnack(context, 'تنظیمات حقوق ذخیره شد.');
  }

  void _showPayslip(
    BuildContext context,
    Employee employee,
    PayrollAdjustment adj,
    PayrollResult result,
    String businessName,
  ) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          'فیش حقوقی ${employee.fullName}',
          style: lalezar(19, ctx.pal.textPrimary),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _row(ctx, 'حقوق پایه', result.baseSalary),
            _row(ctx, 'فروش مبنای پورسانت', result.sales),
            _row(
              ctx,
              'پورسانت (${Fmt.percent(adj.commissionRatePercent)})',
              result.commission,
            ),
            _row(ctx, 'پاداش', result.bonus),
            _row(ctx, 'کسورات', -result.deductions),
            const Divider(height: 20),
            _row(ctx, 'خالص پرداختی', result.net, grand: true),
            const SizedBox(height: 8),
            Text(
              'به حروف: ${moneyInWords(result.net)}',
              style: vazir(12, ctx.pal.textSecondary, weight: FontWeight.w700),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text('بستن', style: vazir(13, ctx.pal.textSecondary)),
          ),
          BizButton(
            label: 'اشتراک PDF فیش',
            icon: HugeIcons.strokeRoundedPdf01,
            onPressed: () => sharePayslipPdf(
              employeeName: employee.fullName,
              businessName: businessName,
              result: result,
              commissionRatePercent: adj.commissionRatePercent,
            ),
          ),
        ],
      ),
    );
  }

  Widget _row(
    BuildContext context,
    String label,
    num value, {
    bool grand = false,
  }) {
    final pal = context.pal;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: vazir(
              grand ? 14.5 : 13,
              pal.textPrimary,
              weight: grand ? FontWeight.w900 : FontWeight.w500,
            ),
          ),
          Text(
            Fmt.money(value),
            style: grand
                ? lalezar(17, BizColors.limeDeep)
                : vazir(13, pal.textPrimary, weight: FontWeight.w700),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final provider = context.watch<BusinessSuiteProvider>();
    final db = context.watch<AppDatabase>();
    final employees = db.employees.where((e) => e.isActive).toList();

    PayrollResult resultFor(Employee e) => provider.payrollResultFor(
      e.id,
      extraSales: _appointmentSales(db, e.id),
    );

    final totalNet = employees.fold<num>(0, (s, e) => s + resultFor(e).net);
    final totalCommission = employees.fold<num>(
      0,
      (s, e) => s + resultFor(e).commission,
    );

    return BizScaffold(
      title: 'حقوق و پورسانت',
      actions: [
        IconButton(
          tooltip: 'خروجی CSV حقوق',
          onPressed: employees.isEmpty
              ? null
              : () => shareTextFile(
                  'payroll.csv',
                  provider.csvPayroll([
                    for (final e in employees) (id: e.id, name: e.fullName),
                  ]),
                  subject: 'گزارش حقوق و پورسانت',
                ),
          icon: HugeIcon(
            icon: HugeIcons.strokeRoundedDownload04,
            color: pal.textPrimary,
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
                  title: 'جمع خالص پرداختی تیم',
                  subtitle: 'پورسانت این دوره: ${Fmt.money(totalCommission)}',
                  trailing: const Biz3dIcon('payroll', size: 84),
                  child: CounterText(
                    value: totalNet,
                    money: true,
                    style: lalezar(30, BizColors.lime),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'مبنای پورسانت: فاکتورهای پرداخت‌شده منتسب به پرسنل + نوبت‌های تکمیل‌شده.',
                  style: vazir(12, pal.textMuted),
                ),
                const SectionTitle('پرسنل'),
                if (employees.isEmpty)
                  const BizEmptyState(
                    icon3d: 'payroll',
                    title: 'پرسنلی برای محاسبه حقوق نیست',
                    message:
                        'ابتدا پرسنل را اضافه کنید تا حقوق و پورسانتشان محاسبه شود.',
                  )
                else
                  for (final e in employees) ...[
                    _employeeCard(context, e, provider, resultFor(e)),
                    const SizedBox(height: 10),
                  ],
              ],
            ),
    );
  }

  Widget _employeeCard(
    BuildContext context,
    Employee e,
    BusinessSuiteProvider provider,
    PayrollResult result,
  ) {
    final pal = context.pal;
    final adj = provider.payrollFor(e.id);
    final configured = adj.baseSalary > 0 || adj.commissionRatePercent > 0;
    return BizCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 22,
                backgroundColor: BizColors.black,
                child: Text(e.initials, style: lalezar(16, BizColors.lime)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      e.fullName,
                      style: vazir(
                        15,
                        pal.textPrimary,
                        weight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      e.title.isEmpty
                          ? e.role.label
                          : '${e.title} | ${e.role.label}',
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
                    style: lalezar(17, pal.textPrimary),
                  ),
                  Text('خالص پرداختی', style: vazir(11, pal.textMuted)),
                ],
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              BizChip(
                label: 'پایه ${Fmt.compactMoneyShort(result.baseSalary)}',
                color: pal.textSecondary,
              ),
              BizChip(
                label: 'فروش ${Fmt.compactMoneyShort(result.sales)}',
                color: BizColors.limeDeep,
              ),
              BizChip(
                label:
                    'پورسانت ${Fmt.percent(adj.commissionRatePercent)} = ${Fmt.compactMoneyShort(result.commission)}',
                color: pal.success,
              ),
              if (result.bonus > 0)
                BizChip(
                  label: 'پاداش ${Fmt.compactMoneyShort(result.bonus)}',
                  color: pal.success,
                ),
              if (result.deductions > 0)
                BizChip(
                  label: 'کسورات ${Fmt.compactMoneyShort(result.deductions)}',
                  color: pal.danger,
                ),
              if (!configured)
                BizChip(label: 'حقوق تنظیم نشده', color: pal.warning),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: BizButton(
                  label: configured ? 'ویرایش حقوق' : 'تنظیم حقوق',
                  icon: HugeIcons.strokeRoundedSettings01,
                  expand: true,
                  onPressed: () => _editAdjustment(context, e, adj),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: BizButton(
                  label: 'فیش حقوقی',
                  icon: HugeIcons.strokeRoundedReceiptText,
                  dark: true,
                  expand: true,
                  onPressed: () => _showPayslip(
                    context,
                    e,
                    adj,
                    result,
                    provider.profile.name,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'فاکتورهای پرداخت‌شده: ${Fmt.money(provider.paidSalesForStaff(e.id))}'
            ' | تعداد فاکتور منتسب: ${FaNum.ofInt(provider.invoices.where((i) => i.staffId == e.id).length)}',
            style: vazir(11.5, pal.textMuted),
          ),
        ],
      ),
    );
  }
}
