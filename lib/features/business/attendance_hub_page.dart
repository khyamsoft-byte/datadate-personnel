import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../app/theme/app_palette.dart';
import '../../core/utils/fa_num.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/jalali.dart';
import '../../data/local/app_database.dart';
import '../../data/models/employee.dart';
import 'business_models.dart';
import 'business_provider.dart';
import 'leave_page.dart';
import 'shifts_page.dart';
import 'widgets.dart';

/// وضعیت یک روز در تقویم حضور.
enum _DayStatus {
  present('حاضر', Color(0xFF4CAF7D), HugeIcons.strokeRoundedCheckmarkCircle02),
  late('تأخیر', Color(0xFFE8A33D), HugeIcons.strokeRoundedClock01),
  absent('غیبت', Color(0xFFD96C5F), HugeIcons.strokeRoundedCancelCircle),
  leave('مرخصی', Color(0xFF8B7CF0), HugeIcons.strokeRoundedBeach02),
  holiday('تعطیل', Color(0xFF9A9AA3), HugeIcons.strokeRoundedMoon01),
  upcoming('پیش‌رو', Color(0xFF9A9AA3), HugeIcons.strokeRoundedCalendar03);

  const _DayStatus(this.label, this.color, this.icon);
  final String label;
  final Color color;
  final List<List<dynamic>> icon;
}

/// مرکز حضور و حقوق (مرحلهٔ ۴): تب‌های حضور و غیاب / شیفت‌ها / مرخصی / حقوق.
/// فعال/غیرفعال‌کردن QR از تنظیمات > حضور و غیاب است؛ وقتی خاموش باشد فقط دکمهٔ
/// دستی ورود/خروج دیده می‌شود و هیچ QR یا کدی نمایش داده نمی‌شود.
class AttendanceHubPage extends StatefulWidget {
  const AttendanceHubPage({super.key});

  @override
  State<AttendanceHubPage> createState() => _AttendanceHubPageState();
}

class _AttendanceHubPageState extends State<AttendanceHubPage> {
  int _tab = 0;
  String? _employeeId;
  final _codeController = TextEditingController();
  Timer? _timer;
  bool _qrOn = false;

  /// ماه نمایشی تقویم (روز اول ماه) و جهت حرکت برای انیمیشن جابه‌جایی ماه.
  JalaliDate _month = JalaliDate(
    JalaliDate.today().year,
    JalaliDate.today().month,
    1,
  );
  int _monthDirection = 1;

  static const _tabs = <(String, List<List<dynamic>>)>[
    ('حضور و غیاب', HugeIcons.strokeRoundedCalendarCheckIn01),
    ('شیفت‌ها', HugeIcons.strokeRoundedCalendar03),
    ('مرخصی', HugeIcons.strokeRoundedBeach02),
    ('حقوق', HugeIcons.strokeRoundedWallet01),
  ];

  @override
  void initState() {
    super.initState();
    // تازه‌سازی هر ثانیه فقط وقتی QR فعال است (کد چرخشی و شمارش معکوس).
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && _qrOn && _tab == 0) setState(() {});
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _codeController.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------- کد چرخشی QR

  /// کد چرخشی ۳۰ ثانیه‌ای؛ از شناسهٔ پرسنل و پنجرهٔ زمانی ساخته می‌شود.
  String _rotatingCode(String employeeId, {int windowOffset = 0}) {
    final window =
        DateTime.now().millisecondsSinceEpoch ~/ 30000 + windowOffset;
    var hash = 5381;
    for (final unit in 'datadate:$employeeId:$window'.codeUnits) {
      hash = ((hash * 33) ^ unit) & 0x7fffffff;
    }
    return (hash % 1000000).toString().padLeft(6, '0');
  }

  int get _secondsLeft =>
      30 - (DateTime.now().millisecondsSinceEpoch ~/ 1000) % 30;

  bool _codeIsValid(String employeeId, String entered) =>
      entered == _rotatingCode(employeeId) ||
      entered == _rotatingCode(employeeId, windowOffset: -1);

  // ---------------------------------------------------------- ثبت ورود/خروج

  ({int start, int end, bool hasShift}) _expected(Employee employee) {
    final weekday = JalaliDate.today().weekday;
    final shifts = employee.shiftsFor(weekday);
    if (shifts.isEmpty) return (start: 9 * 60, end: 17 * 60, hasShift: false);
    return (
      start: shifts.first.startMinutes,
      end: shifts.last.endMinutes,
      hasShift: true,
    );
  }

  Future<void> _toggle(Employee employee, {String method = 'دستی'}) async {
    final provider = context.read<BusinessSuiteProvider>();
    try {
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
        if (!mounted) return;
        if (closed == null) {
          showBizSnack(
            context,
            'ورود بازی برای ${employee.fullName} پیدا نشد؛ صفحه را تازه کنید.',
            error: true,
          );
          return;
        }
        showBizSnack(
          context,
          'خروج ${employee.fullName} ثبت شد؛ کارکرد ${Fmt.duration(closed.workedMinutes)}'
          '${closed.overtimeMinutes > 0 ? ' و ${Fmt.duration(closed.overtimeMinutes)} اضافه‌کاری' : ''}.',
        );
      }
    } catch (_) {
      if (mounted) {
        showBizSnack(
          context,
          'ثبت حضور انجام نشد؛ دوباره تلاش کنید.',
          error: true,
        );
      }
    }
  }

  Future<void> _submitCode(Employee employee) async {
    final entered = FaNum.toLatin(_codeController.text.trim());
    if (entered.isEmpty) {
      showBizSnack(context, 'کد دستی امروز را وارد کنید.', error: true);
      return;
    }
    if (!_codeIsValid(employee.id, entered)) {
      showBizSnack(
        context,
        'کد واردشده درست نیست یا منقضی شده؛ کد تازه را وارد کنید.',
        error: true,
      );
      return;
    }
    _codeController.clear();
    await _toggle(employee, method: 'کد QR');
  }

  // ---------------------------------------------------------- تقویم

  List<AttendanceEntry> _entriesOn(
    BusinessSuiteProvider provider,
    String employeeId,
    DateTime day,
  ) =>
      provider
          .entriesForDay(day)
          .where((e) => e.employeeId == employeeId)
          .toList()
        ..sort((a, b) => a.checkIn.compareTo(b.checkIn));

  ShiftRequest? _approvedLeaveOn(
    BusinessSuiteProvider provider,
    String employeeId,
    DateTime day,
  ) => provider.requests
      .where(
        (r) =>
            r.kind == RequestKind.leave &&
            r.employeeId == employeeId &&
            r.status == RequestStatus.approved &&
            r.coversDay(day),
      )
      .firstOrNull;

  _DayStatus _statusOf(
    BusinessSuiteProvider provider,
    Employee employee,
    JalaliDate date,
  ) {
    final day = date.toDateTime();
    final entries = _entriesOn(provider, employee.id, day);
    if (entries.isNotEmpty) {
      return entries.first.lateMinutes > 0
          ? _DayStatus.late
          : _DayStatus.present;
    }
    if (provider.isOnApprovedLeave(employee.id, day)) {
      return _DayStatus.leave;
    }
    if (date.weekday == 6 || employee.shiftsFor(date.weekday).isEmpty) {
      return _DayStatus.holiday;
    }
    // امروز هنوز تمام نشده؛ غیبت فقط برای روزهای کاری گذشته حساب می‌شود.
    if (!date.isBefore(JalaliDate.today())) return _DayStatus.upcoming;
    return _DayStatus.absent;
  }

  void _moveMonth(int delta) {
    setState(() {
      _monthDirection = delta;
      _month = _month.addMonths(delta);
    });
  }

  void _goToday() {
    final today = JalaliDate.today();
    setState(() {
      _monthDirection = JalaliDate(today.year, today.month, 1).isBefore(_month)
          ? -1
          : 1;
      _month = JalaliDate(today.year, today.month, 1);
    });
  }

  // ---------------------------------------------------------- ساخت صفحه

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<BusinessSuiteProvider>();
    _qrOn = provider.qrAttendanceEnabled;

    return BizScaffold(
      title: 'حضور و حقوق',
      body: !provider.loaded
          ? const BizSkeletonList()
          : SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 124),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _tabBar(),
                  const SizedBox(height: 16),
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 550),
                    switchInCurve: Curves.easeOutCubic,
                    switchOutCurve: Curves.easeInOutCubic,
                    transitionBuilder: (child, animation) => FadeTransition(
                      opacity: animation,
                      child: SlideTransition(
                        position: Tween<Offset>(
                          begin: const Offset(0, .015),
                          end: Offset.zero,
                        ).animate(animation),
                        child: child,
                      ),
                    ),
                    child: KeyedSubtree(
                      key: ValueKey(_tab),
                      child: switch (_tab) {
                        1 => const ShiftsBody(),
                        2 => const LeaveBody(),
                        _ => _attendanceTab(provider),
                      },
                    ),
                  ),
                ],
              ),
            ),
    );
  }

  /// سلکتور تب‌ها هم‌سبک تب‌های دورهٔ پیشخوان: کانتینر سفید/سطحی با
  /// بوردر و سایهٔ نرم؛ در تم روشن گزینهٔ انتخاب‌شده قرص مشکی گلس با متن
  /// لیمویی و در تم شب قرص لیمویی با متن و آیکون سفید و
  /// ۵ پیکسل پدینگ بیشتر از بقیه؛ جابه‌جایی با انیمیشن نرم و آرام.
  Widget _tabBar() {
    final pal = context.pal;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
      decoration: BoxDecoration(
        color: pal.surface,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: pal.border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: .05),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        children: [
          for (var i = 0; i < _tabs.length; i++) ...[
            if (i > 0) const SizedBox(width: 4),
            Expanded(child: _tabChip(i)),
          ],
        ],
      ),
    );
  }

  Widget _tabChip(int i) {
    final pal = context.pal;
    final selected = _tab == i;
    final content = FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          HugeIcon(
            icon: _tabs[i].$2,
            size: 14,
            color: selected
                ? (pal.isDark ? Colors.white : BizColors.lime)
                : pal.textMuted,
          ),
          const SizedBox(width: 4),
          Text(
            _tabs[i].$1,
            maxLines: 1,
            style: vazir(
              11.5,
              selected
                  ? (pal.isDark ? Colors.white : BizColors.lime)
                  : pal.textMuted,
              weight: selected ? FontWeight.w800 : FontWeight.w600,
            ),
          ),
        ],
      ),
    );
    return Semantics(
      button: true,
      selected: selected,
      label: _tabs[i].$1,
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: () {
          if (i == 3) {
            context.go('/payroll');
          } else {
            setState(() => _tab = i);
          }
        },
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 550),
          switchInCurve: Curves.easeOutCubic,
          switchOutCurve: Curves.easeInOutCubic,
          transitionBuilder: (child, animation) => FadeTransition(
            opacity: animation,
            child: ScaleTransition(
              scale: Tween<double>(begin: .96, end: 1).animate(
                CurvedAnimation(parent: animation, curve: Curves.easeOutCubic),
              ),
              child: child,
            ),
          ),
          child: selected
              ? (pal.isDark
                    ? Container(
                        key: const ValueKey('selected-tab'),
                        // پدینگ تب پیشخوان (۸/۱۰) + ۵ پیکسل برای گزینهٔ انتخاب‌شده.
                        padding: const EdgeInsets.symmetric(
                          horizontal: 13,
                          vertical: 15,
                        ),
                        decoration: BoxDecoration(
                          color: BizColors.lime,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Center(child: content),
                      )
                    : BlackGlassContainer(
                        key: const ValueKey('selected-tab'),
                        radius: 999,
                        // پدینگ تب پیشخوان (۸/۱۰) + ۵ پیکسل برای گزینهٔ انتخاب‌شده.
                        padding: const EdgeInsets.symmetric(
                          horizontal: 13,
                          vertical: 15,
                        ),
                        child: Center(child: content),
                      ))
              : Container(
                  key: const ValueKey('unselected-tab'),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: pal.surface,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Center(child: content),
                ),
        ),
      ),
    );
  }

  Widget _attendanceTab(BusinessSuiteProvider provider) {
    final db = context.watch<AppDatabase>();
    final employees = db.employees.where((e) => e.isActive).toList();
    if (!employees.any((e) => e.id == _employeeId)) {
      _employeeId = employees.firstOrNull?.id;
    }
    final selected = employees.where((e) => e.id == _employeeId).firstOrNull;
    final today = provider.todayEntries;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (employees.isEmpty || selected == null)
          const BizEmptyState(
            icon3d: 'personnel',
            title: 'پرسنلی ثبت نشده',
            message:
                'برای ثبت حضور، ابتدا از بخش پرسنل همکاران و شیفت‌هایشان را اضافه کنید.',
          )
        else ...[
          const SectionTitle('انتخاب پرسنل'),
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
                  icon: provider.openEntryFor(e.id) != null
                      ? HugeIcons.strokeRoundedLogin03
                      : HugeIcons.strokeRoundedUserRemove01,
                  selected: e.id == selected.id,
                  onTap: () => setState(() => _employeeId = e.id),
                ),
            ],
          ),
          const SizedBox(height: 14),
          if (provider.qrAttendanceEnabled)
            _qrHero(selected, provider)
          else
            _manualCard(selected, provider),
          SectionTitle(
            'تقویم حضور ${_month.monthName}‌ماه',
            action: BizChip(
              label: selected.fullName,
              color: BizColors.limeDeep,
              icon: HugeIcons.strokeRoundedUserCheck01,
            ),
          ),
          _calendarCard(selected, provider),
          const SectionTitle('شیفت و مرخصی'),
          _quickCards(selected, provider),
        ],
        const SectionTitle('حضور امروز'),
        if (today.isEmpty)
          const BizEmptyState(
            icon3d: 'attendance',
            title: 'هنوز ورودی ثبت نشده',
            message: 'اولین حضور امروز را از بالای همین صفحه ثبت کنید.',
          )
        else
          for (var i = 0; i < today.length; i++)
            StaggeredEntrance(
              index: i,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _todayCard(today[i], provider),
              ),
            ),
      ],
    );
  }

  // ---------------------------------------------------------- حالت QR روشن

  Widget _qrHero(Employee employee, BusinessSuiteProvider provider) {
    final code = _rotatingCode(employee.id);
    final open = provider.openEntryFor(employee.id);
    final today = provider.todayEntries;
    final present = today.where((e) => e.isOpen).length;
    final late = today.where((e) => e.lateMinutes > 0).length;
    final overtime = today.fold<int>(0, (s, e) => s + e.overtimeMinutes);
    final spacedCode = FaNum.convert(code.split('').join(' '));

    return BlackGlassContainer(
      radius: 26,
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('اسکن کن، حاضر شو', style: lalezar(24, Colors.white)),
                    Text(
                      'ورود و خروج ${employee.fullName} با اسکن یا کد دستی.',
                      style: vazir(12.5, Colors.white.withValues(alpha: .65)),
                    ),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 11,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: .08),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: .16),
                        ),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              'کد دستی امروز',
                              style: vazir(
                                12.5,
                                Colors.white.withValues(alpha: .75),
                              ),
                            ),
                          ),
                          Text(spacedCode, style: lalezar(20, BizColors.lime)),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        const HugeIcon(
                          icon: HugeIcons.strokeRoundedRefresh,
                          color: BizColors.lime,
                          size: 15,
                        ),
                        const SizedBox(width: 5),
                        Expanded(
                          child: Text(
                            'کد هر ۳۰ ثانیه عوض می‌شود؛ ${FaNum.ofInt(_secondsLeft)} ثانیه مانده.',
                            style: vazir(
                              11.5,
                              Colors.white.withValues(alpha: .6),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    BizChip(
                      label: open == null
                          ? 'در حال حاضر خارج از محل کار'
                          : 'حاضر از ساعت ${Fmt.clock(open.checkIn)}',
                      color: open == null
                          ? const Color(0xFF9A9AA3)
                          : const Color(0xFF4CAF7D),
                      icon: open == null
                          ? HugeIcons.strokeRoundedLogout03
                          : HugeIcons.strokeRoundedLogin03,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 14),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: QrImageView(
                  data: 'datadate-attendance:${employee.id}:$code',
                  size: 112,
                  backgroundColor: context.pal.surface,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              _heroStat(
                'حاضر',
                '${FaNum.ofInt(present)} نفر',
                HugeIcons.strokeRoundedUserCheck01,
              ),
              _heroStat(
                'تأخیر',
                '${FaNum.ofInt(late)} نفر',
                HugeIcons.strokeRoundedClock01,
              ),
              _heroStat(
                'اضافه‌کاری امروز',
                overtime == 0 ? '۰ ساعت' : Fmt.duration(overtime),
                HugeIcons.strokeRoundedTimer01,
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: BizTextField(
                  controller: _codeController,
                  label: 'ورود دستی کد (جایگزین اسکن)',
                  hint: 'کد ۶ رقمی امروز',
                  keyboardType: TextInputType.number,
                ),
              ),
              const SizedBox(width: 10),
              BizButton(
                label: open == null ? 'تأیید و ثبت ورود' : 'تأیید و ثبت خروج',
                icon: HugeIcons.strokeRoundedQrCode,
                onPressed: () => _submitCode(employee),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _heroStat(String label, String value, List<List<dynamic>> icon) {
    return Expanded(
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 4),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: .08),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: Colors.white.withValues(alpha: .14)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                HugeIcon(icon: icon, color: BizColors.lime, size: 16),
                const SizedBox(width: 5),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: vazir(11.5, Colors.white.withValues(alpha: .65)),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 5),
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: lalezar(18, Colors.white),
            ),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------- حالت QR خاموش

  Widget _manualCard(Employee employee, BusinessSuiteProvider provider) {
    final pal = context.pal;
    final open = provider.openEntryFor(employee.id);
    final exp = _expected(employee);
    final today = provider.todayEntries;
    final present = today.where((e) => e.isOpen).length;
    final late = today.where((e) => e.lateMinutes > 0).length;
    final overtime = today.fold<int>(0, (s, e) => s + e.overtimeMinutes);

    return GlassPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Biz3dIcon('attendance', size: 58),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      employee.fullName,
                      style: lalezar(20, pal.textPrimary),
                    ),
                    Text(
                      exp.hasShift
                          ? 'شیفت امروز: ${Fmt.time(exp.start ~/ 60, exp.start % 60)} تا ${Fmt.time(exp.end ~/ 60, exp.end % 60)}'
                          : 'برای امروز شیفتی تعریف نشده؛ مبنای محاسبه ${Fmt.time(9, 0)} تا ${Fmt.time(17, 0)} است.',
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
                icon: open == null
                    ? HugeIcons.strokeRoundedLogout03
                    : HugeIcons.strokeRoundedLogin03,
              ),
            ],
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 58,
            child: BizButton(
              label: open == null
                  ? 'ثبت ورود ${employee.fullName}'
                  : 'ثبت خروج ${employee.fullName}',
              icon: open == null
                  ? HugeIcons.strokeRoundedLogin03
                  : HugeIcons.strokeRoundedLogout03,
              dark: open != null,
              expand: true,
              onPressed: () => _toggle(employee),
            ),
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              BizChip(
                label: 'حاضر امروز: ${FaNum.ofInt(present)} نفر',
                color: pal.success,
                icon: HugeIcons.strokeRoundedUserCheck01,
              ),
              BizChip(
                label: 'تأخیر امروز: ${FaNum.ofInt(late)} نفر',
                color: pal.warning,
                icon: HugeIcons.strokeRoundedClock01,
              ),
              BizChip(
                label:
                    'اضافه‌کاری امروز: ${overtime == 0 ? '۰ ساعت' : Fmt.duration(overtime)}',
                color: BizColors.limeDeep,
                icon: HugeIcons.strokeRoundedTimer01,
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------- کارت تقویم

  Widget _calendarCard(Employee employee, BusinessSuiteProvider provider) {
    final pal = context.pal;
    final first = JalaliDate(_month.year, _month.month, 1);
    final counts = <_DayStatus, int>{};
    for (var d = 1; d <= first.monthLength; d++) {
      final status = _statusOf(
        provider,
        employee,
        JalaliDate(first.year, first.month, d),
      );
      counts[status] = (counts[status] ?? 0) + 1;
    }
    final isCurrentMonth =
        first.year == JalaliDate.today().year &&
        first.month == JalaliDate.today().month;

    return BizCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              IconButton(
                tooltip: 'ماه قبل',
                onPressed: () => _moveMonth(-1),
                icon: HugeIcon(
                  icon: HugeIcons.strokeRoundedArrowRight01,
                  color: pal.textSecondary,
                  size: 21,
                ),
              ),
              Expanded(
                child: Column(
                  children: [
                    Text(
                      '${first.monthName} ${FaNum.ofInt(first.year)}',
                      style: lalezar(19, pal.textPrimary),
                    ),
                    Text(
                      'تقویم حضور ${employee.fullName}',
                      style: vazir(11.5, pal.textMuted),
                    ),
                  ],
                ),
              ),
              BizChip(
                label: 'امروز',
                color: BizColors.limeDeep,
                icon: HugeIcons.strokeRoundedSun01,
                selected: isCurrentMonth,
                onTap: isCurrentMonth ? null : _goToday,
              ),
              IconButton(
                tooltip: 'ماه بعد',
                onPressed: () => _moveMonth(1),
                icon: HugeIcon(
                  icon: HugeIcons.strokeRoundedArrowLeft01,
                  color: pal.textSecondary,
                  size: 21,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              for (var d = 0; d < 7; d++)
                Expanded(
                  child: Text(
                    JalaliDate.weekdayShortNames[d],
                    textAlign: TextAlign.center,
                    style: vazir(
                      12,
                      d == 6 ? pal.danger : pal.textMuted,
                      weight: FontWeight.w900,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 320),
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeInCubic,
            transitionBuilder: (child, animation) {
              final slide = Tween<Offset>(
                begin: Offset(0.06 * _monthDirection, 0),
                end: Offset.zero,
              ).animate(animation);
              return FadeTransition(
                opacity: animation,
                child: SlideTransition(position: slide, child: child),
              );
            },
            child: _monthGrid(
              key: ValueKey('${employee.id}-${first.year}-${first.month}'),
              employee: employee,
              provider: provider,
              first: first,
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final status in [
                _DayStatus.present,
                _DayStatus.late,
                _DayStatus.absent,
                _DayStatus.leave,
              ])
                BizChip(
                  label:
                      '${status.label} ${FaNum.ofInt(counts[status] ?? 0)} روز',
                  color: status.color,
                  icon: status.icon,
                ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 14,
            runSpacing: 6,
            children: [
              for (final status in [
                _DayStatus.present,
                _DayStatus.late,
                _DayStatus.absent,
                _DayStatus.leave,
                _DayStatus.holiday,
              ])
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 9,
                      height: 9,
                      decoration: BoxDecoration(
                        color: status.color,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 5),
                    Text(status.label, style: vazir(11.5, pal.textSecondary)),
                  ],
                ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 13,
                    height: 13,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(4),
                      border: Border.all(color: BizColors.lime, width: 2),
                    ),
                  ),
                  const SizedBox(width: 5),
                  Text('امروز', style: vazir(11.5, pal.textSecondary)),
                ],
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'برای دیدن جزئیات هر روز، روی آن بزنید.',
            style: vazir(11.5, pal.textMuted),
          ),
        ],
      ),
    );
  }

  Widget _monthGrid({
    required Key key,
    required Employee employee,
    required BusinessSuiteProvider provider,
    required JalaliDate first,
  }) {
    final leading = first.weekday;
    final cells = <JalaliDate?>[
      for (var i = 0; i < leading; i++) null,
      for (var d = 1; d <= first.monthLength; d++)
        JalaliDate(first.year, first.month, d),
    ];
    while (cells.length % 7 != 0) {
      cells.add(null);
    }
    return Column(
      key: key,
      children: [
        for (var row = 0; row < cells.length ~/ 7; row++)
          Row(
            children: [
              for (var col = 0; col < 7; col++)
                Expanded(
                  child: cells[row * 7 + col] == null
                      ? const AspectRatio(aspectRatio: 0.88)
                      : _dayCell(employee, provider, cells[row * 7 + col]!),
                ),
            ],
          ),
      ],
    );
  }

  Widget _dayCell(
    Employee employee,
    BusinessSuiteProvider provider,
    JalaliDate date,
  ) {
    final pal = context.pal;
    final status = _statusOf(provider, employee, date);
    final isToday = date.sameDay(JalaliDate.today());
    final muted = status == _DayStatus.upcoming || status == _DayStatus.holiday;
    return Padding(
      padding: const EdgeInsets.all(3),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => _showDayDetail(employee, provider, date, status),
        child: AspectRatio(
          aspectRatio: 0.88,
          child: Container(
            decoration: BoxDecoration(
              color: isToday
                  ? BizColors.lime.withValues(alpha: .3)
                  : status.color.withValues(alpha: muted ? .07 : .16),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: isToday
                    ? BizColors.lime
                    : status.color.withValues(alpha: muted ? .12 : .35),
                width: isToday ? 2.2 : 1,
              ),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  FaNum.ofInt(date.day),
                  style: vazir(
                    14.5,
                    muted && !isToday ? pal.textMuted : pal.textPrimary,
                    weight: isToday ? FontWeight.w900 : FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                if (status == _DayStatus.upcoming)
                  Container(
                    width: 5,
                    height: 5,
                    decoration: BoxDecoration(
                      color: pal.borderStrong,
                      shape: BoxShape.circle,
                    ),
                  )
                else
                  HugeIcon(icon: status.icon, size: 14, color: status.color),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showDayDetail(
    Employee employee,
    BusinessSuiteProvider provider,
    JalaliDate date,
    _DayStatus status,
  ) {
    final day = date.toDateTime();
    final entries = _entriesOn(provider, employee.id, day);
    final leave = _approvedLeaveOn(provider, employee.id, day);
    final shifts = employee.shiftsFor(date.weekday);
    final isToday = date.sameDay(JalaliDate.today());

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final pal = ctx.pal;
        return Container(
          margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 22),
          decoration: BoxDecoration(
            color: pal.surface,
            borderRadius: BorderRadius.circular(26),
            border: Border.all(color: pal.border),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 44,
                  height: 5,
                  decoration: BoxDecoration(
                    color: pal.borderStrong,
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: BizColors.blackGlass,
                      borderRadius: BorderRadius.circular(15),
                    ),
                    alignment: Alignment.center,
                    child: HugeIcon(
                      icon: status.icon,
                      color: BizColors.lime,
                      size: 23,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${date.weekdayName} ${date.long}${isToday ? ' (امروز)' : ''}',
                          style: lalezar(18, pal.textPrimary),
                        ),
                        Text(
                          employee.fullName,
                          style: vazir(12.5, pal.textSecondary),
                        ),
                      ],
                    ),
                  ),
                  BizChip(
                    label: status == _DayStatus.upcoming && isToday
                        ? 'هنوز ثبت نشده'
                        : status.label,
                    color: status.color,
                    icon: status.icon,
                  ),
                ],
              ),
              const SizedBox(height: 16),
              if (shifts.isNotEmpty)
                _detailRow(
                  ctx,
                  HugeIcons.strokeRoundedBriefcase01,
                  'شیفت برنامه‌ای',
                  shifts.map((s) => s.label).join('، '),
                ),
              if (entries.isNotEmpty)
                for (final entry in entries) ...[
                  _detailRow(
                    ctx,
                    HugeIcons.strokeRoundedLogin03,
                    'ورود',
                    Fmt.clock(entry.checkIn),
                  ),
                  _detailRow(
                    ctx,
                    HugeIcons.strokeRoundedLogout03,
                    'خروج',
                    entry.checkOut == null
                        ? 'هنوز ثبت نشده'
                        : Fmt.clock(entry.checkOut!),
                  ),
                  _detailRow(
                    ctx,
                    HugeIcons.strokeRoundedClock01,
                    'تأخیر',
                    entry.lateMinutes == 0
                        ? 'بدون تأخیر'
                        : Fmt.duration(entry.lateMinutes),
                  ),
                  _detailRow(
                    ctx,
                    HugeIcons.strokeRoundedTimer01,
                    'اضافه‌کاری',
                    entry.overtimeMinutes == 0
                        ? 'ندارد'
                        : Fmt.duration(entry.overtimeMinutes),
                  ),
                  _detailRow(
                    ctx,
                    HugeIcons.strokeRoundedHourglass,
                    'کارکرد',
                    entry.isOpen
                        ? '${Fmt.duration(DateTime.now().difference(entry.checkIn).inMinutes)} تا الان'
                        : Fmt.duration(entry.workedMinutes),
                  ),
                  _detailRow(
                    ctx,
                    HugeIcons.strokeRoundedQrCode,
                    'روش ثبت',
                    entry.method,
                  ),
                ]
              else if (leave != null) ...[
                _detailRow(
                  ctx,
                  HugeIcons.strokeRoundedBeach02,
                  'نوع مرخصی',
                  'مرخصی ${leave.leaveType.label}',
                ),
                _detailRow(
                  ctx,
                  HugeIcons.strokeRoundedCalendar03,
                  'بازهٔ مرخصی',
                  leave.leaveType == LeaveType.hourly
                      ? '${JalaliDate.fromDateTime(leave.date).long} · ${FaNum.convert(leave.hours.toString().replaceAll('.0', ''))} ساعت'
                      : '${JalaliDate.fromDateTime(leave.date).long} تا ${JalaliDate.fromDateTime(leave.endDate ?? leave.date).long}',
                ),
                if (leave.note.isNotEmpty)
                  _detailRow(
                    ctx,
                    HugeIcons.strokeRoundedFileEdit,
                    'توضیح',
                    leave.note,
                  ),
              ] else
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Text(switch (status) {
                    _DayStatus.absent =>
                      'برای این روز کاری، ورودی ثبت نشده و مرخصی تأییدشده‌ای هم نیست؛ غیبت حساب شده است.',
                    _DayStatus.holiday =>
                      date.weekday == 6
                          ? 'جمعه است و این روز تعطیل حساب می‌شود.'
                          : 'برای این روز شیفتی برای ${employee.fullName} تعریف نشده و تعطیل حساب می‌شود.',
                    _DayStatus.upcoming =>
                      isToday
                          ? 'هنوز برای امروز ورودی ثبت نشده است.'
                          : 'این روز هنوز نرسیده و چیزی برای نمایش نیست.',
                    _ => 'برای این روز جزئیاتی ثبت نشده است.',
                  }, style: vazir(13, pal.textSecondary)),
                ),
              const SizedBox(height: 14),
              BizButton(
                label: 'بستن',
                icon: HugeIcons.strokeRoundedCancel01,
                dark: true,
                expand: true,
                onPressed: () => Navigator.pop(ctx),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _detailRow(
    BuildContext ctx,
    List<List<dynamic>> icon,
    String label,
    String value,
  ) {
    final pal = ctx.pal;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          HugeIcon(icon: icon, size: 18, color: BizColors.limeDeep),
          const SizedBox(width: 9),
          Text(label, style: vazir(13, pal.textSecondary)),
          const Spacer(),
          Text(
            value,
            style: vazir(13.5, pal.textPrimary, weight: FontWeight.w800),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------- کارت‌های سریع

  Widget _quickCards(Employee employee, BusinessSuiteProvider provider) {
    final pal = context.pal;
    final weekday = JalaliDate.today().weekday;
    final shifts = employee.shiftsFor(weekday);
    final pendingSwaps = provider.pendingRequests
        .where((r) => r.kind == RequestKind.swap)
        .toList();
    final pendingLeaves = provider.pendingRequests
        .where((r) => r.kind == RequestKind.leave)
        .toList();

    Widget card({
      required String label,
      required String value,
      required List<List<dynamic>> icon,
      required VoidCallback onTap,
    }) {
      return Expanded(
        child: BizCard(
          padding: const EdgeInsets.all(13),
          onTap: onTap,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              HugeIcon(icon: icon, size: 20, color: BizColors.limeDeep),
              const SizedBox(height: 8),
              Text(label, style: vazir(11.5, pal.textMuted)),
              const SizedBox(height: 3),
              Text(
                value,
                style: vazir(13, pal.textPrimary, weight: FontWeight.w900),
              ),
            ],
          ),
        ),
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        card(
          label: 'شیفت امروز ${employee.fullName}',
          value: shifts.isEmpty
              ? 'تعطیل'
              : shifts.map((s) => s.label).join('\n'),
          icon: HugeIcons.strokeRoundedCalendar03,
          onTap: () => setState(() => _tab = 1),
        ),
        const SizedBox(width: 10),
        card(
          label: 'جابه‌جایی شیفت در انتظار',
          value: pendingSwaps.isEmpty
              ? 'درخواستی نیست'
              : '${FaNum.ofInt(pendingSwaps.length)} درخواست · با ${pendingSwaps.first.swapWithName}',
          icon: HugeIcons.strokeRoundedArrowLeftRight,
          onTap: () => setState(() => _tab = 1),
        ),
        const SizedBox(width: 10),
        card(
          label: 'مرخصی در انتظار',
          value: pendingLeaves.isEmpty
              ? 'درخواستی نیست'
              : '${FaNum.ofInt(pendingLeaves.length)} درخواست',
          icon: HugeIcons.strokeRoundedBeach02,
          onTap: () => setState(() => _tab = 2),
        ),
      ],
    );
  }

  // ---------------------------------------------------------- حضور امروز

  Widget _todayCard(AttendanceEntry entry, BusinessSuiteProvider provider) {
    final pal = context.pal;
    return BizCard(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: entry.isOpen ? BizColors.lime : BizColors.black,
              borderRadius: BorderRadius.circular(14),
            ),
            alignment: Alignment.center,
            child: HugeIcon(
              icon: entry.isOpen
                  ? HugeIcons.strokeRoundedLogin03
                  : HugeIcons.strokeRoundedLogout03,
              color: entry.isOpen ? BizColors.onLime : BizColors.lime,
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
                  style: vazir(14.5, pal.textPrimary, weight: FontWeight.w800),
                ),
                Text(
                  'ورود ${Fmt.clock(entry.checkIn)}'
                  '${entry.checkOut == null ? ' | در محل کار' : ' | خروج ${Fmt.clock(entry.checkOut!)}'}'
                  ' | ${entry.method}',
                  style: vazir(12, pal.textSecondary),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    if (entry.lateMinutes > 0)
                      BizChip(
                        label: 'تأخیر ${Fmt.duration(entry.lateMinutes)}',
                        color: pal.warning,
                        icon: HugeIcons.strokeRoundedClock01,
                      )
                    else
                      BizChip(
                        label: 'به‌موقع',
                        color: pal.success,
                        icon: HugeIcons.strokeRoundedCheckmarkCircle02,
                      ),
                    if (entry.overtimeMinutes > 0)
                      BizChip(
                        label:
                            'اضافه‌کاری ${Fmt.duration(entry.overtimeMinutes)}',
                        color: BizColors.limeDeep,
                        icon: HugeIcons.strokeRoundedTimer01,
                      ),
                    if (!entry.isOpen)
                      BizChip(
                        label: 'کارکرد ${Fmt.duration(entry.workedMinutes)}',
                        color: pal.textSecondary,
                        icon: HugeIcons.strokeRoundedHourglass,
                      ),
                  ],
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'حذف رکورد',
            onPressed: () async {
              await provider.deleteAttendance(entry.id);
              if (mounted) showBizSnack(context, 'رکورد حضور حذف شد.');
            },
            icon: HugeIcon(
              icon: HugeIcons.strokeRoundedDelete02,
              color: pal.danger,
              size: 19,
            ),
          ),
        ],
      ),
    );
  }
}
