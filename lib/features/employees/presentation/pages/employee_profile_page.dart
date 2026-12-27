import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:provider/provider.dart';

import '../../../../app/theme/app_palette.dart';
import '../../../../core/utils/fa_num.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../data/local/app_database.dart';
import '../../../../data/models/employee.dart';
import '../../../business/business_provider.dart';
import '../../../business/widgets.dart';

/// پروفایل پرسنل (مرحله ۴): سمت/بخش، حقوق و پورسانت، حضور و مانده مرخصی.
class EmployeeProfilePage extends StatelessWidget {
  const EmployeeProfilePage({super.key, required this.employeeId});

  final String employeeId;

  static String _num(num value) => FaNum.convert(amountText(value));

  static String _initials(String fullName) {
    final parts = fullName.trim().split(RegExp(r'\s+'))
      ..removeWhere((p) => p.isEmpty);
    if (parts.isEmpty) return '؟';
    String firstChar(String s) => String.fromCharCode(s.runes.first);
    if (parts.length == 1) return firstChar(parts.first);
    return '${firstChar(parts.first)}${firstChar(parts.last)}';
  }

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final db = context.watch<AppDatabase>();
    final provider = context.watch<BusinessSuiteProvider>();
    Employee? found;
    for (final e in db.employees) {
      if (e.id == employeeId) {
        found = e;
        break;
      }
    }

    if (found == null) {
      return BizScaffold(
        title: 'پروفایل پرسنل',
        body: BizEmptyState(
          icon3d: 'personnel',
          title: 'پرسنل یافت نشد',
          message:
              'اطلاعاتی برای این شناسه در فهرست پرسنل وجود ندارد؛ ممکن است حذف یا غیرفعال شده باشد.',
          actionLabel: 'بازگشت به پرسنل',
          onAction: () => context.go('/employees'),
        ),
      );
    }

    final employee = found;
    final now = DateTime.now();
    final payroll = provider.payrollFor(employee.id);
    final monthSales = provider.monthSalesForStaff(employee.id);
    final monthCommission = monthSales * payroll.commissionRatePercent / 100;
    final monthEntries = provider.attendance
        .where(
          (e) =>
              e.employeeId == employee.id &&
              e.checkIn.year == now.year &&
              e.checkIn.month == now.month,
        )
        .toList();
    final presentDays = monthEntries
        .map((e) => '${e.checkIn.year}-${e.checkIn.month}-${e.checkIn.day}')
        .toSet()
        .length;
    final lateCount = monthEntries.where((e) => e.lateMinutes > 0).length;
    final lateMinutes = provider.lateMinutesInMonth(employee.id);
    final leaveBalance = provider.leaveBalanceDays(employee.id);
    final leaveUsed = provider.leaveUsedDays(employee.id);
    final serviceRates = payroll.serviceCommissionRates.entries.toList()
      ..sort((a, b) => a.key.compareTo(b.key));

    return BizScaffold(
      title: 'پروفایل پرسنل',
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 36),
        children: [
          StaggeredEntrance(
            index: 0,
            child: _ProfileHeader(
              employee: employee,
              provider: provider,
              now: now,
              monthSales: monthSales,
              monthCommission: monthCommission,
              initials: _initials(employee.fullName),
            ),
          ),
          const SizedBox(height: 14),
          StaggeredEntrance(
            index: 1,
            child: ChipFilterRow(
              children: [
                BizChip(
                  label: 'حضور و غیاب',
                  icon: HugeIcons.strokeRoundedClock01,
                  color: BizColors.limeDeep,
                  onTap: () =>
                      context.push('/employees/${employee.id}/attendance'),
                ),
                BizChip(
                  label: 'مرخصی‌ها',
                  icon: HugeIcons.strokeRoundedBeach02,
                  color: pal.info,
                  onTap: () => context.push('/employees/${employee.id}/leaves'),
                ),
                BizChip(
                  label: 'حقوق و پورسانت',
                  icon: HugeIcons.strokeRoundedPercent,
                  color: BizColors.limeDeep,
                  onTap: () =>
                      context.push('/employees/${employee.id}/finance'),
                ),
                BizChip(
                  label: 'برنامه کاری',
                  icon: HugeIcons.strokeRoundedCalendar03,
                  color: BizColors.limeDeep,
                  onTap: () =>
                      context.push('/employees/${employee.id}/schedule'),
                ),
                BizChip(
                  label: 'عملکرد',
                  icon: HugeIcons.strokeRoundedChartLineData01,
                  color: BizColors.limeDeep,
                  onTap: () =>
                      context.push('/employees/${employee.id}/analytics'),
                ),
                BizChip(
                  label: 'اعلان‌ها',
                  icon: HugeIcons.strokeRoundedNotification01,
                  color: pal.warning,
                  onTap: () =>
                      context.push('/employees/${employee.id}/notices'),
                ),
              ],
            ),
          ),
          SectionTitle(
            'مشخصات و حقوق',
            action: Text(
              employee.fullName,
              style: vazir(12.5, BizColors.limeDeep, weight: FontWeight.w700),
            ),
          ),
          StaggeredEntrance(
            index: 2,
            child: Column(
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: _KpiTile(
                        icon: HugeIcons.strokeRoundedBriefcase01,
                        label: 'سمت و بخش',
                        value: employee.title.trim().isEmpty
                            ? 'ثبت نشده'
                            : employee.title.trim(),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _KpiTile(
                        icon: HugeIcons.strokeRoundedWallet01,
                        label: 'حقوق ثابت ماهانه',
                        value: payroll.baseSalary > 0
                            ? Fmt.money(payroll.baseSalary)
                            : 'ثبت نشده',
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: _KpiTile(
                        icon: HugeIcons.strokeRoundedPercent,
                        label: 'درصد پورسانت کلی',
                        value: payroll.commissionRatePercent > 0
                            ? '${Fmt.percent(payroll.commissionRatePercent)} فروش شخصی'
                            : 'بدون پورسانت کلی',
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _KpiTile(
                        icon: HugeIcons.strokeRoundedCoins01,
                        label: 'پورسانت هر خدمت',
                        value: serviceRates.isEmpty
                            ? 'ثبت نشده'
                            : serviceRates
                                  .map(
                                    (e) => '${e.key} ${Fmt.percent(e.value)}',
                                  )
                                  .join(' · '),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: _KpiTile(
                        icon: HugeIcons.strokeRoundedCheckmarkCircle02,
                        label: 'حضور این ماه',
                        value: presentDays == 0
                            ? 'حضوری ثبت نشده'
                            : '${FaNum.ofInt(presentDays)} روز'
                                  '${lateCount > 0 ? ' · ${FaNum.ofInt(lateCount)} تأخیر (${FaNum.ofInt(lateMinutes)} دقیقه)' : ' · بدون تأخیر'}',
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _KpiTile(
                        icon: HugeIcons.strokeRoundedBeach02,
                        label: 'مانده مرخصی',
                        value:
                            '${_num(leaveBalance)} روز از ${_num(payroll.annualLeaveQuotaDays)} روز'
                            '${leaveUsed > 0 ? ' · ${_num(leaveUsed)} روز استفاده‌شده' : ''}',
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SectionTitle('پورسانت هر خدمت'),
          StaggeredEntrance(
            index: 3,
            child: BizCard(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              child: serviceRates.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      child: Row(
                        children: [
                          HugeIcon(
                            icon: HugeIcons.strokeRoundedPercent,
                            color: pal.textMuted,
                            size: 20,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'پورسانت خدمتی برای این پرسنل ثبت نشده است.',
                              style: vazir(13, pal.textSecondary),
                            ),
                          ),
                        ],
                      ),
                    )
                  : Column(
                      children: [
                        for (var i = 0; i < serviceRates.length; i++) ...[
                          if (i > 0) Divider(height: 1, color: pal.border),
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            child: Row(
                              children: [
                                Container(
                                  width: 38,
                                  height: 38,
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    color: BizColors.lime.withValues(
                                      alpha: .22,
                                    ),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: const HugeIcon(
                                    icon: HugeIcons.strokeRoundedPercent,
                                    color: BizColors.limeDeep,
                                    size: 18,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    serviceRates[i].key,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: vazir(
                                      14,
                                      pal.textPrimary,
                                      weight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                BizChip(
                                  label: Fmt.percent(serviceRates[i].value),
                                  color: BizColors.limeDeep,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
            ),
          ),
          if (employee.email.isNotEmpty || employee.startedAt != null) ...[
            const SectionTitle('اطلاعات تماس و همکاری'),
            BizCard(
              child: Column(
                children: [
                  _InfoRow(
                    icon: HugeIcons.strokeRoundedCall02,
                    label: 'شماره تماس',
                    value: Fmt.phone(employee.phone),
                  ),
                  if (employee.email.isNotEmpty)
                    _InfoRow(
                      icon: HugeIcons.strokeRoundedMail01,
                      label: 'ایمیل',
                      value: employee.email,
                    ),
                  if (employee.startedAt != null)
                    _InfoRow(
                      icon: HugeIcons.strokeRoundedCalendar03,
                      label: 'شروع همکاری',
                      value: Fmt.jalaliDate(employee.startedAt!),
                    ),
                  _InfoRow(
                    icon: HugeIcons.strokeRoundedIdentification,
                    label: 'وضعیت همکاری',
                    value: employee.employmentStatus.label,
                    last: true,
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 20),
          StaggeredEntrance(
            index: 4,
            child: Row(
              children: [
                Expanded(
                  child: BizButton(
                    label: 'فیش حقوقی این ماه',
                    icon: HugeIcons.strokeRoundedWallet01,
                    dark: true,
                    expand: true,
                    onPressed: () => context.push('/payroll'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: BizButton(
                    label: 'ویرایش پرسنل',
                    icon: HugeIcons.strokeRoundedEdit02,
                    expand: true,
                    onPressed: () =>
                        context.push('/employees/${employee.id}/edit'),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// هدر مشکی شیشه‌ای پروفایل با فروش و پورسانت ماه.
class _ProfileHeader extends StatelessWidget {
  const _ProfileHeader({
    required this.employee,
    required this.provider,
    required this.now,
    required this.monthSales,
    required this.monthCommission,
    required this.initials,
  });

  final Employee employee;
  final BusinessSuiteProvider provider;
  final DateTime now;
  final num monthSales, monthCommission;
  final String initials;

  Widget _statusChip(BuildContext context) {
    final pal = context.pal;
    final status = employee.employmentStatus;
    if (status == EmployeeStatus.inactive ||
        status == EmployeeStatus.suspended) {
      return BizChip(
        label: status.label,
        icon: HugeIcons.strokeRoundedUserRemove01,
        color: pal.danger,
      );
    }
    if (status == EmployeeStatus.onLeave ||
        provider.isOnApprovedLeave(employee.id, now)) {
      return BizChip(
        label: 'مرخصی',
        icon: HugeIcons.strokeRoundedBeach02,
        color: pal.info,
      );
    }
    final today =
        provider.todayEntries.where((e) => e.employeeId == employee.id).toList()
          ..sort((a, b) => a.checkIn.compareTo(b.checkIn));
    if (today.isEmpty) {
      return BizChip(
        label: 'غایب',
        icon: HugeIcons.strokeRoundedClock01,
        color: pal.textMuted,
      );
    }
    final late = today.first.lateMinutes;
    if (late > 0) {
      return BizChip(
        label: 'تأخیر ${FaNum.ofInt(late)} دقیقه',
        icon: HugeIcons.strokeRoundedAlarmClock,
        color: pal.warning,
      );
    }
    return BizChip(
      label: 'حاضر',
      icon: HugeIcons.strokeRoundedCheckmarkCircle02,
      color: BizColors.limeDeep,
    );
  }

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
      decoration: BoxDecoration(
        gradient: pal.heroFill,
        borderRadius: BorderRadius.circular(26),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 58,
                height: 58,
                alignment: Alignment.center,
                decoration: const BoxDecoration(
                  color: BizColors.lime,
                  shape: BoxShape.circle,
                ),
                child: Text(initials, style: lalezar(20, BizColors.onLime)),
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
                      style: lalezar(22, Colors.white),
                    ),
                    Text(
                      [
                        if (employee.title.trim().isNotEmpty)
                          employee.title.trim(),
                        Fmt.phone(employee.phone),
                      ].join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: vazir(12.5, Colors.white.withValues(alpha: .65)),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              _statusChip(context),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: FrostedBox(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'فروش این ماه',
                        style: vazir(11.5, Colors.white.withValues(alpha: .65)),
                      ),
                      const SizedBox(height: 2),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: AlignmentDirectional.centerStart,
                        child: CounterText(
                          value: monthSales,
                          money: true,
                          style: lalezar(19, BizColors.lime),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FrostedBox(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'پورسانت این ماه',
                        style: vazir(11.5, Colors.white.withValues(alpha: .65)),
                      ),
                      const SizedBox(height: 2),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: AlignmentDirectional.centerStart,
                        child: Text(
                          Fmt.money(monthCommission),
                          style: lalezar(19, Colors.white),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _KpiTile extends StatelessWidget {
  const _KpiTile({
    required this.icon,
    required this.label,
    required this.value,
  });

  final List<List<dynamic>> icon;
  final String label, value;

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    return BizCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              HugeIcon(icon: icon, color: BizColors.limeDeep, size: 17),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: vazir(12, pal.textMuted, weight: FontWeight.w600),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            value,
            style: vazir(14.5, pal.textPrimary, weight: FontWeight.w800),
          ),
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.icon,
    required this.label,
    required this.value,
    this.last = false,
  });

  final List<List<dynamic>> icon;
  final String label, value;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    return Padding(
      padding: EdgeInsets.only(bottom: last ? 0 : 12),
      child: Row(
        children: [
          HugeIcon(icon: icon, color: BizColors.limeDeep, size: 18),
          const SizedBox(width: 10),
          SizedBox(
            width: 110,
            child: Text(label, style: vazir(12.5, pal.textMuted)),
          ),
          Expanded(
            child: Text(
              value,
              style: vazir(13.5, pal.textPrimary, weight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}
