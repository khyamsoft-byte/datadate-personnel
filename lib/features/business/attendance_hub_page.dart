import 'dart:async';
import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../app/theme/app_palette.dart';
import '../../core/utils/fa_num.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/jalali.dart';
import '../../data/mock/app_database.dart';
import '../../data/models/employee.dart';
import 'business_provider.dart';
import 'widgets.dart';

/// مرکز حضور و غیاب: ورود/خروج دستی، QR چرخشی و کد دستی جایگزین.
class AttendanceHubPage extends StatefulWidget {
  const AttendanceHubPage({super.key});

  @override
  State<AttendanceHubPage> createState() => _AttendanceHubPageState();
}

class _AttendanceHubPageState extends State<AttendanceHubPage> {
  String? _employeeId;
  final _codeController = TextEditingController();
  Timer? _timer;
  int _tick = 0;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _tick++);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _codeController.dispose();
    super.dispose();
  }

  /// کد چرخشی ۳۰ ثانیه‌ای؛ از شناسه پرسنل و پنجره زمانی ساخته می‌شود.
  String _rotatingCode(String employeeId) {
    final window = DateTime.now().millisecondsSinceEpoch ~/ 30000;
    var hash = 5381;
    for (final unit in 'datadate:$employeeId:$window'.codeUnits) {
      hash = ((hash * 33) ^ unit) & 0x7fffffff;
    }
    final n = hash % 1000000;
    return n.toString().padLeft(6, '0');
  }

  int get _secondsLeft =>
      30 - (DateTime.now().millisecondsSinceEpoch ~/ 1000) % 30;

  ({int start, int end}) _expected(Employee employee) {
    final weekday = JalaliDate.fromDateTime(DateTime.now()).weekday;
    final shifts = employee.shiftsFor(weekday);
    if (shifts.isEmpty) return (start: 9 * 60, end: 17 * 60);
    return (start: shifts.first.startMinutes, end: shifts.last.endMinutes);
  }

  Future<void> _toggle(Employee employee, {String method = 'دستی'}) async {
    final provider = context.read<BusinessSuiteProvider>();
    final open = provider.openEntryFor(employee.id);
    if (open == null) {
      final exp = _expected(employee);
      final entry = await provider.checkIn(
        employeeId: employee.id,
        employeeName: employee.fullName,
        expectedStartMinutes: exp.start,
        expectedEndMinutes: exp.end,
        method: method,
      );
      if (!mounted) return;
      showBizSnack(
        context,
        entry.lateMinutes > 0
            ? 'ورود ${employee.fullName} ثبت شد؛ ${Fmt.duration(entry.lateMinutes)} تأخیر.'
            : 'ورود ${employee.fullName} به‌موقع ثبت شد.',
      );
    } else {
      final closed = await provider.checkOut(employee.id);
      if (!mounted || closed == null) return;
      showBizSnack(
        context,
        'خروج ${employee.fullName} ثبت شد؛ کارکرد ${Fmt.duration(closed.workedMinutes)}'
        '${closed.overtimeMinutes > 0 ? ' و ${Fmt.duration(closed.overtimeMinutes)} اضافه‌کاری' : ''}.',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final provider = context.watch<BusinessSuiteProvider>();
    final db = context.watch<AppDatabase>();
    final employees = db.employees.where((e) => e.isActive).toList();
    _employeeId ??= employees.firstOrNull?.id;
    final selected = employees.where((e) => e.id == _employeeId).firstOrNull;
    final today = provider.todayEntries;
    final present = today.where((e) => e.isOpen).length;
    final lateCount = today.where((e) => e.lateMinutes > 0).length;

    return BizScaffold(
      title: 'حضور و غیاب',
      body: !provider.loaded
          ? const BizSkeletonList()
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 36),
              children: [
                BizHero(
                  title: JalaliDate.today().long,
                  subtitle:
                      '${FaNum.ofInt(present)} نفر حاضر | ${FaNum.ofInt(lateCount)} تأخیر امروز',
                  trailing: const Biz3dIcon('attendance', size: 84),
                ),
                const SizedBox(height: 14),
                const BizOfflineBanner(),
                if (employees.isEmpty)
                  const BizEmptyState(
                    icon3d: 'personnel',
                    title: 'پرسنلی ثبت نشده',
                    message:
                        'برای ثبت حضور، ابتدا از بخش پرسنل، همکاران را اضافه کنید.',
                  )
                else if (selected != null) ...[
                  const SectionTitle('انتخاب پرسنل'),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final e in employees)
                        BizChip(
                          label: e.fullName,
                          color: BizColors.limeDeep,
                          selected: e.id == selected.id,
                          onTap: () => setState(() => _employeeId = e.id),
                        ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  _checkCard(selected, provider),
                  const SectionTitle('QR حضور چرخشی'),
                  _qrCard(selected),
                ],
                const SectionTitle('حضور امروز'),
                if (today.isEmpty)
                  const BizEmptyState(
                    icon3d: 'attendance',
                    title: 'هنوز ورودی ثبت نشده',
                    message:
                        'با دکمه ورود یا اسکن QR، اولین حضور امروز را ثبت کنید.',
                  )
                else
                  for (final entry in today)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: BizCard(
                        child: Row(
                          children: [
                            Container(
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(
                                color: entry.isOpen
                                    ? BizColors.lime
                                    : pal.border,
                                borderRadius: BorderRadius.circular(14),
                              ),
                              alignment: Alignment.center,
                              child: HugeIcon(
                                icon: entry.isOpen
                                    ? HugeIcons.strokeRoundedLogin03
                                    : HugeIcons.strokeRoundedLogout03,
                                color: BizColors.onLime,
                                size: 21,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    entry.employeeName,
                                    style: vazir(
                                      14.5,
                                      pal.textPrimary,
                                      weight: FontWeight.w800,
                                    ),
                                  ),
                                  Text(
                                    'ورود ${Fmt.clock(entry.checkIn)}'
                                    '${entry.checkOut == null ? ' | در محل کار' : ' | خروج ${Fmt.clock(entry.checkOut!)}'}'
                                    ' | ${entry.method}',
                                    style: vazir(12, pal.textSecondary),
                                  ),
                                  Wrap(
                                    spacing: 6,
                                    children: [
                                      if (entry.lateMinutes > 0)
                                        BizChip(
                                          label:
                                              'تأخیر ${Fmt.duration(entry.lateMinutes)}',
                                          color: pal.warning,
                                        ),
                                      if (entry.overtimeMinutes > 0)
                                        BizChip(
                                          label:
                                              'اضافه‌کاری ${Fmt.duration(entry.overtimeMinutes)}',
                                          color: pal.success,
                                        ),
                                      if (!entry.isOpen)
                                        BizChip(
                                          label:
                                              'کارکرد ${Fmt.duration(entry.workedMinutes)}',
                                          color: pal.textSecondary,
                                        ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              tooltip: 'حذف رکورد',
                              onPressed: () =>
                                  provider.deleteAttendance(entry.id),
                              icon: HugeIcon(
                                icon: HugeIcons.strokeRoundedDelete02,
                                color: pal.danger,
                                size: 19,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
              ],
            ),
    );
  }

  Widget _checkCard(Employee employee, BusinessSuiteProvider provider) {
    final pal = context.pal;
    final open = provider.openEntryFor(employee.id);
    final exp = _expected(employee);
    return GlassPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      employee.fullName,
                      style: lalezar(19, pal.textPrimary),
                    ),
                    Text(
                      'شیفت امروز: ${Fmt.time(exp.start ~/ 60, exp.start % 60)} تا '
                      '${Fmt.time(exp.end ~/ 60, exp.end % 60)}',
                      style: vazir(12.5, pal.textSecondary),
                    ),
                    if (open != null)
                      Text(
                        'ورود ثبت‌شده: ${Fmt.clock(open.checkIn)}',
                        style: vazir(
                          12.5,
                          BizColors.limeDeep,
                          weight: FontWeight.w800,
                        ),
                      ),
                  ],
                ),
              ),
              BizChip(
                label: open == null ? 'خارج از محل' : 'حاضر',
                color: open == null ? pal.textMuted : pal.success,
              ),
            ],
          ),
          const SizedBox(height: 14),
          BizButton(
            label: open == null ? 'ثبت ورود' : 'ثبت خروج',
            icon: open == null
                ? HugeIcons.strokeRoundedLogin03
                : HugeIcons.strokeRoundedLogout03,
            dark: open != null,
            expand: true,
            onPressed: () => _toggle(employee),
          ),
        ],
      ),
    );
  }

  Widget _qrCard(Employee employee) {
    final pal = context.pal;
    final code = _rotatingCode(employee.id);
    // _tick فقط برای تازه‌سازی هر ثانیه است.
    final _ = _tick;
    return BizCard(
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: BizColors.lime, width: 2),
            ),
            child: QrImageView(
              data: 'datadate-attendance:${employee.id}:$code',
              size: 180,
              backgroundColor: Colors.white,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'کد حضور ${employee.fullName}: ${FaNum.convert(code)}',
            style: lalezar(18, pal.textPrimary),
          ),
          Text(
            'کد هر ۳۰ ثانیه عوض می‌شود؛ ${FaNum.ofInt(_secondsLeft)} ثانیه مانده.',
            style: vazir(12, pal.textSecondary),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: BizTextField(
                  controller: _codeController,
                  label: 'ورود دستی کد (جایگزین اسکن)',
                  keyboardType: TextInputType.number,
                ),
              ),
              const SizedBox(width: 10),
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: BizButton(
                  label: 'تأیید کد',
                  icon: HugeIcons.strokeRoundedQrCode,
                  onPressed: () async {
                    final entered = FaNum.toLatin(_codeController.text.trim());
                    if (entered == code) {
                      _codeController.clear();
                      await _toggle(employee, method: 'کد QR');
                    } else {
                      showBizSnack(
                        context,
                        'کد واردشده درست نیست یا منقضی شده؛ کد تازه را وارد کنید.',
                        error: true,
                      );
                    }
                  },
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
