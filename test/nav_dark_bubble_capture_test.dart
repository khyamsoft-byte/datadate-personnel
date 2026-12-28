import 'dart:io';
import 'dart:ui' as ui;

import 'package:datetime/core/responsive/app_shell.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('capture transparent nav bubble in dark theme', (tester) async {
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
    final key = GlobalKey();
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData(brightness: Brightness.dark, fontFamily: 'Vazirmatn'),
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: RepaintBoundary(
            key: key,
            child: Scaffold(
              backgroundColor: const Color(0xFF0E0E10),
              extendBody: true,
              body: ListView(
                padding: const EdgeInsets.fromLTRB(18, 64, 18, 0),
                children: [
                  const Text(
                    'پیشخوان',
                    style: TextStyle(
                      fontFamily: 'Lalezar',
                      fontSize: 30,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 18),
                  for (var i = 0; i < 11; i++)
                    Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: const Color(0xFF1C1C1E),
                        borderRadius: BorderRadius.circular(22),
                      ),
                      child: const Text(
                        'کارت نمونهٔ تست',
                        style: TextStyle(color: Colors.white),
                      ),
                    ),
                ],
              ),
              bottomNavigationBar: MobileBottomNav(
                location: '/dashboard',
                onSelect: (_) {},
                onAdd: () {},
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byKey(const ValueKey('nav-liquid-bubble')), findsOneWidget);
    final navLabel = tester.widget<Text>(
      find.descendant(
        of: find.byType(MobileBottomNav),
        matching: find.text('پیشخوان'),
      ),
    );
    expect(navLabel.style?.color, const Color(0xFFBFE35C));
    final boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 2);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      await File(
        'ui-preview/67-nav-dark-transparent-bubble.png',
      ).writeAsBytes(bytes!.buffer.asUint8List());
    });
  });
}
