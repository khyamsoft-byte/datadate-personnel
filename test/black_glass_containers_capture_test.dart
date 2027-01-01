import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:datetime/app/theme/app_palette.dart';
import 'package:datetime/app/theme/app_theme.dart';
import 'package:datetime/data/local/app_database.dart';
import 'package:datetime/data/repositories/settings_repository.dart';
import 'package:datetime/data/models/employee.dart';
import 'package:datetime/features/business/business_provider.dart';
import 'package:datetime/features/business/leave_page.dart';
import 'package:datetime/features/business/widgets.dart';
import 'package:datetime/features/dashboard/presentation/pages/dashboard_page.dart';
import 'package:datetime/features/dashboard/presentation/providers/dashboard_provider.dart';
import 'package:datetime/features/settings/presentation/providers/settings_provider.dart';

void main() {
  testWidgets('capture black glass leave and dashboard', (tester) async {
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
    db.addEmployee(
      const Employee(id: 'e1', fullName: 'سارا محمدی', phone: '09120000000'),
    );
    final business = BusinessSuiteProvider()..loaded = true;
    final dashboard = DashboardProvider(business, db);
    final settings = SettingsProvider(LocalSettingsRepository(db), db);
    addTearDown(dashboard.dispose);

    final key = GlobalKey();
    Widget app(Widget home) => MultiProvider(
      providers: [
        ChangeNotifierProvider<AppDatabase>.value(value: db),
        ChangeNotifierProvider<BusinessSuiteProvider>.value(value: business),
        ChangeNotifierProvider<DashboardProvider>.value(value: dashboard),
        ChangeNotifierProvider<SettingsProvider>.value(value: settings),
      ],
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.build(AppPalette.pastelPink),
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: RepaintBoundary(key: key, child: home),
        ),
      ),
    );

    Future<void> capture(String name, {bool clearCircle = true}) async {
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 600)),
      );
      await tester.pump(const Duration(milliseconds: 700));
      expect(find.byType(BlackGlassContainer), findsWidgets);
      // ClearGlassCircle فقط در هیروی مرخصی است، نه داشبورد.
      if (clearCircle) {
        expect(find.byType(ClearGlassCircle), findsWidgets);
      }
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
      app(
        const Scaffold(
          body: SafeArea(
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(16, 8, 16, 36),
              child: LeaveBody(),
            ),
          ),
        ),
      ),
    );
    await capture('41-leave-black-glass-mobile');

    await tester.pumpWidget(app(const DashboardPage()));
    await capture('42-dashboard-black-glass-mobile', clearCircle: false);
  });
}
