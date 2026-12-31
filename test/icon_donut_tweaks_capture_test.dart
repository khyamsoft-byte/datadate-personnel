import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:datetime/app/theme/app_palette.dart';
import 'package:datetime/app/theme/app_theme.dart';
import 'package:datetime/data/local/app_database.dart';
import 'package:datetime/data/repositories/settings_repository.dart';
import 'package:datetime/features/business/business_models.dart';
import 'package:datetime/features/business/business_provider.dart';
import 'package:datetime/features/business/business_reports_page.dart';
import 'package:datetime/features/dashboard/presentation/pages/dashboard_page.dart';
import 'package:datetime/features/dashboard/presentation/providers/dashboard_provider.dart';
import 'package:datetime/features/settings/presentation/pages/settings_page.dart';
import 'package:datetime/features/settings/presentation/providers/settings_provider.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('smaller icons, support icon and smooth donut capture', (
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
      await rootBundle.load('assets/icons3d/invoice.webp');
      await rootBundle.load('assets/icons3d/reports-hero.webp');
    });
    tester.view.physicalSize = const Size(780, 1688);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);

    final db = AppDatabase();
    final business = BusinessSuiteProvider()..loaded = true;
    business.invoices = [
      Invoice(
        id: 'open-1',
        number: '1',
        customerName: 'مشتری نمونه',
        customerId: 'c1',
        items: const [InvoiceItem(id: 'i1', name: 'خدمت', unitPrice: 10000000)],
        payments: [
          InvoicePayment(id: 'p1', amount: 6000000, date: DateTime.now()),
        ],
        issuedAt: DateTime.now().subtract(const Duration(days: 2)),
        dueAt: DateTime.now().subtract(const Duration(days: 1)),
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
      await tester.pump(const Duration(milliseconds: 800));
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
      await tester.pumpWidget(app(pal, const DashboardPage()));
      await tester.pump(const Duration(milliseconds: 900));
      await capture('125-dashboard-clean-clock-$tag');
      await tester.scrollUntilVisible(
        find.textContaining('شاخص‌های'),
        350,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -260));
      await tester.pump(const Duration(milliseconds: 400));
      await capture('126-dashboard-presence-below-kpi-$tag');
      await tester.scrollUntilVisible(
        find.text('فاکتورهای سررسیدگذشته'),
        350,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pump(const Duration(milliseconds: 400));
      final overdueIcon = tester.widget<HugeIcon>(
        find
            .byWidgetPredicate(
              (w) => w is HugeIcon && w.size == 18,
              skipOffstage: false,
            )
            .first,
      );
      expect(overdueIcon.size, 18);
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -500));
      await tester.pump(const Duration(milliseconds: 400));
      await capture('123-dashboard-smaller-icons-$tag');

      await tester.pumpWidget(app(pal, const SettingsPage()));
      await tester.pump(const Duration(milliseconds: 500));
      await tester.scrollUntilVisible(
        find.text('پشتیبانی'),
        350,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pump(const Duration(milliseconds: 400));
      final supportIcon = tester.widget<HugeIcon>(
        find
            .byWidgetPredicate(
              (w) => w is HugeIcon && w.size == 18,
              skipOffstage: false,
            )
            .first,
      );
      expect(supportIcon.size, 18);
      await capture('123-support-icon-$tag');

      await tester.pumpWidget(app(pal, const BusinessReportsPage()));
      await tester.pump(const Duration(milliseconds: 300));
      business.invoices = [
        Invoice(
          id: 'open-1',
          number: '1',
          customerName: 'مشتری نمونه',
          customerId: 'c1',
          items: const [
            InvoiceItem(id: 'i1', name: 'خدمت', unitPrice: 10000000),
          ],
          payments: [
            InvoicePayment(id: 'p1', amount: 6000000, date: DateTime.now()),
          ],
          issuedAt: DateTime.now(),
        ),
      ];
      business.notifyListeners();
      await tester.pump(const Duration(milliseconds: 500));
      await tester.ensureVisible(
        find.text('ترکیب دریافت‌ها', skipOffstage: false),
      );
      await tester.pump(const Duration(milliseconds: 800));
      expect(find.text('مانده طلب', skipOffstage: false), findsWidgets);
      await capture('124-reports-smooth-donut-$tag');
    }
  });
}
