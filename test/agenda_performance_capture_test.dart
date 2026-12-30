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
import 'package:datetime/features/business/business_models.dart';
import 'package:datetime/features/business/business_provider.dart';
import 'package:datetime/features/business/follow_up_calendar_page.dart';

void main() {
  testWidgets('agenda final state both themes', (tester) async {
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

    final now = DateTime.now();
    final business = BusinessSuiteProvider();
    await tester.runAsync(() => business.load());
    business.loaded = true;
    business.followUps = [
      CustomerFollowUp(
        id: 'f1',
        customerName: 'آقای رضایی',
        scheduledAt: DateTime(now.year, now.month, now.day, 10),
        note: 'پیگیری پرداخت فاکتور',
      ),
    ];
    business.invoices = [
      Invoice(
        id: 'inv1',
        number: '101',
        customerName: 'آقای رضایی',
        customerId: 'c1',
        dueAt: DateTime(now.year, now.month, now.day),
        items: const [InvoiceItem(id: 'i1', name: 'خدمت', unitPrice: 4500000)],
      ),
    ];
    business.checks = [
      BizCheck(
        id: 'ch1',
        direction: CheckDirection.received,
        amount: 15000000,
        dueAt: DateTime(now.year, now.month, now.day),
        customerName: 'آقای کریمی',
      ),
    ];
    final key = GlobalKey();

    for (final pal in AppPalette.all) {
      final tag = pal.isDark ? 'dark' : 'light';
      await tester.pumpWidget(
        ChangeNotifierProvider<BusinessSuiteProvider>.value(
          value: business,
          child: MaterialApp.router(
            debugShowCheckedModeBanner: false,
            theme: AppTheme.build(pal),
            routerConfig: GoRouter(
              routes: [
                GoRoute(
                  path: '/',
                  builder: (_, _) => Directionality(
                    textDirection: TextDirection.rtl,
                    child: RepaintBoundary(
                      key: key,
                      child: ColoredBox(
                        color: pal.background,
                        child: const FollowUpCalendarPage(),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 900));
      expect(find.textContaining('تماس با آقای رضایی'), findsOneWidget);
      final boundary =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      await tester.runAsync(() async {
        final image = await boundary.toImage(pixelRatio: 2);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        await File(
          'ui-preview/91-agenda-performance-final-$tag.png',
        ).writeAsBytes(bytes!.buffer.asUint8List());
      });
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    }
  });
}
