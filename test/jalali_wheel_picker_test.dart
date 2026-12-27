import 'dart:io';
import 'dart:ui' as ui;

import 'package:datetime/core/utils/jalali.dart';
import 'package:datetime/features/business/jalali_wheel_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('jalali wheel picker capture and scroll', (tester) async {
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
    tester.view.physicalSize = const Size(780, 1200);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final key = GlobalKey();
    JalaliDate? changed;
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData(fontFamily: 'Vazirmatn'),
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: RepaintBoundary(
            key: key,
            child: Scaffold(
              backgroundColor: const Color(0xFFF4F4F1),
              body: Center(
                child: Container(
                  width: 350,
                  padding: const EdgeInsets.fromLTRB(18, 20, 18, 16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(28),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'تاریخ صدور (شمسی)',
                        style: TextStyle(
                          fontFamily: 'Lalezar',
                          fontSize: 20,
                          color: Color(0xFF141416),
                        ),
                      ),
                      const SizedBox(height: 8),
                      JalaliWheelPicker(
                        initial: const JalaliDate(1405, 10, 7),
                        onChanged: (d) => changed = d,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('دی'), findsWidgets);
    expect(find.text('۱۴۰۵'), findsWidgets);

    // اسکرول چرخ ماه به سمت بالا؛ ماه باید عوض شود.
    await tester.drag(find.text('دی').first, const Offset(0, -60));
    await tester.pumpAndSettle();
    expect(changed, isNotNull);
    expect(changed!.month, isNot(10));

    await tester.runAsync(() async {
      final boundary =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 2);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      await File(
        'ui-preview/45-jalali-wheel-mobile.png',
      ).writeAsBytes(bytes!.buffer.asUint8List());
    });
  });
}
