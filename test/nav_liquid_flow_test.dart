import 'dart:io';
import 'dart:ui' as ui;

import 'package:datetime/core/responsive/app_shell.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('liquid bubble flows between tabs with lime trail', (
    tester,
  ) async {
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

    var location = '/dashboard';
    final key = GlobalKey();
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData(fontFamily: 'Vazirmatn'),
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: RepaintBoundary(
            key: key,
            child: StatefulBuilder(
              builder: (context, setState) => Scaffold(
                backgroundColor: const Color(0xFF141416),
                extendBody: true,
                body: const Center(
                  child: Text(
                    'پیشخوان',
                    style: TextStyle(
                      fontFamily: 'Lalezar',
                      fontSize: 30,
                      color: Colors.white,
                    ),
                  ),
                ),
                bottomNavigationBar: MobileBottomNav(
                  location: location,
                  onSelect: (route) => setState(() => location = route),
                  onAdd: () {},
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 600));

    final bubble = find.byKey(const ValueKey('nav-liquid-bubble'));
    expect(bubble, findsOneWidget);
    final startCenter = tester.getCenter(bubble);
    expect(find.byKey(const ValueKey('nav-liquid-trail')), findsNothing);

    // Tap the farthest tab (attendance) so the bubble flows across the bar.
    await tester.tap(find.bySemanticsLabel('حضور و غیاب'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 95));

    // Mid-flow: lime trail visible and bubble between start and target.
    expect(find.byKey(const ValueKey('nav-liquid-trail')), findsOneWidget);
    final midCenter = tester.getCenter(bubble);
    expect(midCenter.dx, lessThan(startCenter.dx));
    expect(midCenter.dx, greaterThan(60));

    // Capture the flowing state for visual inspection.
    final boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 2);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      await File(
        'ui-preview/40-nav-liquid-flow-mobile.png',
      ).writeAsBytes(bytes!.buffer.asUint8List());
    });

    // Settle: trail gone, bubble rests on the attendance tab (left side).
    await tester.pump(const Duration(seconds: 2));
    expect(find.byKey(const ValueKey('nav-liquid-trail')), findsNothing);
    final endCenter = tester.getCenter(bubble);
    expect(endCenter.dx, lessThan(midCenter.dx));
    expect(location, isNot('/dashboard'));
  });
}
