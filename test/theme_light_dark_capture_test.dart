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
import 'package:datetime/features/business/invoices_page.dart';
import 'package:datetime/features/dashboard/presentation/pages/dashboard_page.dart';
import 'package:datetime/features/dashboard/presentation/providers/dashboard_provider.dart';
import 'package:datetime/features/settings/presentation/pages/appearance_settings_page.dart';
import 'package:datetime/features/settings/presentation/providers/settings_provider.dart';

void main() {
  test('only light and dark themes with AA text contrast', () {
    expect(AppPalette.all.length, 2);
    expect(AppPalette.byId('black_lime_dark'), AppPalette.dark);
    expect(AppPalette.byId('pastel_pink'), AppPalette.light);
    double lum(Color c) => c.computeLuminance();
    double ratio(Color a, Color b) {
      final hi = lum(a) > lum(b) ? lum(a) : lum(b);
      final lo = lum(a) > lum(b) ? lum(b) : lum(a);
      return (hi + .05) / (lo + .05);
    }

    for (final pal in AppPalette.all) {
      for (final bg in [pal.background, pal.surface, pal.surfaceAlt]) {
        expect(ratio(pal.textPrimary, bg), greaterThan(7), reason: pal.id);
        expect(ratio(pal.textSecondary, bg), greaterThan(4.5), reason: pal.id);
        expect(ratio(pal.textMuted, bg), greaterThan(4.5), reason: pal.id);
      }
      expect(ratio(pal.brandTitle, pal.background), greaterThan(4.5));
    }
  });

  testWidgets('capture light and dark dashboard settings invoices', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.runAsync(() async {
      for (final entry in {
        'Vazirmatn': ['assets/fonts/Vazirmatn-Regular.ttf', 'assets/fonts/Vazirmatn-Bold.ttf'],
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
            routerConfig: GoRouter(routes: [
              GoRoute(
                path: '/',
                builder: (context, state) => Directionality(
                  textDirection: TextDirection.rtl,
                  child: RepaintBoundary(key: key, child: ColoredBox(color: pal.background, child: home)),
                ),
              ),
            ]),
          ),
        );

    Future<void> capture(String name) async {
      await tester.pump();
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 500)));
      await tester.pump(const Duration(milliseconds: 700));
      final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      await tester.runAsync(() async {
        final image = await boundary.toImage(pixelRatio: 2);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        await File('ui-preview/$name.png').writeAsBytes(bytes!.buffer.asUint8List());
      });
    }

    for (final pal in AppPalette.all) {
      final tag = pal.isDark ? 'dark' : 'light';
      await tester.pumpWidget(app(pal, const DashboardPage()));
      await capture('51-dashboard-$tag');
      await tester.pumpWidget(app(pal, const AppearanceSettingsPage()));
      await capture('52-settings-$tag');
      await tester.pumpWidget(app(pal, const InvoicesPage()));
      await capture('53-invoices-$tag');
    }
  });
}
