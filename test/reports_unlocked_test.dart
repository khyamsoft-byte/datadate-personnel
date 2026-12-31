import 'dart:io';
import 'dart:ui' as ui;

import 'package:datetime/app/theme/app_palette.dart';
import 'package:datetime/app/theme/app_theme.dart';
import 'package:datetime/data/local/app_database.dart';
import 'package:datetime/features/business/business_models.dart';
import 'package:datetime/features/business/business_provider.dart';
import 'package:datetime/features/business/business_reports_page.dart';
import 'package:datetime/features/cloud/license_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _fonts() async {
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
  await rootBundle.load('assets/icons3d/reports.webp');
  await rootBundle.load('assets/icons3d/reports-hero.webp');
}

Widget _app(GlobalKey key, BusinessSuiteProvider provider, AppPalette palette) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider.value(value: provider),
      ChangeNotifierProvider(create: (_) => AppDatabase()),
    ],
    child: MaterialApp.router(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.build(palette),
      routerConfig: GoRouter(
        routes: [
          GoRoute(
            path: '/',
            builder: (_, _) => Directionality(
              textDirection: TextDirection.rtl,
              child: RepaintBoundary(
                key: key,
                child: const BusinessReportsPage(),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

Future<void> _capture(WidgetTester tester, GlobalKey key, String path) async {
  await tester.pump(const Duration(milliseconds: 700));
  final boundary =
      key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 2);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    await File(path).writeAsBytes(bytes!.buffer.asUint8List());
  });
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('all features are allowed without license, trial, or paid plan', () {
    final provider = BusinessSuiteProvider();

    expect(provider.licenseActive, isFalse);
    expect(provider.isTrialActive, isFalse);
    expect(provider.reportsAllowed, isTrue);
    expect(SubscriptionPlan.basic.reportsAllowed, isTrue);
    expect(LicenseService.instance.canUseReports, isTrue);
    expect(provider.aiAllowed, isTrue);
    expect(SubscriptionPlan.basic.aiAllowed, isTrue);
    expect(LicenseService.instance.canUseAi, isTrue);
    expect(LicenseService.instance.canUseMultiBranch, isTrue);
    expect(LicenseService.instance.canUseCloudSync, isTrue);
    expect(LicenseService.instance.hasFeature('anything'), isTrue);
    expect(LicenseService.instance.maxPersonnel, isNull);
  });

  testWidgets('reports page renders content with no license and no trial', (
    tester,
  ) async {
    await tester.runAsync(_fonts);
    tester.view.physicalSize = const Size(824, 1830);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);

    final provider = BusinessSuiteProvider()..loaded = true;
    provider.invoices = [
      Invoice(
        id: 'report-1',
        number: '1',
        customerName: 'مشتری گزارش',
        customerId: 'customer-report',
        items: const [
          InvoiceItem(id: 'item-1', name: 'خدمت', unitPrice: 10000000),
        ],
        payments: [
          InvoicePayment(id: 'pay-1', amount: 6000000, date: DateTime.now()),
        ],
        issuedAt: DateTime.now(),
      ),
    ];
    expect(provider.trialStartedAt, isNull);
    expect(provider.licenseActive, isFalse);

    final lightKey = GlobalKey();
    await tester.pumpWidget(_app(lightKey, provider, AppPalette.light));
    await tester.pump(const Duration(milliseconds: 300));
    provider.invoices = [
      Invoice(
        id: 'report-1',
        number: '1',
        customerName: 'مشتری گزارش',
        customerId: 'customer-report',
        items: const [
          InvoiceItem(id: 'item-1', name: 'خدمت', unitPrice: 10000000),
        ],
        payments: [
          InvoicePayment(id: 'pay-1', amount: 6000000, date: DateTime.now()),
        ],
        issuedAt: DateTime.now(),
      ),
    ];
    provider.notifyListeners();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('گزارش‌های کسب‌وکار'), findsOneWidget);
    expect(find.text('نمای کلی کسب‌وکار'), findsOneWidget);
    expect(find.text('گزارش‌ها هنوز فعال نشده‌اند'), findsNothing);
    expect(find.text('مشاهده پلن‌ها'), findsNothing);
    await _capture(
      tester,
      lightKey,
      'ui-preview/98-reports-compact-top-light.png',
    );
    await _capture(
      tester,
      lightKey,
      'ui-preview/101-reports-hero-top-light.png',
    );
    await tester.ensureVisible(
      find.text('ترکیب دریافت‌ها', skipOffstage: false),
    );
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('دریافت‌شده'), findsWidgets);
    expect(find.text('مانده طلب'), findsWidgets);
    expect(find.textContaining('۶۰'), findsOneWidget);
    expect(find.textContaining('۴۰'), findsOneWidget);
    await _capture(
      tester,
      lightKey,
      'ui-preview/97-reports-compact-donut-light.png',
    );

    final darkKey = GlobalKey();
    await tester.pumpWidget(_app(darkKey, provider, AppPalette.dark));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('نمای کلی کسب‌وکار'), findsOneWidget);
    await _capture(tester, darkKey, 'ui-preview/101-reports-hero-top-dark.png');
    await tester.ensureVisible(
      find.text('ترکیب دریافت‌ها', skipOffstage: false),
    );
    await tester.pump(const Duration(milliseconds: 300));
    await _capture(
      tester,
      darkKey,
      'ui-preview/97-reports-compact-donut-dark.png',
    );
  });

  testWidgets('donut shows Persian empty state with no invoice data', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(824, 1830);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final provider = BusinessSuiteProvider()..loaded = true;
    await tester.pumpWidget(_app(GlobalKey(), provider, AppPalette.light));
    await tester.drag(find.byType(ListView).first, const Offset(0, -700));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('داده‌ای برای چارت دایره‌ای نیست'), findsOneWidget);
  });
}
