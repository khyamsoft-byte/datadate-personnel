import 'dart:io';
import 'dart:ui' as ui;

import 'package:datetime/core/responsive/app_shell.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('capture crystal backdrop below navigation', (tester) async {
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
        theme: ThemeData(fontFamily: 'Vazirmatn'),
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: RepaintBoundary(
            key: key,
            child: Scaffold(
              backgroundColor: const Color(0xFFF4F4F1),
              extendBody: true,
              body: ListView(
                padding: const EdgeInsets.fromLTRB(18, 64, 18, 0),
                children: [
                  const Text(
                    'پیشخوان',
                    style: TextStyle(
                      fontFamily: 'Lalezar',
                      fontSize: 30,
                      color: Color(0xFF141416),
                    ),
                  ),
                  const SizedBox(height: 18),
                  for (var i = 0; i < 11; i++)
                    Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: i.isEven
                            ? Colors.white
                            : const Color(0xFFE7F3C8),
                        borderRadius: BorderRadius.circular(22),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 44,
                            height: 44,
                            decoration: const BoxDecoration(
                              color: Color(0xFFBFE35C),
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Text(
                              'فاکتور شماره ${i + 1} — مشتری نمونهٔ تست',
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          const Text('۱٬۲۵۰٬۰۰۰ تومان'),
                        ],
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
    expect(find.byKey(const ValueKey('nav-crystal-backdrop')), findsOneWidget);
    // حباب باید واضح بزرگ‌تر از کانتینر قرصی ناوبری باشد و از بالا،
    // پایین و سمت راست (تب اول در RTL) بیرون بزند و بریده نشود.
    final bubble = tester.getRect(
      find.byKey(const ValueKey('nav-liquid-bubble')),
    );
    final pill = tester.getRect(
      find.byKey(const ValueKey('nav-pill-container')),
    );
    expect(bubble.height, greaterThan(pill.height + 20));
    expect(bubble.height, lessThan(100));
    expect(bubble.top, lessThan(pill.top - 9));
    expect(bubble.bottom, greaterThan(pill.bottom + 9));
    expect(bubble.right, greaterThan(pill.right + 5));
    expect(bubble.width, greaterThan(130));
    final boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 2);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      await File(
        'ui-preview/38-nav-crystal-mobile.png',
      ).writeAsBytes(bytes!.buffer.asUint8List());
    });
  });
  testWidgets('capture crystal backdrop on invoices', (tester) async {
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
        theme: ThemeData(fontFamily: 'Vazirmatn'),
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: RepaintBoundary(
            key: key,
            child: Scaffold(
              backgroundColor: const Color(0xFFF4F4F1),
              extendBody: true,
              body: ListView(
                padding: const EdgeInsets.fromLTRB(18, 64, 18, 0),
                children: [
                  const Text(
                    'فاکتورها',
                    style: TextStyle(
                      fontFamily: 'Lalezar',
                      fontSize: 30,
                      color: Color(0xFF141416),
                    ),
                  ),
                  const SizedBox(height: 18),
                  for (var i = 0; i < 11; i++)
                    Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: i.isEven
                            ? Colors.white
                            : const Color(0xFFE7F3C8),
                        borderRadius: BorderRadius.circular(22),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 44,
                            height: 44,
                            decoration: const BoxDecoration(
                              color: Color(0xFFBFE35C),
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Text(
                              'فاکتور شماره ${i + 1} — مشتری نمونهٔ تست',
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          const Text('۱٬۲۵۰٬۰۰۰ تومان'),
                        ],
                      ),
                    ),
                ],
              ),
              bottomNavigationBar: MobileBottomNav(
                location: '/invoices',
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
    expect(find.byKey(const ValueKey('nav-crystal-backdrop')), findsOneWidget);
    // حباب باید واضح بزرگ‌تر از کانتینر قرصی ناوبری باشد و از بالا،
    // پایین و سمت راست (تب اول در RTL) بیرون بزند و بریده نشود.
    final bubble = tester.getRect(
      find.byKey(const ValueKey('nav-liquid-bubble')),
    );
    final pill = tester.getRect(
      find.byKey(const ValueKey('nav-pill-container')),
    );
    expect(bubble.height, greaterThan(pill.height + 20));
    expect(bubble.height, lessThan(100));
    expect(bubble.top, lessThan(pill.top - 9));
    expect(bubble.bottom, greaterThan(pill.bottom + 9));
    // تب دوم وسط قرص است؛ سرریز راست مخصوص تب اول است
    expect(bubble.width, greaterThan(130));
    final boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 2);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      await File(
        'ui-preview/44-nav-invoices-mobile.png',
      ).writeAsBytes(bytes!.buffer.asUint8List());
    });
  });
}
