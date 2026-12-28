import 'dart:io';
import 'dart:ui' as ui;

import 'package:datetime/app/theme/app_palette.dart';
import 'package:datetime/core/utils/jalali.dart';
import 'package:datetime/data/local/app_database.dart';
import 'package:datetime/data/models/employee.dart';
import 'package:datetime/features/business/business_models.dart';
import 'package:datetime/features/business/business_provider.dart';
import 'package:datetime/features/business/payroll_hub_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

// حقوق ثابت ۳۰ میلیون => نرخ روزانه ۱ میلیون و نرخ ساعتی ۱۲۵ هزار تومان.
PayrollAdjustment _adj({
  num quota = 26,
  num overtimeRate = 0,
  num lateRate = 0,
}) => PayrollAdjustment(
  employeeId: 'e1',
  baseSalary: 30000000,
  annualLeaveQuotaDays: quota,
  overtimeHourlyRate: overtimeRate,
  lateDeductionHourlyRate: lateRate,
);

DateTime _day(int day, {int hour = 9, int minute = 0}) {
  final d = JalaliDate(1404, 10, day).toDateTime();
  return DateTime(d.year, d.month, d.day, hour, minute);
}

AttendanceEntry _entry(
  int day, {
  int inHour = 9,
  int inMinute = 0,
  int outHour = 17,
}) => AttendanceEntry(
  id: 'a$day-$inHour$inMinute',
  employeeId: 'e1',
  employeeName: 'پرسنل آزمایشی',
  checkIn: _day(day, hour: inHour, minute: inMinute),
  checkOut: _day(day, hour: outHour),
);

ShiftRequest _leave(
  LeaveType type,
  int fromDay, {
  int? toDay,
  num hours = 0,
  RequestStatus status = RequestStatus.approved,
}) => ShiftRequest(
  id: 'l-${type.name}-$fromDay',
  employeeId: 'e1',
  employeeName: 'پرسنل آزمایشی',
  kind: RequestKind.leave,
  date: _day(fromDay),
  endDate: toDay == null ? null : _day(toDay),
  leaveType: type,
  hours: hours,
  status: status,
);

PayrollResult _calc({
  PayrollAdjustment? adjustment,
  List<AttendanceEntry> attendance = const [],
  List<ShiftRequest> requests = const [],
  Set<int> workWeekdays = const {},
  int asOfDay = 20,
}) => PayrollAttendanceCalculator.calculate(
  adjustment: adjustment ?? _adj(),
  sales: 0,
  attendance: attendance,
  requests: requests,
  workWeekdays: workWeekdays,
  inMonth: _day(10),
  asOf: _day(asOfDay, hour: 12),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('اثر حضور و مرخصی روی حقوق ماهانه', () {
    test('غیبت روزهای کاری گذشته با نرخ روزانه کسر می‌شود', () {
      // فقط شنبه‌ها روز کاری است؛ یک شنبه حضور دارد و بقیه شنبه‌های گذشته غیبت‌اند.
      final saturdays = <int>[
        for (var d = 1; d < 20; d++)
          if (JalaliDate(1404, 10, d).weekday == 0) d,
      ];
      final result = _calc(
        attendance: [_entry(saturdays.first)],
        workWeekdays: const {0},
      );
      expect(result.presentDays, 1);
      expect(result.absentDays, saturdays.length - 1);
      expect(result.absenceDeduction, (saturdays.length - 1) * 1000000);
      expect(result.net, 30000000 - result.absenceDeduction);
    });

    test('مرخصی با حقوق داخل سهمیه بدون کسر و مازاد آن کسر می‌شود', () {
      final result = _calc(
        adjustment: _adj(quota: 2),
        requests: [_leave(LeaveType.annual, 3, toDay: 5)],
      );
      expect(result.paidLeaveDays, 3);
      expect(result.paidLeaveWithinQuotaDays, 2);
      expect(result.paidLeaveExcessDays, 1);
      expect(result.paidLeaveExcessDeduction, 1000000);
      expect(result.net, 29000000);
    });

    test('مرخصی استعلاجی داخل سهمیه کسری ندارد', () {
      final result = _calc(
        adjustment: _adj(quota: 5),
        requests: [_leave(LeaveType.sick, 3, toDay: 4)],
      );
      expect(result.paidLeaveWithinQuotaDays, 2);
      expect(result.attendanceDeductions, 0);
      expect(result.net, 30000000);
    });

    test('سهمیه مصرف‌شده ماه‌های قبل، مرخصی این ماه را مازاد می‌کند', () {
      final before = ShiftRequest(
        id: 'before',
        employeeId: 'e1',
        employeeName: 'پرسنل آزمایشی',
        kind: RequestKind.leave,
        date: JalaliDate(1404, 9, 1).toDateTime(),
        endDate: JalaliDate(1404, 9, 2).toDateTime(),
        leaveType: LeaveType.annual,
        status: RequestStatus.approved,
      );
      final result = _calc(
        adjustment: _adj(quota: 2),
        requests: [before, _leave(LeaveType.annual, 3)],
      );
      expect(result.paidLeaveWithinQuotaDays, 0);
      expect(result.paidLeaveExcessDays, 1);
      expect(result.net, 29000000);
    });

    test('مرخصی بدون حقوق و ساعتی متناسب کسر می‌شوند', () {
      final result = _calc(
        requests: [
          _leave(LeaveType.unpaid, 3, toDay: 4),
          _leave(LeaveType.hourly, 6, hours: 4),
        ],
      );
      expect(result.unpaidLeaveDays, 2);
      expect(result.unpaidLeaveDeduction, 2000000);
      expect(result.hourlyLeaveHours, 4);
      expect(result.hourlyLeaveDeduction, 500000);
      expect(result.net, 27500000);
    });

    test('مرخصی ردشده یا در انتظار اثری روی حقوق ندارد', () {
      final result = _calc(
        requests: [
          _leave(LeaveType.unpaid, 3, status: RequestStatus.rejected),
          _leave(LeaveType.unpaid, 4, status: RequestStatus.pending),
        ],
      );
      expect(result.unpaidLeaveDays, 0);
      expect(result.net, 30000000);
    });

    test('اضافه‌کاری اضافه و تأخیر فقط با نرخ تنظیم‌شده کسر می‌شود', () {
      final entry = _entry(
        3,
        inHour: 10,
        outHour: 19,
      ); // ۶۰ دقیقه تأخیر، ۲ ساعت اضافه‌کاری
      final configured = _calc(
        adjustment: _adj(overtimeRate: 200000, lateRate: 100000),
        attendance: [entry],
      );
      expect(configured.overtimeMinutes, 120);
      expect(configured.overtimePay, 400000);
      expect(configured.lateMinutes, 60);
      expect(configured.lateDeduction, 100000);
      expect(configured.net, 30300000);

      final notConfigured = _calc(attendance: [entry]);
      expect(notConfigured.lateMinutes, 60);
      expect(notConfigured.lateDeduction, 0);
      expect(notConfigured.net, 30000000);
    });

    test('ترکیب همه اثرها در خالص پرداختی جمع می‌شود', () {
      final result = _calc(
        adjustment: _adj(quota: 1, overtimeRate: 200000, lateRate: 100000),
        attendance: [_entry(3, inHour: 10, outHour: 19)],
        requests: [
          _leave(LeaveType.annual, 5, toDay: 6), // ۱ داخل سهمیه، ۱ مازاد
          _leave(LeaveType.unpaid, 8),
          _leave(LeaveType.hourly, 9, hours: 8),
        ],
      );
      // ۳۰م + ۴۰۰ه اضافه‌کاری − ۱م مازاد − ۱م بدون حقوق − ۱م ساعتی − ۱۰۰ه تأخیر
      expect(result.net, 27300000);
      expect(result.attendanceDeductions, 3100000);
    });

    test('تنظیمات نرخ تأخیر در JSON ذخیره و بازیابی می‌شود', () {
      final restored = PayrollAdjustment.fromJson(
        _adj(lateRate: 150000).toJson(),
      );
      expect(restored.lateDeductionHourlyRate, 150000);
      expect(restored.standardWorkHoursPerDay, 8);
      expect(restored.dailyRate, 1000000);
      expect(restored.hourlyRate, 125000);
    });
  });

  testWidgets('capture payslip with attendance breakdown', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.runAsync(() async {
      for (final entry in {
        'Vazirmatn': [
          'assets/fonts/Vazirmatn-Regular.ttf',
          'assets/fonts/Vazirmatn-Medium.ttf',
          'assets/fonts/Vazirmatn-SemiBold.ttf',
          'assets/fonts/Vazirmatn-Bold.ttf',
        ],
        'Lalezar': ['assets/fonts/Lalezar-Regular.ttf'],
      }.entries) {
        final loader = FontLoader(entry.key);
        for (final path in entry.value) {
          final bytes = await File(path).readAsBytes();
          loader.addFont(Future.value(ByteData.view(bytes.buffer)));
        }
        await loader.load();
      }
      await rootBundle.load('assets/icons3d/payroll.webp');
    });
    tester.view.physicalSize = const Size(780, 1688);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);

    final today = JalaliDate.today();
    DateTime onDay(int offset, int hour, [int minute = 0]) {
      final d = today.addDays(offset).toDateTime();
      return DateTime(d.year, d.month, d.day, hour, minute);
    }

    // داده فقط برای اسکرین‌شات تست است و در اپ واقعی وجود ندارد.
    final provider = BusinessSuiteProvider();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 150)),
    );
    provider
      ..loaded = true
      ..payrollAdjustments = {
        'e1': const PayrollAdjustment(
          employeeId: 'e1',
          baseSalary: 30000000,
          commissionRatePercent: 5,
          overtimeHourlyRate: 200000,
          lateDeductionHourlyRate: 100000,
          annualLeaveQuotaDays: 26,
        ),
      }
      ..attendance = [
        AttendanceEntry(
          id: 'a1',
          employeeId: 'e1',
          employeeName: 'سارا محمدی',
          checkIn: onDay(0, 9, 30),
          checkOut: onDay(0, 18),
        ),
      ]
      ..requests = [
        ShiftRequest(
          id: 'l1',
          employeeId: 'e1',
          employeeName: 'سارا محمدی',
          kind: RequestKind.leave,
          date: onDay(0, 9),
          leaveType: LeaveType.annual,
          status: RequestStatus.approved,
        ),
        ShiftRequest(
          id: 'l2',
          employeeId: 'e1',
          employeeName: 'سارا محمدی',
          kind: RequestKind.leave,
          date: onDay(0, 9),
          leaveType: LeaveType.unpaid,
          status: RequestStatus.approved,
        ),
        ShiftRequest(
          id: 'l3',
          employeeId: 'e1',
          employeeName: 'سارا محمدی',
          kind: RequestKind.leave,
          date: onDay(0, 9),
          leaveType: LeaveType.hourly,
          hours: 4,
          status: RequestStatus.approved,
        ),
      ];
    final db = AppDatabase()
      ..addEmployee(
        Employee(
          id: 'e1',
          fullName: 'سارا محمدی',
          phone: '09120000000',
          title: 'متخصص فروش',
          schedule: {
            today.weekday: const [Shift(start: '09:00', end: '17:00')],
          },
        ),
      );
    final key = GlobalKey();
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: provider),
          ChangeNotifierProvider.value(value: db),
        ],
        child: RepaintBoundary(
          key: key,
          child: MaterialApp.router(
            debugShowCheckedModeBanner: false,
            theme: ThemeData(
              fontFamily: 'Vazirmatn',
              scaffoldBackgroundColor: const Color(0xFFF4F4F1),
              extensions: const [AppPalette.pastelPink],
            ),
            routerConfig: GoRouter(
              routes: [
                GoRoute(
                  path: '/',
                  builder: (_, _) => Directionality(
                    textDirection: TextDirection.rtl,
                    child: const PayrollHubPage(),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 600));
    await tester.drag(find.byType(ListView), const Offset(0, -700));
    await tester.pump(const Duration(seconds: 2));
    await tester.tap(find.text('فیش حقوقی').first);
    await tester.pump(const Duration(milliseconds: 900));
    expect(find.text('دانلود فیش PDF'), findsOneWidget);

    // هدر فیش: عنوان ماه جلالی سمت راست، دکمهٔ بستن سمت چپ.
    final jalaliToday = JalaliDate.today();
    final title = find.text(
      'فیش حقوقی ${jalaliToday.monthName} ماه '
      '${jalaliToday.year.toString().replaceAllMapped(RegExp(r'\d'), (m) => '۰۱۲۳۴۵۶۷۸۹'[int.parse(m[0]!)])}',
    );
    expect(title, findsOneWidget);
    final closeButton = find.byTooltip('بستن');
    expect(closeButton, findsOneWidget);
    expect(
      tester.getCenter(title).dx,
      greaterThan(tester.getCenter(closeButton).dx),
    );
    expect(tester.getCenter(closeButton).dx, lessThan(90));

    expect(find.textContaining('کسر غیبت'), findsWidgets);
    expect(find.textContaining('مرخصی با حقوق'), findsWidgets);
    expect(find.textContaining('کسر مرخصی بدون حقوق'), findsWidgets);
    expect(find.textContaining('کسر مرخصی ساعتی'), findsWidgets);
    expect(find.textContaining('کسر تأخیر'), findsWidgets);

    await tester.pump(const Duration(seconds: 1));
    final boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    boundary.markNeedsPaint();
    await tester.pump();
    await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 2);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      await File(
        'ui-preview/39-payslip-attendance-mobile.png',
      ).writeAsBytes(bytes!.buffer.asUint8List());
    });
  });
}
