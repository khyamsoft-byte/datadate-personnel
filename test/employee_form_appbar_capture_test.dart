import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:datetime/app/theme/app_palette.dart';
import 'package:datetime/core/responsive/app_shell.dart';
import 'package:datetime/core/widgets/app_top_bar.dart';
import 'package:datetime/data/repositories/supabase_employee_repository.dart';
import 'package:datetime/features/employees/presentation/pages/employee_form_page.dart';
import 'package:datetime/features/employees/presentation/providers/employees_provider.dart';

void main() {
  testWidgets('new personnel app bar has no search or back icon', (
    tester,
  ) async {
    await tester.runAsync(() async {
      for (final e in {
        'Vazirmatn': [
          'assets/fonts/Vazirmatn-Regular.ttf',
          'assets/fonts/Vazirmatn-Bold.ttf',
        ],
        'Lalezar': ['assets/fonts/Lalezar-Regular.ttf'],
      }.entries) {
        final loader = FontLoader(e.key);
        for (final path in e.value) {
          final bytes = await File(path).readAsBytes();
          loader.addFont(Future.value(ByteData.view(bytes.buffer)));
        }
        await loader.load();
      }
    });
    tester.view.physicalSize = const Size(780, 1688);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final key = GlobalKey();
    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => EmployeesProvider(UnavailableEmployeeRepository()),
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: ThemeData(
            fontFamily: 'Vazirmatn',
            extensions: const [AppPalette.white],
          ),
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: ShellMenuScope(
              openDrawer: () {},
              isMobile: true,
              child: RepaintBoundary(
                key: key,
                child: Container(
                  color: const Color(0xFFF4F4F1),
                  child: const EmployeeFormPage(),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 800));
    final bar = tester.widget<AppTopBar>(find.byType(AppTopBar));
    expect(bar.onSearch, isNull);
    expect(bar.leading, isNull);
    expect(find.text('پرسنل جدید'), findsWidgets);
    await tester.runAsync(() async {
      final boundary =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 2);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      await File(
        'ui-preview/56-new-personnel-appbar-mobile.png',
      ).writeAsBytes(bytes!.buffer.asUint8List());
    });
  });
}
