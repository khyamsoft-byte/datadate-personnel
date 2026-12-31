import 'dart:io';
import 'dart:ui' as ui;

import 'package:datetime/app/theme/app_palette.dart';
import 'package:datetime/app/theme/app_theme.dart';
import 'package:datetime/features/business/business_models.dart';
import 'package:datetime/features/business/business_provider.dart';
import 'package:datetime/features/business/inventory_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _fonts(WidgetTester tester) async {
  await tester.runAsync(() async {
    for (final entry in {
      'Vazirmatn': [
        'assets/fonts/Vazirmatn-Regular.ttf',
        'assets/fonts/Vazirmatn-Medium.ttf',
        'assets/fonts/Vazirmatn-SemiBold.ttf',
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
}

Future<void> _capture(WidgetTester tester, GlobalKey key, String path) async {
  await tester.pump(const Duration(milliseconds: 400));
  final boundary =
      key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 2);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    await File(path).writeAsBytes(bytes!.buffer.asUint8List());
  });
}

Widget _app({
  required BusinessSuiteProvider provider,
  required AppPalette palette,
  required GlobalKey captureKey,
  required bool edit,
}) {
  final router = GoRouter(
    routes: [
      ShellRoute(
        builder: (context, state, child) => Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(
            extendBody: true,
            // شبیه پوستهٔ اصلی: صفحه داخل ناوبری داخلی است و نوبار شناور
            // و دکمهٔ + روی بدنه قرار می‌گیرند.
            body: child,
            bottomNavigationBar: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 22, 14, 22),
                child: Row(
                  children: [
                    Container(
                      key: const ValueKey('fake-context-add'),
                      width: 68,
                      height: 68,
                      decoration: const BoxDecoration(
                        color: Color(0xFFBFE35C),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.add, color: Colors.black),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Container(
                        key: const ValueKey('fake-bottom-nav'),
                        height: 68,
                        decoration: BoxDecoration(
                          color: const Color(0xFF141416),
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        routes: [
          GoRoute(
            path: '/',
            builder: (context, state) =>
                InventoryPage(autoAdd: edit ? null : 'product'),
          ),
        ],
      ),
    ],
  );
  return ChangeNotifierProvider.value(
    value: provider,
    child: MaterialApp.router(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.build(palette),
      routerConfig: router,
      builder: (context, child) =>
          RepaintBoundary(key: captureKey, child: child),
    ),
  );
}

Future<void> _openAndScrollToSave(
  WidgetTester tester, {
  required bool edit,
}) async {
  await tester.pump(const Duration(milliseconds: 700));
  if (edit) {
    expect(find.text('روغن زیتون ۱ لیتری'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('ویرایش'),
      220,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('ویرایش'));
    await tester.pump(const Duration(milliseconds: 700));
  }
  expect(find.byKey(const ValueKey('product-form-sheet')), findsOneWidget);
  expect(find.byKey(const ValueKey('product-form-save')), findsOneWidget);
  await tester.scrollUntilVisible(
    find.byKey(const ValueKey('product-form-save')),
    220,
    scrollable: find
        .descendant(
          of: find.byKey(const ValueKey('product-form-scroll')),
          matching: find.byType(Scrollable),
        )
        .first,
  );
  await tester.pump(const Duration(milliseconds: 500));
  // یک کشش اضافه تا انتهای واقعی اسکرول و پدینگ امن دیده شود.
  await tester.drag(
    find.byKey(const ValueKey('product-form-scroll')),
    const Offset(0, -240),
  );
  await tester.pump(const Duration(milliseconds: 500));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  for (final (palette, suffix) in [
    (AppPalette.light, 'light'),
    (AppPalette.dark, 'dark'),
  ]) {
    for (final edit in [false, true]) {
      testWidgets(
        '${edit ? 'ویرایش' : 'افزودن'} کالا زیر نوبار نمی‌ماند ($suffix)',
        (tester) async {
          SharedPreferences.setMockInitialValues({});
          await _fonts(tester);
          tester.view.physicalSize = const Size(780, 1688); // 390×844
          tester.view.devicePixelRatio = 2;
          tester.view.padding = const FakeViewPadding(bottom: 48); // 24 منطقی
          addTearDown(tester.view.reset);

          final provider = BusinessSuiteProvider();
          await provider.load();
          provider
            ..loaded = true
            ..inventory = [
              const InventoryItem(
                id: 'p1',
                name: 'روغن زیتون ۱ لیتری',
                sku: '123456',
                barcode: '123456',
                description: 'بطری شیشه‌ای',
                stockQty: 12,
                unit: 'عدد',
                purchasePrice: 420000,
                salePrice: 560000,
                minStock: 3,
              ),
            ];
          final key = GlobalKey();

          await tester.pumpWidget(
            _app(
              provider: provider,
              palette: palette,
              captureKey: key,
              edit: edit,
            ),
          );
          await _openAndScrollToSave(tester, edit: edit);
          var saveRect = tester.getRect(
            find.byKey(const ValueKey('product-form-save')),
          );
          expect(saveRect.bottom, lessThanOrEqualTo(844 - 28));
          expect(find.text('توضیحات'), findsOneWidget);
          expect(
            find.text(edit ? 'ذخیره تغییرات' : 'ذخیره کالا'),
            findsOneWidget,
          );
          await _capture(
            tester,
            key,
            edit
                ? 'ui-preview/114-product-edit-bottom-$suffix.png'
                : 'ui-preview/113-product-add-bottom-$suffix.png',
          );

          if (!edit) {
            // حالت کیبورد باز: دکمهٔ ذخیره باید بالای کیبورد هم قابل اسکرول باشد.
            tester.view.viewInsets = const FakeViewPadding(
              bottom: 600,
            ); // 300 منطقی
            await tester.pump(const Duration(milliseconds: 500));
            await tester.drag(
              find.byKey(const ValueKey('product-form-scroll')),
              const Offset(0, -320),
            );
            await tester.pump(const Duration(milliseconds: 500));
            saveRect = tester.getRect(
              find.byKey(const ValueKey('product-form-save')),
            );
            expect(saveRect.bottom, lessThanOrEqualTo(844 - 300));
          }
        },
      );
    }
  }
}
