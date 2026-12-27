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
import 'shifts_page.dart' show shiftStatusColor, shiftStatusIcon;
import 'widgets.dart';

/// آیکون اختصاصی هر نوع مرخصی.
List<List<dynamic>> leaveTypeIcon(LeaveType type) => switch (type) {
  LeaveType.annual => HugeIcons.strokeRoundedBeach02,
  LeaveType.sick => HugeIcons.strokeRoundedStethoscope,
  LeaveType.unpaid => HugeIcons.strokeRoundedWallet01,
  LeaveType.hourly => HugeIcons.strokeRoundedHourglass,
};

/// رنگ اختصاصی هر نوع مرخصی.
Color leaveTypeColor(LeaveType type) => switch (type) {
  LeaveType.annual => const Color(0xFF8B7CF0),
  LeaveType.sick => const Color(0xFFD96C5F),
  LeaveType.unpaid => const Color(0xFFE8A33D),
  LeaveType.hourly => BizColors.limeDeep,
};

String _daysText(num days) {
  final text = days == days.roundToDouble()
      ? FaNum.ofInt(days.round())
      : FaNum.convert(days.toStringAsFixed(1).replaceAll('.', '٫'));
  return '$text روز';
}

/// صفحهٔ مستقل مرخصی (مسیر ‎/leave‎).
class LeavePage extends StatelessWidget {
  const LeavePage({super.key});

  @override
  Widget build(BuildContext context) {
    return const BizScaffold(
      title: 'مرخصی‌ها',
      body: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(16, 8, 16, 36),
        child: LeaveBody(),
      ),
    );
  }
}

/// بدنهٔ مرخصی؛ هم در صفحهٔ مستقل و هم در تب «مرخصی» حضور استفاده می‌شود.
/// درخواست‌ها در [BusinessSuiteProvider] ذخیره می‌شوند (همان دادهٔ تقویم حضور
/// و محاسبهٔ حقوق)، نه ذخیره‌سازی جداگانه.
class LeaveBody extends StatefulWidget {
  const LeaveBody({super.key});

  @override
  State<LeaveBody> createState() => _LeaveBodyState();
}

class _LeaveBodyState extends State<LeaveBody> {
  String? _employeeId;
  LeaveType _type = LeaveType.annual;
  DateTime _start = DateTime.now().add(const Duration(days: 1));
  DateTime _end = DateTime.now().add(const Duration(days: 1));
  final _hoursController = TextEditingController();
  final _noteController = TextEditingController();
  bool _submitting = false;

  /// فیلتر فهرست: null = همه.
  RequestStatus? _filter;

  @override
  void dispose() {
    _hoursController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _pickDate({required bool isStart}) async {
    final current = isStart ? _start : _end;
    final picked = await showJalaliDatePicker(
      context,
      initial: JalaliDate.fromDateTime(current),
      minDate: isStart ? null : JalaliDate.fromDateTime(_start),
      title: isStart ? 'تاریخ شروع مرخصی' : 'تاریخ پایان مرخصی',
    );
    if (picked == null || !mounted) return;
    setState(() {
      if (isStart) {
        _start = picked.toDateTime();
        if (_end.isBefore(_start)) _end = _start;
      } else {
        _end = picked.toDateTime();
      }
    });
  }

  Future<void> _submit(Employee employee) async {
    final provider = context.read<BusinessSuiteProvider>();
    var hours = 0.0;
    if (_type == LeaveType.hourly) {
      hours = parseAmount(_hoursController.text).toDouble();
      if (hours <= 0 || hours > 24) {
        showBizSnack(
          context,
          'ساعت مرخصی را درست وارد کنید؛ عددی بیشتر از صفر و حداکثر ۲۴ ساعت.',
          error: true,
        );
        return;
      }
    }
    if (_type != LeaveType.hourly && _end.isBefore(_start)) {
      showBizSnack(
        context,
        'تاریخ پایان مرخصی نمی‌تواند قبل از تاریخ شروع باشد.',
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
          kind: RequestKind.leave,
          leaveType: _type,
          date: _start,
          endDate: _type == LeaveType.hourly ? _start : _end,
          hours: hours,
          note: _noteController.text.trim(),
        ),
      );
      _hoursController.clear();
      _noteController.clear();
      if (mounted) {
        showBizSnack(
          context,
          'درخواست مرخصی ${_type.label} ${employee.fullName} ثبت شد و در انتظار تأیید است.',
        );
      }
    } catch (_) {
      if (mounted) {
        showBizSnack(
          context,
          'ثبت درخواست مرخصی انجام نشد؛ دوباره تلاش کنید.',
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
          'درخواست مرخصی ${request.leaveType.label} ${request.employeeName} حذف شود؟',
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
    if (mounted) showBizSnack(context, 'درخواست مرخصی حذف شد.');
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
    final selected = employees.where((e) => e.id == _employeeId).firstOrNull;

    final allLeaves =
        provider.requests.where((r) => r.kind == RequestKind.leave).toList()
          ..sort((a, b) {
            final pending =
                (b.status == RequestStatus.pending ? 1 : 0) -
                (a.status == RequestStatus.pending ? 1 : 0);
            return pending != 0 ? pending : b.date.compareTo(a.date);
          });
    final pendingCount = allLeaves
        .where((r) => r.status == RequestStatus.pending)
        .length;
    final leaves = _filter == null
        ? allLeaves
        : allLeaves.where((r) => r.status == _filter).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        BizHero(
          title: 'مرخصی پرسنل',
          subtitle: pendingCount == 0
              ? 'درخواست، تأیید و ماندهٔ مرخصی هر همکار.'
              : '${FaNum.ofInt(pendingCount)} درخواست در انتظار تأیید شماست.',
          trailing: const ClearGlassCircle(
            size: 96,
            child: Biz3dIcon('shifts', size: 76),
          ),
        ),
        const SectionTitle('انتخاب پرسنل'),
        if (employees.isEmpty)
          const BizEmptyState(
            icon3d: 'personnel',
            title: 'پرسنلی ثبت نشده',
            message:
                'برای ثبت مرخصی، ابتدا از بخش پرسنل همکاران را اضافه کنید.',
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
            SectionTitle('مانده مرخصی ${selected.fullName}'),
            _balanceCard(selected, provider),
            const SectionTitle('درخواست مرخصی جدید'),
            _requestForm(selected),
          ],
        ],
        SectionTitle(
          'درخواست‌های مرخصی',
          action: pendingCount == 0
              ? null
              : BizChip(
                  label: '${FaNum.ofInt(pendingCount)} در انتظار تأیید',
                  color: pal.warning,
                  icon: HugeIcons.strokeRoundedHourglass,
                ),
        ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            BizChip(
              label: 'همه',
              color: BizColors.limeDeep,
              icon: HugeIcons.strokeRoundedLayers01,
              selected: _filter == null,
              onTap: () => setState(() => _filter = null),
            ),
            for (final status in RequestStatus.values)
              BizChip(
                label: status.label,
                color: shiftStatusColor(context, status),
                icon: shiftStatusIcon(status),
                selected: _filter == status,
                onTap: () => setState(() => _filter = status),
              ),
          ],
        ),
        const SizedBox(height: 12),
        if (leaves.isEmpty)
          BizEmptyState(
            icon3d: 'shifts',
            title: _filter == null
                ? 'درخواست مرخصی ثبت نشده'
                : 'درخواستی با این وضعیت نیست',
            message: _filter == null
                ? 'از فرم بالا اولین درخواست مرخصی را ثبت کنید.'
                : 'فیلتر دیگری را انتخاب کنید یا درخواست تازه‌ای ثبت کنید.',
          )
        else
          for (var i = 0; i < leaves.length; i++)
            StaggeredEntrance(
              index: i,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _leaveCard(leaves[i], provider),
              ),
            ),
      ],
    );
  }

  Widget _balanceCard(Employee employee, BusinessSuiteProvider provider) {
    final pal = context.pal;
    final quota = provider.payrollFor(employee.id).annualLeaveQuotaDays;
    final used = provider.leaveUsedDays(employee.id);
    final balance = provider.leaveBalanceDays(employee.id);
    final ratio = quota <= 0 ? 0.0 : (used / quota).clamp(0.0, 1.0).toDouble();
    return GlassPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Biz3dIcon('personnel', size: 52),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      employee.fullName,
                      style: lalezar(18, pal.textPrimary),
                    ),
                    Text(
                      'سهمیه و ماندهٔ مرخصی استحقاقی امسال',
                      style: vazir(12, pal.textSecondary),
                    ),
                  ],
                ),
              ),
              BizChip(
                label: 'مانده ${_daysText(balance)}',
                color: balance < 0 ? pal.danger : pal.success,
                icon: HugeIcons.strokeRoundedBeach02,
                selected: balance >= 0,
              ),
            ],
          ),
          const SizedBox(height: 14),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
              value: ratio,
              minHeight: 10,
              backgroundColor: pal.surfaceAlt,
              valueColor: AlwaysStoppedAnimation(
                balance < 0 ? pal.danger : BizColors.lime,
              ),
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              _balanceStat(
                'سهمیه سالانه',
                _daysText(quota),
                HugeIcons.strokeRoundedCalendar03,
              ),
              _balanceStat(
                'استفاده‌شده',
                _daysText(used),
                HugeIcons.strokeRoundedCalendarCheckIn01,
              ),
              _balanceStat(
                'مانده',
                _daysText(balance),
                HugeIcons.strokeRoundedBeach02,
                highlight: true,
              ),
            ],
          ),
          if (balance < 0) ...[
            const SizedBox(height: 10),
            Text(
              'مرخصی استفاده‌شده از سهمیهٔ سالانه بیشتر شده است.',
              style: vazir(12.5, pal.danger, weight: FontWeight.w700),
            ),
          ],
        ],
      ),
    );
  }

  Widget _balanceStat(
    String label,
    String value,
    List<List<dynamic>> icon, {
    bool highlight = false,
  }) {
    final pal = context.pal;
    return Expanded(
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 4),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
        decoration: BoxDecoration(
          color: highlight
              ? BizColors.blackGlass
              : pal.surfaceAlt.withValues(alpha: .6),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: highlight ? BizColors.blackGlass : pal.border,
          ),
        ),
        child: Column(
          children: [
            HugeIcon(
              icon: icon,
              size: 19,
              color: highlight ? BizColors.lime : BizColors.limeDeep,
            ),
            const SizedBox(height: 6),
            Text(
              value,
              style: vazir(
                14,
                highlight ? Colors.white : pal.textPrimary,
                weight: FontWeight.w900,
              ),
            ),
            Text(
              label,
              style: vazir(
                11,
                highlight ? Colors.white.withValues(alpha: .65) : pal.textMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _requestForm(Employee employee) {
    final pal = context.pal;
    final hourly = _type == LeaveType.hourly;
    final days = hourly
        ? null
        : DateTime(_end.year, _end.month, _end.day)
                  .difference(DateTime(_start.year, _start.month, _start.day))
                  .inDays +
              1;
    return GlassPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              HugeIcon(
                icon: leaveTypeIcon(_type),
                color: leaveTypeColor(_type),
                size: 22,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'مرخصی ${_type.label} برای ${employee.fullName}',
                  style: lalezar(17, pal.textPrimary),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final type in LeaveType.values)
                BizChip(
                  label: type.label,
                  color: leaveTypeColor(type),
                  icon: leaveTypeIcon(type),
                  selected: _type == type,
                  onTap: () => setState(() => _type = type),
                ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: BizButton(
                  label:
                      '${hourly ? 'تاریخ' : 'از'}: ${JalaliDate.fromDateTime(_start).long}',
                  icon: HugeIcons.strokeRoundedCalendar03,
                  dark: true,
                  expand: true,
                  onPressed: () => _pickDate(isStart: true),
                ),
              ),
              if (!hourly) ...[
                const SizedBox(width: 10),
                Expanded(
                  child: BizButton(
                    label: 'تا: ${JalaliDate.fromDateTime(_end).long}',
                    icon: HugeIcons.strokeRoundedCalendarCheckIn01,
                    dark: true,
                    expand: true,
                    onPressed: () => _pickDate(isStart: false),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 12),
          if (hourly)
            BizTextField(
              controller: _hoursController,
              label: 'تعداد ساعت مرخصی',
              hint: 'مثلاً ۲٫۵',
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              suffix: 'ساعت',
            )
          else
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: BizChip(
                label: 'مدت مرخصی: ${_daysText(days ?? 1)}',
                color: leaveTypeColor(_type),
                icon: HugeIcons.strokeRoundedCalendar03,
              ),
            ),
          BizTextField(
            controller: _noteController,
            label: 'توضیح (اختیاری)',
            hint: 'دلیل یا توضیح درخواست',
            maxLines: 2,
          ),
          BizButton(
            label: _submitting ? 'در حال ثبت…' : 'ثبت درخواست مرخصی',
            icon: leaveTypeIcon(_type),
            expand: true,
            onPressed: _submitting ? null : () => _submit(employee),
          ),
        ],
      ),
    );
  }

  Widget _leaveCard(ShiftRequest request, BusinessSuiteProvider provider) {
    final pal = context.pal;
    final pending = request.status == RequestStatus.pending;
    final hourly = request.leaveType == LeaveType.hourly;
    final range = hourly
        ? '${JalaliDate.fromDateTime(request.date).long} · ${FaNum.convert(request.hours.toString().replaceAll('.0', ''))} ساعت'
        : '${JalaliDate.fromDateTime(request.date).long}'
              '${request.endDate == null || request.endDate == request.date ? '' : ' تا ${JalaliDate.fromDateTime(request.endDate!).long}'}'
              ' · ${_daysText(request.leaveDays)}';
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
                  icon: leaveTypeIcon(request.leaveType),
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
                      '${request.employeeName} · مرخصی ${request.leaveType.label}',
                      style: vazir(
                        14.5,
                        pal.textPrimary,
                        weight: FontWeight.w800,
                      ),
                    ),
                    Text(range, style: vazir(12.5, pal.textSecondary)),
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
                    label: 'تأیید مرخصی',
                    icon: HugeIcons.strokeRoundedTick02,
                    expand: true,
                    onPressed: () async {
                      await provider.setRequestStatus(
                        request.id,
                        RequestStatus.approved,
                      );
                      if (mounted) {
                        showBizSnack(
                          context,
                          'مرخصی ${request.employeeName} تأیید شد.',
                        );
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
                        showBizSnack(
                          context,
                          'مرخصی ${request.employeeName} رد شد.',
                        );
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
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: BizColors.lime, width: 1.8),
      ),
      child: card,
    );
  }
}
