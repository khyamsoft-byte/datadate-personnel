import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:provider/provider.dart';

import '../../app/theme/app_palette.dart';
import '../../core/utils/fa_num.dart';
import '../../core/utils/jalali.dart';
import '../../core/widgets/jalali_picker.dart';
import '../../data/local/app_database.dart';
import '../../data/models/employee.dart';
import 'business_models.dart';
import 'business_provider.dart';
import 'widgets.dart';

/// آیکون اختصاصی هر وضعیت درخواست.
List<List<dynamic>> shiftStatusIcon(RequestStatus status) => switch (status) {
  RequestStatus.pending => HugeIcons.strokeRoundedHourglass,
  RequestStatus.approved => HugeIcons.strokeRoundedCheckmarkCircle02,
  RequestStatus.rejected => HugeIcons.strokeRoundedCancelCircle,
};

Color shiftStatusColor(BuildContext context, RequestStatus status) =>
    switch (status) {
      RequestStatus.pending => context.pal.warning,
      RequestStatus.approved => context.pal.success,
      RequestStatus.rejected => context.pal.danger,
    };

/// صفحهٔ مستقل شیفت‌ها (مسیر ‎/shifts‎).
class ShiftsPage extends StatelessWidget {
  const ShiftsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const BizScaffold(
      title: 'شیفت‌ها',
      body: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(16, 8, 16, 36),
        child: ShiftsBody(),
      ),
    );
  }
}

/// بدنهٔ شیفت‌ها؛ هم در صفحهٔ مستقل و هم در تب «شیفت‌ها»ی حضور استفاده می‌شود.
/// برنامهٔ هفتگی هر پرسنل (شنبه تا جمعه) + فرم و فهرست جابه‌جایی شیفت.
class ShiftsBody extends StatefulWidget {
  const ShiftsBody({super.key});

  @override
  State<ShiftsBody> createState() => _ShiftsBodyState();
}

class _ShiftsBodyState extends State<ShiftsBody> {
  String? _employeeId;
  String? _swapEmployeeId;
  String? _counterpartId;
  DateTime _swapDate = DateTime.now().add(const Duration(days: 1));
  final _noteController = TextEditingController();
  bool _submitting = false;

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _submitSwap(List<Employee> employees) async {
    final provider = context.read<BusinessSuiteProvider>();
    final employee = employees
        .where((e) => e.id == _swapEmployeeId)
        .firstOrNull;
    final counterpart = employees
        .where((e) => e.id == _counterpartId)
        .firstOrNull;
    if (employee == null) {
      showBizSnack(context, 'پرسنل درخواست‌دهنده را انتخاب کنید.', error: true);
      return;
    }
    if (counterpart == null) {
      showBizSnack(
        context,
        'همکاری که شیفت با او جابه‌جا می‌شود را انتخاب کنید.',
        error: true,
      );
      return;
    }
    if (counterpart.id == employee.id) {
      showBizSnack(
        context,
        'جابه‌جایی شیفت با خود پرسنل ممکن نیست؛ همکار دیگری را انتخاب کنید.',
        error: true,
      );
      return;
    }
    setState(() => _submitting = true);
    try {
      await provider.addRequest(
        ShiftRequest(
          id: BusinessSuiteProvider.newId(),
          employeeId: employee.id,
          employeeName: employee.fullName,
          kind: RequestKind.swap,
          date: _swapDate,
          swapWithId: counterpart.id,
          swapWithName: counterpart.fullName,
          note: _noteController.text.trim(),
        ),
      );
      _noteController.clear();
      if (mounted) {
        showBizSnack(
          context,
          'درخواست جابه‌جایی شیفت ${employee.fullName} ثبت شد و در انتظار تأیید است.',
        );
      }
    } catch (_) {
      if (mounted) {
        showBizSnack(
          context,
          'ثبت درخواست انجام نشد؛ دوباره تلاش کنید.',
          error: true,
        );
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _confirmDelete(ShiftRequest request) async {
    final provider = context.read<BusinessSuiteProvider>();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('حذف درخواست', style: lalezar(18, ctx.pal.textPrimary)),
        content: Text(
          'درخواست جابه‌جایی شیفت ${request.employeeName} حذف شود؟',
          style: vazir(13.5, ctx.pal.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text('انصراف', style: vazir(13, ctx.pal.textSecondary)),
          ),
          BizButton(
            label: 'حذف',
            icon: HugeIcons.strokeRoundedDelete02,
            dark: true,
            onPressed: () => Navigator.pop(ctx, true),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    await provider.deleteRequest(request.id);
    if (mounted) showBizSnack(context, 'درخواست حذف شد.');
  }

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final provider = context.watch<BusinessSuiteProvider>();
    final db = context.watch<AppDatabase>();
    final employees = db.employees.where((e) => e.isActive).toList();

    if (!provider.loaded) return const BizSkeletonList(count: 3);

    if (!employees.any((e) => e.id == _employeeId)) {
      _employeeId = employees.firstOrNull?.id;
    }
    if (!employees.any((e) => e.id == _swapEmployeeId)) {
      _swapEmployeeId = employees.firstOrNull?.id;
    }
    if (!employees.any(
      (e) => e.id == _counterpartId && e.id != _swapEmployeeId,
    )) {
      _counterpartId = employees
          .where((e) => e.id != _swapEmployeeId)
          .firstOrNull
          ?.id;
    }
    final selected = employees.where((e) => e.id == _employeeId).firstOrNull;
    final swaps =
        provider.requests.where((r) => r.kind == RequestKind.swap).toList()
          ..sort((a, b) {
            final pending =
                (b.status == RequestStatus.pending ? 1 : 0) -
                (a.status == RequestStatus.pending ? 1 : 0);
            return pending != 0 ? pending : b.date.compareTo(a.date);
          });
    final pendingCount = swaps
        .where((r) => r.status == RequestStatus.pending)
        .length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        BizHero(
          title: 'برنامه هفتگی تیم',
          subtitle: 'شنبه تا جمعه؛ امروز با حلقهٔ لایم مشخص شده است.',
          trailing: const Biz3dIcon('shifts', size: 84),
        ),
        const SectionTitle('انتخاب پرسنل'),
        if (employees.isEmpty)
          const BizEmptyState(
            icon3d: 'personnel',
            title: 'پرسنلی ثبت نشده',
            message:
                'پس از افزودن پرسنل و تنظیم شیفت در بخش پرسنل، برنامهٔ هفتگی اینجا ساخته می‌شود.',
          )
        else ...[
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final e in employees)
                BizChip(
                  label: e.title.isEmpty
                      ? e.fullName
                      : '${e.fullName} · ${e.title}',
                  color: BizColors.limeDeep,
                  icon: HugeIcons.strokeRoundedUserCheck01,
                  selected: selected != null && e.id == selected.id,
                  onTap: () => setState(() => _employeeId = e.id),
                ),
            ],
          ),
          if (selected != null) ...[
            SectionTitle(
              'شیفت هفتگی ${selected.fullName}',
              action: BizChip(
                label: '${FaNum.ofInt(_workDays(selected))} روز کاری در هفته',
                color: BizColors.limeDeep,
                icon: HugeIcons.strokeRoundedCalendar03,
              ),
            ),
            _weekCard(selected),
          ],
          const SectionTitle('درخواست جابه‌جایی شیفت'),
          _swapForm(employees),
        ],
        SectionTitle(
          'درخواست‌های جابه‌جایی',
          action: pendingCount == 0
              ? null
              : BizChip(
                  label: '${FaNum.ofInt(pendingCount)} در انتظار تأیید',
                  color: pal.warning,
                  icon: HugeIcons.strokeRoundedHourglass,
                ),
        ),
        if (swaps.isEmpty)
          const BizEmptyState(
            icon3d: 'shifts',
            title: 'درخواست جابه‌جایی ثبت نشده',
            message:
                'از فرم بالا، جابه‌جایی شیفت بین دو همکار را ثبت کنید تا برای تأیید اینجا بیاید.',
          )
        else
          for (var i = 0; i < swaps.length; i++)
            StaggeredEntrance(
              index: i,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _swapCard(swaps[i], provider),
              ),
            ),
      ],
    );
  }

  int _workDays(Employee employee) => [
    for (var d = 0; d < 7; d++) d,
  ].where((d) => employee.shiftsFor(d).isNotEmpty).length;

  /// تاریخ شمسی هر روز از هفتهٔ جاری (شنبهٔ این هفته تا جمعه).
  JalaliDate _dateOfWeekday(int weekday) {
    final today = JalaliDate.today();
    return today.addDays(weekday - today.weekday);
  }

  Widget _weekCard(Employee employee) {
    final pal = context.pal;
    final todayWeekday = JalaliDate.today().weekday;
    if (_workDays(employee) == 0) {
      return BizCard(
        child: Row(
          children: [
            const Biz3dIcon('shifts', size: 56),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'شیفتی برای ${employee.fullName} تعریف نشده',
                    style: vazir(14, pal.textPrimary, weight: FontWeight.w800),
                  ),
                  Text(
                    'از بخش پرسنل، روزهای کاری و ساعت شیفت را تنظیم کنید تا برنامهٔ هفتگی کامل شود.',
                    style: vazir(12.5, pal.textSecondary),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }
    return BizCard(
      padding: const EdgeInsets.all(12),
      child: Column(
        children: [
          for (var d = 0; d < 7; d++) ...[
            if (d > 0) const SizedBox(height: 8),
            _dayRow(employee, d, isToday: d == todayWeekday),
          ],
        ],
      ),
    );
  }

  Widget _dayRow(Employee employee, int weekday, {required bool isToday}) {
    final pal = context.pal;
    final shifts = employee.shiftsFor(weekday);
    final date = _dateOfWeekday(weekday);
    final isFriday = weekday == 6;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: isToday
            ? BizColors.lime.withValues(alpha: .22)
            : pal.surfaceAlt.withValues(alpha: .55),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isToday ? BizColors.lime : pal.border,
          width: isToday ? 1.8 : 1,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: shifts.isEmpty ? pal.border : BizColors.black,
              borderRadius: BorderRadius.circular(14),
            ),
            alignment: Alignment.center,
            child: HugeIcon(
              icon: shifts.isEmpty
                  ? HugeIcons.strokeRoundedMoon01
                  : HugeIcons.strokeRoundedBriefcase01,
              color: shifts.isEmpty ? pal.textMuted : BizColors.lime,
              size: 21,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      JalaliDate.weekdayNames[weekday],
                      style: vazir(
                        14,
                        isFriday ? pal.danger : pal.textPrimary,
                        weight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(date.short, style: vazir(11.5, pal.textMuted)),
                    if (isToday) ...[
                      const SizedBox(width: 8),
                      BizChip(
                        label: 'امروز',
                        color: BizColors.limeDeep,
                        icon: HugeIcons.strokeRoundedSun01,
                        selected: true,
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 3),
                if (shifts.isEmpty)
                  Text(
                    isFriday ? 'تعطیل (جمعه)' : 'تعطیل',
                    style: vazir(12.5, pal.textMuted),
                  )
                else
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final shift in shifts)
                        BizChip(
                          label: shift.label,
                          color: BizColors.limeDeep,
                          icon: HugeIcons.strokeRoundedClock01,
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

  Widget _swapForm(List<Employee> employees) {
    final pal = context.pal;
    return GlassPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const HugeIcon(
                icon: HugeIcons.strokeRoundedArrowLeftRight,
                color: BizColors.limeDeep,
                size: 22,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'جابه‌جایی شیفت با همکار',
                  style: lalezar(17, pal.textPrimary),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          BizDropdown<String>(
            label: 'پرسنل درخواست‌دهنده',
            value: _swapEmployeeId ?? employees.first.id,
            items: [
              for (final e in employees)
                DropdownMenuItem(value: e.id, child: Text(e.fullName)),
            ],
            onChanged: (v) => setState(() {
              _swapEmployeeId = v;
              if (_counterpartId == v) {
                _counterpartId = employees
                    .where((e) => e.id != v)
                    .firstOrNull
                    ?.id;
              }
            }),
          ),
          if (employees.length > 1)
            BizDropdown<String>(
              label: 'جابه‌جایی با همکار',
              value:
                  _counterpartId ??
                  employees.where((e) => e.id != _swapEmployeeId).first.id,
              items: [
                for (final e in employees.where((e) => e.id != _swapEmployeeId))
                  DropdownMenuItem(value: e.id, child: Text(e.fullName)),
              ],
              onChanged: (v) => setState(() => _counterpartId = v),
            ),
          if (employees.length < 2)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(
                'برای جابه‌جایی شیفت دست‌کم دو پرسنل فعال لازم است.',
                style: vazir(12.5, pal.danger, weight: FontWeight.w700),
              ),
            ),
          BizButton(
            label:
                'تاریخ جابه‌جایی: ${JalaliDate.fromDateTime(_swapDate).long}',
            icon: HugeIcons.strokeRoundedCalendar03,
            dark: true,
            expand: true,
            onPressed: () async {
              final picked = await showJalaliDatePicker(
                context,
                initial: JalaliDate.fromDateTime(_swapDate),
                title: 'تاریخ جابه‌جایی شیفت',
              );
              if (picked != null && mounted) {
                setState(() => _swapDate = picked.toDateTime());
              }
            },
          ),
          const SizedBox(height: 12),
          BizTextField(
            controller: _noteController,
            label: 'توضیح (اختیاری)',
            hint: 'مثلاً: شیفت صبح با شیفت عصر عوض شود',
            maxLines: 2,
          ),
          BizButton(
            label: _submitting ? 'در حال ثبت…' : 'ثبت درخواست جابه‌جایی',
            icon: HugeIcons.strokeRoundedArrowLeftRight,
            expand: true,
            onPressed: _submitting || employees.length < 2
                ? null
                : () => _submitSwap(employees),
          ),
        ],
      ),
    );
  }

  Widget _swapCard(ShiftRequest request, BusinessSuiteProvider provider) {
    final pal = context.pal;
    final pending = request.status == RequestStatus.pending;
    final card = BizCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: pending ? BizColors.lime : BizColors.black,
                  borderRadius: BorderRadius.circular(14),
                ),
                alignment: Alignment.center,
                child: HugeIcon(
                  icon: HugeIcons.strokeRoundedArrowLeftRight,
                  color: pending ? BizColors.onLime : BizColors.lime,
                  size: 21,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${request.employeeName} ⇄ ${request.swapWithName}',
                      style: vazir(
                        14.5,
                        pal.textPrimary,
                        weight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      JalaliDate.fromDateTime(request.date).long,
                      style: vazir(12.5, pal.textSecondary),
                    ),
                    if (request.note.isNotEmpty)
                      Text(request.note, style: vazir(12.5, pal.textMuted)),
                  ],
                ),
              ),
              BizChip(
                label: request.status.label,
                color: shiftStatusColor(context, request.status),
                icon: shiftStatusIcon(request.status),
              ),
              IconButton(
                tooltip: 'حذف درخواست',
                onPressed: () => _confirmDelete(request),
                icon: HugeIcon(
                  icon: HugeIcons.strokeRoundedDelete02,
                  color: pal.danger,
                  size: 19,
                ),
              ),
            ],
          ),
          if (pending) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: BizButton(
                    label: 'تأیید جابه‌جایی',
                    icon: HugeIcons.strokeRoundedTick02,
                    expand: true,
                    onPressed: () async {
                      await provider.setRequestStatus(
                        request.id,
                        RequestStatus.approved,
                      );
                      if (mounted) {
                        showBizSnack(context, 'جابه‌جایی شیفت تأیید شد.');
                      }
                    },
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: BizButton(
                    label: 'رد کردن',
                    icon: HugeIcons.strokeRoundedCancel01,
                    dark: true,
                    expand: true,
                    onPressed: () async {
                      await provider.setRequestStatus(
                        request.id,
                        RequestStatus.rejected,
                      );
                      if (mounted) {
                        showBizSnack(context, 'درخواست جابه‌جایی رد شد.');
                      }
                    },
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
    if (!pending) return card;
    // درخواست در انتظار با قاب لایم برجسته می‌شود.
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: BizColors.lime, width: 1.8),
      ),
      child: card,
    );
  }
}
