import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:datetime/app/theme/app_palette.dart';
import 'package:datetime/app/theme/app_theme.dart';
import 'package:datetime/data/local/app_database.dart';
import 'package:datetime/data/models/employee.dart';
import 'package:datetime/data/repositories/settings_repository.dart';
import 'package:datetime/features/business/business_models.dart';
import 'package:datetime/features/business/business_provider.dart';
import 'package:datetime/core/utils/jalali.dart';
import 'package:datetime/core/responsive/app_shell.dart';
import 'package:datetime/features/dashboard/presentation/pages/dashboard_page.dart';
import 'package:datetime/features/dashboard/presentation/providers/dashboard_provider.dart';
import 'package:datetime/features/settings/presentation/providers/settings_provider.dart';

void main() {
  testWidgets('capture greeting card both themes', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.runAsync(() async {
      for (final entry in {
        'Vazirmatn': [
          'assets/fonts/Vazirmatn-Regular.ttf',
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
    });
    tester.view.physicalSize = const Size(780, 1688);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);

    final db = AppDatabase();
    // پرسنل نمونهٔ تست برای دیده‌شدن دایره‌های هم‌پوشان پیشخوان.
    for (final (id, name, status) in [
      ('e1', 'امیر رضایی', EmployeeStatus.active),
      ('e2', 'زهرا محمدی', EmployeeStatus.active),
      ('e3', 'سارا احمدی', EmployeeStatus.onLeave),
      ('e4', 'شکوفه کریمی', EmployeeStatus.active),
      ('e5', 'نگار موسوی', EmployeeStatus.active),
    ]) {
      db.addEmployee(
        Employee(id: id, fullName: name, phone: '0912', status: status),
      );
    }
    final business = BusinessSuiteProvider()..loaded = true;
    business.profile = const BusinessProfile(name: 'مجموعهٔ نمونه');
    await tester.pump(const Duration(milliseconds: 500));
    business.loaded = true;
    final weekStart = JalaliDate.today()
        .addDays(-JalaliDate.today().weekday)
        .toDateTime();
    business.checks = [
      for (final (i, amount) in [
        2000000,
        9000000,
        4000000,
        16000000,
        6000000,
        12000000,
        1000000,
      ].indexed)
        BizCheck(
          id: 'c$i',
          direction: CheckDirection.received,
          amount: amount,
          dueAt: weekStart.add(Duration(days: i)),
        ),
    ];
    business.attendance = [
      AttendanceEntry(
        id: 'a1',
        employeeId: 'e1',
        employeeName: 'امیر رضایی',
        checkIn: DateTime.now(),
      ),
      AttendanceEntry(
        id: 'a2',
        employeeId: 'e2',
        employeeName: 'زهرا محمدی',
        checkIn: DateTime.now(),
      ),
    ];
    final dashboard = DashboardProvider(business, db);
    final settings = SettingsProvider(LocalSettingsRepository(db), db);
    addTearDown(dashboard.dispose);
    final key = GlobalKey();

    Widget app(AppPalette pal, Widget home) => MultiProvider(
      providers: [
        ChangeNotifierProvider<AppDatabase>.value(value: db),
        ChangeNotifierProvider<BusinessSuiteProvider>.value(value: business),
        ChangeNotifierProvider<DashboardProvider>.value(value: dashboard),
        ChangeNotifierProvider<SettingsProvider>.value(value: settings),
      ],
      child: MaterialApp.router(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.build(pal),
        routerConfig: GoRouter(
          routes: [
            GoRoute(
              path: '/',
              builder: (context, state) => Directionality(
                textDirection: TextDirection.rtl,
                child: RepaintBoundary(
                  key: key,
                  child: ColoredBox(color: pal.background, child: home),
                ),
              ),
            ),
          ],
        ),
      ),
    );

    Future<void> capture(String name) async {
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 500)),
      );
      await tester.pump(const Duration(milliseconds: 700));
      final boundary =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      await tester.runAsync(() async {
        final image = await boundary.toImage(pixelRatio: 2);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        await File(
          'ui-preview/$name.png',
        ).writeAsBytes(bytes!.buffer.asUint8List());
      });
    }

    for (final pal in AppPalette.all) {
      final tag = pal.isDark ? 'dark' : 'light';
      await tester.pumpWidget(
        app(
          pal,
          AppShell(
            // کلید جدا برای هر تم تا اسکرول دور قبلی به این دور نرسد.
            key: ValueKey('dashboard-$tag'),
            location: '/dashboard',
            child: const DashboardPage(),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 700));
      expect(find.byKey(const ValueKey('dashboard-greeting-card')), findsOne);
      expect(find.byKey(const ValueKey('dashboard-lens-clock')), findsOne);
      expect(find.textContaining('سلام'), findsWidgets);
      expect(find.text('مجموعهٔ نمونه'), findsOne);
      expect(find.byKey(const ValueKey('dashboard-lime-tab-date')), findsOne);
      expect(find.textContaining('ساعت'), findsNothing);
      expect(
        tester.getSize(find.byKey(const ValueKey('dashboard-lime-tab'))).height,
        50,
      );
      await capture('66-dashboard-week-checks-$tag');
      // کانتینر پرسنل زیر شاخص‌ها و قیمت‌های بازار است؛ با اسکرول ساخته می‌شود.
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('dashboard-presence-card')),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byKey(const ValueKey('dashboard-presence-card')), findsOne);
      expect(find.text('پرسنل حاضر امروز'), findsOne);
      expect(find.textContaining('امیر'), findsWidgets);
      expect(find.textContaining('مرخصی'), findsWidgets);
      if (tag == 'light') {
        await capture('76-dashboard-presence-profiles');
      }
    }
  });
}
