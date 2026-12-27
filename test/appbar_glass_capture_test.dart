import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:datetime/app/theme/app_palette.dart';
import 'package:datetime/core/responsive/app_shell.dart';
import 'package:datetime/core/widgets/app_page.dart';
import 'package:datetime/core/widgets/app_top_bar.dart';
import 'package:datetime/features/business/widgets.dart';

Future<void> _fonts() async {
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
}

Widget _content(String label) => Column(
  crossAxisAlignment: CrossAxisAlignment.stretch,
  children: [
    for (var i = 0; i < 6; i++)
      Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: i.isEven ? Colors.white : const Color(0xFFE7F3C8),
          borderRadius: BorderRadius.circular(22),
        ),
        child: Text('$label ${i + 1}', style: const TextStyle(fontSize: 15)),
      ),
  ],
);

void main() {
  testWidgets('capture flat-top rounded-bottom glass app bars', (
    tester,
  ) async {
    await tester.runAsync(_fonts);
    tester.view.physicalSize = const Size(780, 1688);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);

    Future<void> capture(String name, Widget page) async {
      final key = GlobalKey();
      await tester.pumpWidget(
        MaterialApp(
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
                  child: page,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 600));
      // سطح اپ‌بار چسبیده به بالا و تمام‌عرض است.
      final surface = tester.getRect(find.byType(AppBarGlassSurface).first);
      expect(surface.top, 0);
      expect(surface.width, 390);
      expect(find.byType(AppBarMenuButton), findsWidgets);
      await tester.runAsync(() async {
        final boundary =
            key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final image = await boundary.toImage(pixelRatio: 2);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        await File(
          'ui-preview/$name.png',
        ).writeAsBytes(bytes!.buffer.asUint8List());
      });
    }

    await capture(
      '49-settings-appbar-mobile',
      PageScaffold(
        title: 'تنظیمات',
        subtitle: 'همه‌چیز از یک جا، به سلیقه‌ی تو',
        showGlobalSearch: false,
        onMenu: () {},
        child: _content('بخش تنظیمات'),
      ),
    );
    await capture(
      '50-invoices-appbar-mobile',
      BizScaffold(
        title: 'فاکتورها',
        showBackButton: false,
        body: ListView(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 124),
          children: [_content('فاکتور')],
        ),
      ),
    );
  });
}
