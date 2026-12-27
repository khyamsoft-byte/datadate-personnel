import 'dart:io';
import 'dart:ui' as ui;

import 'package:datetime/core/widgets/thinking_orb.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('thinking orb states capture', (tester) async {
    tester.view.physicalSize = const Size(780, 1300);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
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
          loader.addFont(rootBundle.load(path));
        }
        await loader.load();
      }
    });
    final key = GlobalKey();

    Widget cell(String label, ThinkingOrb orb, {bool dark = false}) =>
        Container(
          width: 150,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: dark ? const Color(0xFF141416) : Colors.white,
            borderRadius: BorderRadius.circular(24),
          ),
          child: Column(
            children: [
              orb,
              const SizedBox(height: 8),
              Text(
                label,
                style: TextStyle(
                  fontFamily: 'Vazirmatn',
                  fontSize: 12,
                  color: dark ? Colors.white : const Color(0xFF141416),
                ),
              ),
            ],
          ),
        );

    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(
            backgroundColor: const Color(0xFFF4F4F1),
            body: RepaintBoundary(
              key: key,
              child: Container(
                color: const Color(0xFFF4F4F1),
                padding: const EdgeInsets.all(24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'دیتادیت | DataDate',
                      style: TextStyle(
                        fontFamily: 'Lalezar',
                        fontSize: 30,
                        color: Color(0xFF141416),
                      ),
                    ),
                    const Text(
                      'اورب در حال فکر کردن هوش مصنوعی',
                      style: TextStyle(
                        fontFamily: 'Vazirmatn',
                        fontSize: 13,
                        color: Color(0xFF76767E),
                      ),
                    ),
                    const SizedBox(height: 20),
                    Wrap(
                      spacing: 14,
                      runSpacing: 14,
                      children: [
                        cell(
                          'جستجو',
                          const ThinkingOrb(
                            state: ThinkingOrbState.searching,
                            paused: true,
                          ),
                        ),
                        cell(
                          'کار کردن',
                          const ThinkingOrb(
                            state: ThinkingOrbState.working,
                            paused: true,
                          ),
                        ),
                        cell(
                          'شنیدن',
                          const ThinkingOrb(
                            state: ThinkingOrbState.listening,
                            level: 0.8,
                            paused: true,
                          ),
                        ),
                        cell(
                          'ساختن',
                          const ThinkingOrb(
                            state: ThinkingOrbState.composing,
                            paused: true,
                          ),
                        ),
                        cell(
                          'تنفس',
                          const ThinkingOrb(
                            state: ThinkingOrbState.breathing,
                            paused: true,
                          ),
                        ),
                        cell(
                          'تیره',
                          const ThinkingOrb(
                            state: ThinkingOrbState.searching,
                            dark: true,
                            paused: true,
                          ),
                          dark: true,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));

    final file = File('ui-preview/36-thinking-orb.png');
    await tester.runAsync(() async {
      final boundary =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 2);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      await file.parent.create(recursive: true);
      await file.writeAsBytes(bytes!.buffer.asUint8List());
    });
    expect(file.existsSync(), isTrue);
  });
}
