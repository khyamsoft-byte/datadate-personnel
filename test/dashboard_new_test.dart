import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:datetime/app/theme/app_theme.dart';
import 'package:datetime/app/theme/app_palette.dart';
import 'package:datetime/data/local/app_database.dart';
import 'package:datetime/data/models/employee.dart';
import 'package:datetime/features/business/business_models.dart';
import 'package:datetime/features/business/business_provider.dart';
import 'package:datetime/features/business/follow_ups_page.dart';
import 'package:datetime/features/dashboard/presentation/pages/dashboard_page.dart';
import 'package:datetime/data/repositories/settings_repository.dart';
import 'package:datetime/features/dashboard/presentation/providers/dashboard_provider.dart';
import 'package:datetime/features/settings/presentation/providers/settings_provider.dart';

Invoice _invoice({
  required String id,
  required num total,
  DateTime? issuedAt,
  DateTime? dueAt,
  List<InvoicePayment> payments = const [],
}) {
  return Invoice(
    id: id,
    number: id,
    customerName: 'مشتری $id',
    customerId: 'c-$id',
    items: [InvoiceItem(id: 'i-$id', name: 'کالا', unitPrice: total)],
    payments: payments,
    issuedAt: issuedAt ?? DateTime.now(),
    dueAt: dueAt,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test(
    'داشبورد از داده واقعی محاسبه می‌کند و دوره روی شاخص‌ها اثر دارد',
    () async {
      final db = AppDatabase();
      db.addEmployee(
        const Employee(id: 'e1', fullName: 'سارا محمدی', phone: '09120000000'),
      );
      db.addEmployee(
        const Employee(
          id: 'e2',
          fullName: 'رضا کریمی',
          phone: '09120000001',
          status: EmployeeStatus.onLeave,
        ),
      );

      final business = BusinessSuiteProvider();
      final now = DateTime.now();
      business.invoices = [
        _invoice(id: '1', total: 1000000),
        _invoice(
          id: '2',
          total: 2000000,
          payments: [InvoicePayment(id: 'p1', amount: 500000, date: now)],
        ),
        _invoice(
          id: '3',
          total: 4000000,
          issuedAt: now.subtract(const Duration(days: 40)),
          dueAt: now.subtract(const Duration(days: 5)),
        ),
        _invoice(
          id: '4',
          total: 8000000,
          payments: [InvoicePayment(id: 'p2', amount: 8000000, date: now)],
        ),
      ];
      business.attendance = [
        AttendanceEntry(
          id: 'a1',
          employeeId: 'e1',
          employeeName: 'سارا محمدی',
          checkIn: now,
        ),
      ];
      business.checks = [
        BizCheck(
          id: 'ch1',
          direction: CheckDirection.received,
          amount: 3000000,
          dueAt: now.add(const Duration(days: 1)),
        ),
        BizCheck(
          id: 'ch2',
          direction: CheckDirection.received,
          amount: 9000000,
          dueAt: now.add(const Duration(days: 30)),
        ),
      ];
      business.followUps = [
        CustomerFollowUp(
          id: 'f1',
          customerName: 'مشتری الف',
          scheduledAt: now.add(const Duration(days: 2)),
        ),
        CustomerFollowUp(
          id: 'f2',
          customerName: 'مشتری ب',
          scheduledAt: now.add(const Duration(days: 20)),
          status: FollowUpStatus.successful,
        ),
      ];
      business.loaded = true;

      final dashboard = DashboardProvider(business, db);
      addTearDown(dashboard.dispose);

      // امروز
      expect(dashboard.periodSales, 11000000);
      expect(dashboard.periodInvoiceCount, 3);
      expect(dashboard.periodCollected, 8500000);
      expect(dashboard.periodRemaining, 2500000);
      expect(dashboard.openInvoiceCount, 3);
      expect(dashboard.overdueInvoices.length, 1);
      expect(dashboard.overdueRemaining, 4000000);
      expect(dashboard.presentCount, 1);
      expect(dashboard.totalEmployees, 2);
      expect(dashboard.presence.length, 2);
      expect(dashboard.presence.first.state, PresenceState.present);
      expect(dashboard.presence.last.state, PresenceState.onLeave);
      expect(dashboard.upcomingChecks.length, 1);
      expect(dashboard.upcomingFollowUps.length, 1);
      expect(dashboard.latestFollowUps.length, 2);
      expect(dashboard.weekSales.length, 7);
      expect(dashboard.weekSalesTotal, 11000000);
      final counts = dashboard.paymentStatusCounts;
      expect(counts.paid, 1);
      expect(counts.partial, 1);
      expect(counts.unpaid, 1);

      // سال جاری فاکتور ۴۰ روز پیش را هم شامل می‌شود (اگر در همان سال شمسی باشد
      // یا نه، فروش سال حداقل فروش امروز است).
      dashboard.setPeriod(DashboardPeriod.year);
      expect(dashboard.periodSales, greaterThanOrEqualTo(11000000));
    },
  );

  test('داده خالی یعنی صفر، بدون عدد نمونه', () {
    final business = BusinessSuiteProvider()..loaded = true;
    final dashboard = DashboardProvider(business, AppDatabase());
    addTearDown(dashboard.dispose);
    expect(dashboard.periodSales, 0);
    expect(dashboard.openInvoiceCount, 0);
    expect(dashboard.presentCount, 0);
    expect(dashboard.totalEmployees, 0);
    expect(dashboard.presence, isEmpty);
    expect(dashboard.upcomingChecks, isEmpty);
    expect(dashboard.upcomingFollowUps, isEmpty);
    expect(dashboard.weekSalesTotal, 0);
  });

  testWidgets('پیشخوان در موبایل و دسکتاپ بدون overflow اسکرول می‌شود', (
    tester,
  ) async {
    final db = AppDatabase();
    final business = BusinessSuiteProvider()..loaded = true;
    final dashboard = DashboardProvider(business, db);
    final settings = SettingsProvider(LocalSettingsRepository(db), db);
    addTearDown(dashboard.dispose);

    Future<void> pump(Size size) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<AppDatabase>.value(value: db),
            ChangeNotifierProvider<BusinessSuiteProvider>.value(
              value: business,
            ),
            ChangeNotifierProvider<DashboardProvider>.value(value: dashboard),
            ChangeNotifierProvider<SettingsProvider>.value(value: settings),
          ],
          child: MaterialApp(
            theme: AppTheme.build(AppPalette.pastelPink),
            home: const Directionality(
              textDirection: TextDirection.rtl,
              child: DashboardPage(),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 1200));
    }

    addTearDown(tester.view.resetPhysicalSize);
    await pump(const Size(390, 844));
    expect(
      find.text('پیشخوان'),
      findsNothing,
    ); // عنوان تکراری نیست؛ هدر برند است
    expect(find.text('دیتادیت'), findsOneWidget);
    expect(find.text('فروش امروز'), findsOneWidget);
    // حتی با دادهٔ خالی، کانتینر سلام و بخش پرسنل در قاب اول دیده می‌شوند.
    expect(
      find.byKey(const ValueKey('dashboard-greeting-card')),
      findsOneWidget,
    );
    expect(find.textContaining('سلام'), findsWidgets);
    // بخش پرسنل حاضر زیر شاخص‌ها و قیمت‌های بازار است؛ با اسکرول ساخته می‌شود.
    await tester.scrollUntilVisible(
      find.text('پرسنل حاضر امروز'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('پرسنل حاضر امروز'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('dashboard-presence-empty')),
      findsOneWidget,
    );
    expect(find.text('هنوز پرسنلی ثبت نشده است.'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('پیگیری مشتری‌ها'),
      600,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('پیگیری مشتری‌ها'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await pump(const Size(1280, 800));
    await tester.drag(
      find.byType(CustomScrollView).first,
      const Offset(0, -900),
    );
    await tester.pump(const Duration(milliseconds: 600));
    expect(tester.takeException(), isNull);
  });

  testWidgets('صفحه پیگیری‌ها تب‌ها و حالت خالی را نشان می‌دهد', (
    tester,
  ) async {
    final business = BusinessSuiteProvider()..loaded = true;
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    await tester.pumpWidget(
      ChangeNotifierProvider<BusinessSuiteProvider>.value(
        value: business,
        child: MaterialApp.router(
          theme: AppTheme.build(AppPalette.pastelPink),
          routerConfig: GoRouter(
            routes: [
              GoRoute(
                path: '/',
                builder: (context, state) => const Directionality(
                  textDirection: TextDirection.rtl,
                  child: FollowUpsPage(),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('پیگیری مشتری‌ها'), findsWidgets);
    expect(find.textContaining('همه'), findsWidgets);
    expect(find.textContaining('در انتظار'), findsWidgets);
    expect(tester.takeException(), isNull);
  });
}
