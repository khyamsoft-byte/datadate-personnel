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
import 'package:datetime/core/responsive/app_shell.dart';
import 'package:datetime/data/local/app_database.dart';
import 'package:datetime/data/repositories/settings_repository.dart';
import 'package:datetime/features/business/business_provider.dart';
import 'package:datetime/features/dashboard/presentation/pages/dashboard_page.dart';
import 'package:datetime/features/dashboard/presentation/providers/dashboard_provider.dart';
import 'package:datetime/features/settings/presentation/providers/settings_provider.dart';

void main() {
  testWidgets('dashboard stagger directions and final state both themes', (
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
    final key = GlobalKey();

    Widget app(AppPalette pal) => MultiProvider(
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
                  child: ColoredBox(
                    color: pal.background,
                    child: const AppShell(
                      location: '/dashboard',
                      child: DashboardPage(),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );

    double entranceDy(String valueKey) {
      final transform = tester.widget<Transform>(
        find
            .descendant(
              of: find.byKey(ValueKey(valueKey)),
              matching: find.byType(Transform),
            )
            .first,
      );
      return transform.transform.getTranslation().y;
    }

    Future<void> capture(String name) async {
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
      await tester.pumpWidget(app(pal));
      await tester.pump();
      // Mid-entrance: upper lime starts below (moves up), lower lime
      // starts above (moves down).
      await tester.pump(const Duration(milliseconds: 140));
      expect(
        entranceDy('dashboard-lime-tab-entrance'),
        greaterThan(0),
        reason: 'date tab must settle upward',
      );
      expect(
        entranceDy('dashboard-greeting-entrance'),
        lessThan(0),
        reason: 'greeting card must settle downward',
      );
      await capture('89-dashboard-entrance-mid-$tag');

      // Entrance finishes within 600ms and leaves no transform behind.
      await tester.pump(const Duration(milliseconds: 700));
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('dashboard-lime-tab-entrance')),
          matching: find.byType(Transform),
        ),
        findsNothing,
      );
      expect(find.byKey(const ValueKey('dashboard-l-shaped-hero')), findsOne);
      await capture('90-dashboard-entrance-final-$tag');
      // Unmount so the next theme gets a fresh entrance controller.
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    }
  });
}
