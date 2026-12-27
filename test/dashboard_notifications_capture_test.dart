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
import 'package:datetime/data/repositories/settings_repository.dart';
import 'package:datetime/features/business/business_models.dart';
import 'package:datetime/features/business/business_provider.dart';
import 'package:datetime/features/dashboard/presentation/pages/dashboard_page.dart';
import 'package:datetime/features/dashboard/presentation/providers/dashboard_provider.dart';
import 'package:datetime/features/settings/presentation/providers/settings_provider.dart';

void main() {
  testWidgets('dashboard notifications bell badge sheet and mark read', (
    tester,
  ) async {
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

    final now = DateTime.now();
    final db = AppDatabase();
    final business = BusinessSuiteProvider();
    await tester.runAsync(() => business.load());
    business.loaded = true;
    business.checks = [
      BizCheck(
        id: 'check-1',
        direction: CheckDirection.received,
        amount: 8500000,
        dueAt: now.subtract(const Duration(days: 1)),
        customerName: 'فروشگاه نمونه تست',
      ),
    ];
    business.invoices = [
      Invoice(
        id: 'invoice-1',
        number: '1042',
        customerName: 'مشتری تست',
        customerId: 'customer-1',
        items: const [
          InvoiceItem(id: 'item-1', name: 'خدمت', unitPrice: 4200000),
        ],
        issuedAt: now.subtract(const Duration(days: 10)),
        dueAt: now.subtract(const Duration(days: 2)),
      ),
    ];
    business.requests = [
      ShiftRequest(
        id: 'leave-1',
        employeeId: 'employee-1',
        employeeName: 'سارا محمدی',
        kind: RequestKind.leave,
        date: now.add(const Duration(days: 3)),
      ),
    ];
    business.annualLicense = AnnualLicense(
      activatedAt: now.subtract(const Duration(days: 350)),
      expiresAt: now.add(const Duration(days: 15)),
    );
    business.followUps = [
      CustomerFollowUp(
        id: 'follow-1',
        customerName: 'مشتری پیگیری',
        scheduledAt: now.add(const Duration(hours: 3)),
      ),
    ];

    final dashboard = DashboardProvider(business, db);
    final settings = SettingsProvider(LocalSettingsRepository(db), db);
    addTearDown(dashboard.dispose);
    expect(dashboard.notifications.length, 5);
    expect(dashboard.unreadNotificationCount, 5);

    final key = GlobalKey();
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (context, state) => Directionality(
            textDirection: TextDirection.rtl,
            child: ColoredBox(
              color: AppPalette.light.background,
              child: const DashboardPage(),
            ),
          ),
        ),
        for (final path in [
          '/checks',
          '/attendance',
          '/subscription',
          '/follow-ups',
          '/invoices/:id/edit',
        ])
          GoRoute(
            path: path,
            builder: (context, state) => const Scaffold(body: Text('بخش')),
          ),
      ],
    );

    Future<void> capture(String name) async {
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 350)),
      );
      await tester.pump(const Duration(milliseconds: 650));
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

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AppDatabase>.value(value: db),
          ChangeNotifierProvider<BusinessSuiteProvider>.value(value: business),
          ChangeNotifierProvider<DashboardProvider>.value(value: dashboard),
          ChangeNotifierProvider<SettingsProvider>.value(value: settings),
        ],
        child: RepaintBoundary(
          key: key,
          child: MaterialApp.router(
            debugShowCheckedModeBanner: false,
            theme: AppTheme.build(AppPalette.light),
            routerConfig: router,
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 700));
    expect(
      find.byKey(const ValueKey('dashboard-notifications-button')),
      findsOne,
    );
    expect(
      find.byKey(const ValueKey('dashboard-notifications-badge')),
      findsOne,
    );
    expect(find.text('۵'), findsOne);
    await capture('63-dashboard-notifications');

    await tester.tap(
      find.byKey(const ValueKey('dashboard-notifications-button')),
    );
    await tester.pump(const Duration(milliseconds: 650));
    expect(
      find.byKey(const ValueKey('dashboard-notifications-sheet')),
      findsOne,
    );
    expect(find.text('چک سررسیدگذشته'), findsOne);
    expect(find.text('فاکتور سررسیدگذشته'), findsOne);
    expect(find.text('درخواست مرخصی در انتظار'), findsOne);
    await capture('64-notifications-sheet');

    await tester.tap(
      find.byKey(const ValueKey('dashboard-notifications-mark-all')),
    );
    await tester.pump(const Duration(milliseconds: 350));
    expect(dashboard.unreadNotificationCount, 0);
    expect(find.text('همه خوانده شده‌اند'), findsOne);
  });
}
