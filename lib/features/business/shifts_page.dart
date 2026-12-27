import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:provider/provider.dart';

import '../../app/theme/app_palette.dart';
import '../../core/utils/jalali.dart';
import '../../data/mock/app_database.dart';
import 'business_models.dart';
import 'business_provider.dart';
import 'widgets.dart';

/// نمای هفتگی شیفت‌ها + درخواست مرخصی/جابه‌جایی و تأیید/رد آن‌ها.
class ShiftsPage extends StatelessWidget {
  const ShiftsPage({super.key});

  Future<void> _createRequest(BuildContext context) async {
    final db = context.read<AppDatabase>();
    final employees = db.employees.where((e) => e.isActive).toList();
    if (employees.isEmpty) {
      showBizSnack(
        context,
        'ابتدا پرسنل را در بخش پرسنل اضافه کنید.',
        error: true,
      );
      return;
    }
    var employee = employees.first;
    var kind = RequestKind.leave;
    var date = DateTime.now().add(const Duration(days: 1));
    final note = TextEditingController();
    final swapWith = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: Text('درخواست جدید', style: lalezar(18, ctx.pal.textPrimary)),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final e in employees)
                      BizChip(
                        label: e.fullName,
                        color: BizColors.limeDeep,
                        selected: employee.id == e.id,
                        onTap: () => setLocal(() => employee = e),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 6,
                  children: [
                    for (final k in RequestKind.values)
                      BizChip(
                        label: k.label,
                        color: BizColors.limeDeep,
                        selected: kind == k,
                        onTap: () => setLocal(() => kind = k),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                BizButton(
                  label: 'تاریخ: ${JalaliDate.fromDateTime(date).long}',
                  icon: HugeIcons.strokeRoundedCalendar03,
                  dark: true,
                  expand: true,
                  onPressed: () async {
                    final picked = await showDatePicker(
                      context: ctx,
                      initialDate: date,
                      firstDate: DateTime.now().subtract(
                        const Duration(days: 30),
                      ),
                      lastDate: DateTime.now().add(const Duration(days: 365)),
                      helpText: 'تاریخ درخواست',
                      cancelText: 'لغو',
                      confirmText: 'تأیید',
                    );
                    if (picked != null) setLocal(() => date = picked);
                  },
                ),
                const SizedBox(height: 12),
                if (kind == RequestKind.swap)
                  BizTextField(
                    controller: swapWith,
                    label: 'جابه‌جایی با (نام همکار)',
                  ),
                BizTextField(controller: note, label: 'توضیح', maxLines: 2),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text('لغو', style: vazir(13, ctx.pal.textSecondary)),
            ),
            BizButton(
              label: 'ثبت درخواست',
              onPressed: () => Navigator.pop(ctx, true),
            ),
          ],
        ),
      ),
    );
    if (ok != true || !context.mounted) return;
    await context.read<BusinessSuiteProvider>().addRequest(
      ShiftRequest(
        id: BusinessSuiteProvider.newId(),
        employeeId: employee.id,
        employeeName: employee.fullName,
        kind: kind,
        date: date,
        note: note.text.trim(),
        swapWithName: swapWith.text.trim(),
      ),
    );
    if (context.mounted)
      showBizSnack(context, 'درخواست ثبت شد و در انتظار تأیید است.');
  }

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final provider = context.watch<BusinessSuiteProvider>();
    final db = context.watch<AppDatabase>();
    final employees = db.employees.where((e) => e.isActive).toList();
    final todayWeekday = JalaliDate.today().weekday;

    return BizScaffold(
      title: 'شیفت‌ها و مرخصی',
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: BizColors.lime,
        foregroundColor: BizColors.onLime,
        onPressed: () => _createRequest(context),
        icon: const HugeIcon(
          icon: HugeIcons.strokeRoundedAdd01,
          color: BizColors.onLime,
          size: 20,
        ),
        label: Text(
          'درخواست جدید',
          style: vazir(14, BizColors.onLime, weight: FontWeight.w800),
        ),
      ),
      body: !provider.loaded
          ? const BizSkeletonList()
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
              children: [
                const BizHero(
                  title: 'برنامه هفتگی تیم',
                  subtitle: 'شنبه تا جمعه؛ امروز با لایم مشخص شده است.',
                  trailing: Biz3dIcon('shifts', size: 84),
                ),
                const SectionTitle('جدول شیفت هفتگی'),
                if (employees.isEmpty)
                  const BizEmptyState(
                    icon3d: 'personnel',
                    title: 'پرسنلی ثبت نشده',
                    message:
                        'پس از افزودن پرسنل و تنظیم شیفت، جدول هفتگی اینجا ساخته می‌شود.',
                  )
                else
                  BizCard(
                    padding: const EdgeInsets.all(10),
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Table(
                        defaultColumnWidth: const FixedColumnWidth(104),
                        children: [
                          TableRow(
                            children: [
                              _headCell(context, 'پرسنل'),
                              for (var d = 0; d < 7; d++)
                                _headCell(
                                  context,
                                  JalaliDate.weekdayNames[d],
                                  highlight: d == todayWeekday,
                                ),
                            ],
                          ),
                          for (final e in employees)
                            TableRow(
                              children: [
                                Padding(
                                  padding: const EdgeInsets.all(8),
                                  child: Text(
                                    e.fullName,
                                    style: vazir(
                                      12.5,
                                      pal.textPrimary,
                                      weight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                                for (var d = 0; d < 7; d++)
                                  Padding(
                                    padding: const EdgeInsets.all(6),
                                    child: e.shiftsFor(d).isEmpty
                                        ? Text(
                                            'تعطیل',
                                            style: vazir(11.5, pal.textMuted),
                                            textAlign: TextAlign.center,
                                          )
                                        : Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 6,
                                              vertical: 6,
                                            ),
                                            decoration: BoxDecoration(
                                              color: d == todayWeekday
                                                  ? BizColors.lime
                                                  : BizColors.black,
                                              borderRadius:
                                                  BorderRadius.circular(10),
                                            ),
                                            child: Text(
                                              e
                                                  .shiftsFor(d)
                                                  .map((s) => s.label)
                                                  .join('\n'),
                                              textAlign: TextAlign.center,
                                              style: vazir(
                                                11,
                                                d == todayWeekday
                                                    ? BizColors.onLime
                                                    : Colors.white,
                                                weight: FontWeight.w700,
                                              ),
                                            ),
                                          ),
                                  ),
                              ],
                            ),
                        ],
                      ),
                    ),
                  ),
                SectionTitle(
                  'درخواست‌ها',
                  action: provider.pendingRequests.isEmpty
                      ? null
                      : BizChip(
                          label: '${provider.pendingRequests.length} در انتظار',
                          color: pal.warning,
                        ),
                ),
                if (provider.requests.isEmpty)
                  BizEmptyState(
                    icon3d: 'shifts',
                    title: 'درخواستی ثبت نشده',
                    message:
                        'درخواست مرخصی یا جابه‌جایی شیفت را از دکمه پایین ثبت کنید.',
                    actionLabel: 'ثبت درخواست',
                    onAction: () => _createRequest(context),
                  )
                else
                  for (final r in provider.requests)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: BizCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                HugeIcon(
                                  icon: r.kind == RequestKind.leave
                                      ? HugeIcons.strokeRoundedBeach02
                                      : HugeIcons.strokeRoundedRefresh,
                                  color: BizColors.limeDeep,
                                  size: 22,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        '${r.kind.label} — ${r.employeeName}',
                                        style: vazir(
                                          14.5,
                                          pal.textPrimary,
                                          weight: FontWeight.w800,
                                        ),
                                      ),
                                      Text(
                                        '${JalaliDate.fromDateTime(r.date).long}'
                                        '${r.swapWithName.isEmpty ? '' : ' | با ${r.swapWithName}'}'
                                        '${r.note.isEmpty ? '' : ' | ${r.note}'}',
                                        style: vazir(12, pal.textSecondary),
                                      ),
                                    ],
                                  ),
                                ),
                                BizChip(
                                  label: r.status.label,
                                  color: switch (r.status) {
                                    RequestStatus.pending => pal.warning,
                                    RequestStatus.approved => pal.success,
                                    RequestStatus.rejected => pal.danger,
                                  },
                                ),
                              ],
                            ),
                            if (r.status == RequestStatus.pending) ...[
                              const SizedBox(height: 12),
                              Row(
                                children: [
                                  Expanded(
                                    child: BizButton(
                                      label: 'تأیید',
                                      icon: HugeIcons.strokeRoundedTick02,
                                      expand: true,
                                      onPressed: () =>
                                          provider.setRequestStatus(
                                            r.id,
                                            RequestStatus.approved,
                                          ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: BizButton(
                                      label: 'رد کردن',
                                      icon: HugeIcons.strokeRoundedCancel01,
                                      dark: true,
                                      expand: true,
                                      onPressed: () =>
                                          provider.setRequestStatus(
                                            r.id,
                                            RequestStatus.rejected,
                                          ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
              ],
            ),
    );
  }

  Widget _headCell(
    BuildContext context,
    String text, {
    bool highlight = false,
  }) {
    final pal = context.pal;
    return Padding(
      padding: const EdgeInsets.all(8),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: vazir(
          12.5,
          highlight ? BizColors.limeDeep : pal.textSecondary,
          weight: FontWeight.w900,
        ),
      ),
    );
  }
}
