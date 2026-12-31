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

  test('reports are allowed without license, trial, or paid plan', () {
    final provider = BusinessSuiteProvider();

    expect(provider.licenseActive, isFalse);
    expect(provider.isTrialActive, isFalse);
    expect(provider.reportsAllowed, isTrue);
    expect(SubscriptionPlan.basic.reportsAllowed, isTrue);
    expect(LicenseService.instance.canUseReports, isTrue);
    // Unrelated paid gates stay closed.
    expect(provider.aiAllowed, isFalse);
    expect(SubscriptionPlan.basic.aiAllowed, isFalse);
  });

  testWidgets('reports page renders content with no license and no trial', (
    tester,
  ) async {
    await tester.runAsync(_fonts);
    tester.view.physicalSize = const Size(780, 1688);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);

    final provider = BusinessSuiteProvider()..loaded = true;
    expect(provider.trialStartedAt, isNull);
    expect(provider.licenseActive, isFalse);

    final lightKey = GlobalKey();
    await tester.pumpWidget(_app(lightKey, provider, AppPalette.light));
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('گزارش‌های کسب‌وکار'), findsOneWidget);
    expect(find.text('نمای کلی کسب‌وکار'), findsOneWidget);
    expect(find.text('گزارش‌ها هنوز فعال نشده‌اند'), findsNothing);
    expect(find.text('مشاهده پلن‌ها'), findsNothing);
    await _capture(
      tester,
      lightKey,
      'ui-preview/96-reports-unlocked-light.png',
    );

    final darkKey = GlobalKey();
    await tester.pumpWidget(_app(darkKey, provider, AppPalette.dark));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('نمای کلی کسب‌وکار'), findsOneWidget);
    await _capture(tester, darkKey, 'ui-preview/96-reports-unlocked-dark.png');
  });
}
