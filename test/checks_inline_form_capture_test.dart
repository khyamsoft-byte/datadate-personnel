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
import 'package:datetime/features/business/business_provider.dart';
import 'package:datetime/features/business/checks_page.dart';
import 'package:datetime/features/dashboard/presentation/providers/dashboard_provider.dart';
import 'package:datetime/features/settings/presentation/providers/settings_provider.dart';

void main() {
  testWidgets('check form replaces empty state inline without dialog', (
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

    final db = AppDatabase();
    final business = BusinessSuiteProvider()..loaded = true;
    final dashboard = DashboardProvider(business, db);
    final settings = SettingsProvider(LocalSettingsRepository(db), db);
    addTearDown(dashboard.dispose);
    final captureKey = GlobalKey();
    final pal = AppPalette.light;

    await tester.pumpWidget(
      MultiProvider(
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
                    key: captureKey,
                    child: ColoredBox(
                      color: pal.background,
                      child: const ChecksPage(),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 700));

    expect(find.text('هنوز چکی ثبت نشده'), findsOneWidget);
    expect(find.byKey(const ValueKey('check-inline-form')), findsNothing);

    await tester.tap(find.text('ثبت چک'));
    await tester.pump(const Duration(milliseconds: 120));
    expect(find.byKey(const ValueKey('check-inline-form')), findsOneWidget);
    expect(find.byType(AlertDialog), findsNothing);

    await tester.pump(const Duration(milliseconds: 700));
    expect(find.text('هنوز چکی ثبت نشده'), findsNothing);
    expect(find.text('مبلغ چک *'), findsOneWidget);
    expect(find.byType(AlertDialog), findsNothing);

    final boundary =
        captureKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 2);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      await File(
        'ui-preview/88-check-inline-form.png',
      ).writeAsBytes(bytes!.buffer.asUint8List());
    });

    final form = find.byKey(const ValueKey('check-inline-form'));
    await tester.enterText(
      find.descendant(of: form, matching: find.byType(TextField)).first,
      '1500000',
    );
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pump(const Duration(milliseconds: 300));
    final submit = find
        .descendant(of: form, matching: find.text('ثبت چک'))
        .last;
    await tester.ensureVisible(submit);
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(submit);
    await tester.pump(const Duration(milliseconds: 700));

    expect(business.checks, hasLength(1));
    expect(business.checks.single.amount, 1500000);
    expect(find.byKey(const ValueKey('check-inline-form')), findsNothing);
    expect(find.textContaining('چک دریافتی'), findsWidgets);

    await tester.pump(const Duration(seconds: 5));
  });
}
