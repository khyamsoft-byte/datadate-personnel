import 'dart:io';
import 'dart:ui' as ui;

import 'package:datetime/app/theme/app_palette.dart';
import 'package:datetime/app/theme/app_theme.dart';
import 'package:datetime/core/responsive/app_shell.dart';
import 'package:datetime/features/business/business_models.dart';
import 'package:datetime/features/business/business_provider.dart';
import 'package:datetime/features/business/inventory_page.dart';
import 'package:datetime/features/business/voice_invoice_panel.dart';
import 'package:datetime/features/business/voice_recognizer_contract.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

class _FakeRecognizer implements VoiceRecognizerContract {
  final List<void Function(String, bool)> _callbacks = [];
  @override
  bool get supported => true;
  @override
  bool get levelIsReal => true;
  @override
  bool get tinyAsrSupported => false;
  @override
  Future<String> tinyAsrStatus() async => 'unsupported';
  @override
  Future<bool> downloadTinyAsr(
    void Function(double progress) onProgress,
  ) async => false;
  @override
  Future<bool> start({
    required void Function(String transcript, bool isFinal) onResult,
    required void Function(double level) onLevel,
    required void Function(String errorFa) onError,
  }) async {
    _callbacks.add(onResult);
    return true;
  }

  @override
  Future<void> stop() async {}
  void emit(String text) => _callbacks.last(text, false);
}

BusinessSuiteProvider _provider() => BusinessSuiteProvider()
  ..loaded = true
  ..customers = [BizCustomer(id: 'c1', name: 'علی رضایی')]
  ..inventory = [
    const InventoryItem(
      id: 'p1',
      name: 'دریل شارژی تسکو',
      unit: 'عدد',
      salePrice: 4500000,
      stockQty: 3,
    ),
  ];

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
  await tester.pump(const Duration(milliseconds: 350));
  final boundary =
      key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 2);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    await File(path).writeAsBytes(bytes!.buffer.asUint8List());
  });
}

Future<void> _pumpVoice(
  WidgetTester tester,
  _FakeRecognizer recognizer, {
  bool dark = false,
  GlobalKey? captureKey,
}) async {
  tester.view.physicalSize = const Size(780, 1688);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    RepaintBoundary(
      key: captureKey,
      child: ChangeNotifierProvider.value(
        value: _provider(),
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.build(dark ? AppPalette.dark : AppPalette.light),
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(
              body: VoiceInvoicePanel(
                tinyAsrStatusOverride: 'downloaded',
                recognizerOverride: recognizer,
                onSave: (_) async {},
                onEditManual: (_) {},
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
}

Future<void> _toRowStage(WidgetTester tester, _FakeRecognizer r) async {
  await tester.tap(find.byKey(const ValueKey('voice-mic-button')));
  await tester.pump(const Duration(milliseconds: 100));
  r.emit('آقای سعیدی');
  await tester.pump(const Duration(milliseconds: 300));
  await tester.pump(const Duration(seconds: 4));
  await tester.pump(const Duration(milliseconds: 400));
  expect(find.text('ردیف ۱'), findsOneWidget);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('دکمه + انبار کالای جدید است نه ثبت گردش', () {
    expect(contextAddAction('/inventory').label, 'کالای جدید');
    expect(contextAddAction('/inventory').route, '/inventory?add=product');
  });

  testWidgets('جستجوی کالا در انبار، نبود کالا و نپریدن فوکوس/اسکرول', (
    tester,
  ) async {
    final recognizer = _FakeRecognizer();
    await _pumpVoice(tester, recognizer);
    await _toRowStage(tester, recognizer);

    await tester.tap(find.byKey(const ValueKey('voice-mic-button')));
    await tester.pump(const Duration(milliseconds: 100));
    final scrollable = tester.state<ScrollableState>(
      find.byType(Scrollable).first,
    );
    final offsetBefore = scrollable.position.pixels;
    recognizer.emit('دریل شارژی تسکو ۲ عدد');
    await tester.pump(const Duration(milliseconds: 350));
    // متن جزئی فیلدها را پر نمی‌کند.
    expect(find.byKey(const ValueKey('voice-inventory-found')), findsNothing);
    await tester.pump(const Duration(seconds: 2));
    await tester.pump(const Duration(milliseconds: 350));

    // بعد از استوپ با سکوت، متن کامل یک‌بار پارس و وصل شد.
    expect(find.byKey(const ValueKey('voice-inventory-found')), findsOneWidget);
    expect(
      find.byKey(const ValueKey('voice-inventory-result-p1')),
      findsOneWidget,
    );
    expect(
      find.byWidgetPredicate(
        (w) => w is TextField && w.controller?.text == '4,500,000',
      ),
      findsOneWidget,
    );
    // پارس یک‌باره صفحه را به نام کالا برنمی‌گرداند و فوکوس نمی‌دزدد.
    expect(scrollable.position.pixels, closeTo(offsetBefore, 1));
    final nameField = tester.widget<TextField>(
      find.byWidgetPredicate(
        (w) => w is TextField && w.controller?.text == 'دریل شارژی تسکو',
      ),
    );
    expect(nameField.focusNode?.hasFocus, isFalse);

    // توقف ویس همین محصول، بعد نام ناموجود: «اضافه به فاکتور».
    await tester.tap(find.byKey(const ValueKey('voice-mic-button')));
    await tester.pump(const Duration(milliseconds: 300));
    final nameFinder = find.byWidgetPredicate(
      (w) => w is TextField && w.controller?.text == 'دریل شارژی تسکو',
    );
    await tester.ensureVisible(nameFinder);
    await tester.enterText(nameFinder, 'کالای ناموجود تست');
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.textContaining('در انبار پیدا نشد'), findsOneWidget);
    expect(find.byKey(const ValueKey('voice-add-to-invoice')), findsOneWidget);
    expect(find.text('اضافه به فاکتور'), findsOneWidget);

    // قیمت انبار قبلی پاک شده و با قیمت دستی به فاکتور اضافه می‌شود.
    expect(
      find.byWidgetPredicate(
        (w) => w is TextField && w.controller?.text == '4,500,000',
      ),
      findsNothing,
    );
    final priceFinder = find.byWidgetPredicate(
      (w) =>
          w is TextField &&
          w.controller?.text.isEmpty == true &&
          w.decoration?.hintText == 'قیمت',
    );
    await tester.ensureVisible(priceFinder);
    await tester.enterText(priceFinder, '250000');
    await tester.pump(const Duration(milliseconds: 200));
    await tester.ensureVisible(
      find.byKey(const ValueKey('voice-add-to-invoice')),
    );
    await tester.tap(find.byKey(const ValueKey('voice-add-to-invoice')));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('اقلام ثبت‌شده'), findsOneWidget);
    expect(find.text('ردیف ۲'), findsOneWidget);
  });

  for (final dark in [false, true]) {
    final suffix = dark ? 'dark' : 'light';
    testWidgets('capture voice inventory search $suffix', (tester) async {
      await _fonts(tester);
      final recognizer = _FakeRecognizer();
      final key = GlobalKey();
      await _pumpVoice(tester, recognizer, dark: dark, captureKey: key);
      await _toRowStage(tester, recognizer);
      await tester.tap(find.byKey(const ValueKey('voice-mic-button')));
      await tester.pump(const Duration(milliseconds: 100));
      recognizer.emit('دریل شارژی تسکو ۲ عدد');
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byKey(const ValueKey('voice-inventory-found')), findsNothing);
      await tester.pump(const Duration(seconds: 2));
      await tester.pump(const Duration(milliseconds: 400));
      expect(
        find.byKey(const ValueKey('voice-inventory-found')),
        findsOneWidget,
      );
      await _capture(
        tester,
        key,
        'ui-preview/117-voice-inventory-search-$suffix.png',
      );
      final nameFinder = find.byWidgetPredicate(
        (w) => w is TextField && w.controller?.text == 'دریل شارژی تسکو',
      );
      await tester.ensureVisible(nameFinder);
      await tester.enterText(nameFinder, 'کالای ناموجود تست');
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('اضافه به فاکتور'), findsOneWidget);
      await _capture(
        tester,
        key,
        'ui-preview/118-voice-inventory-not-found-$suffix.png',
      );
    });

    testWidgets('capture inventory plus add product $suffix', (tester) async {
      await _fonts(tester);
      tester.view.physicalSize = const Size(780, 1688);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      final key = GlobalKey();
      await tester.pumpWidget(
        RepaintBoundary(
          key: key,
          child: ChangeNotifierProvider.value(
            value: _provider(),
            child: MaterialApp.router(
              debugShowCheckedModeBanner: false,
              theme: AppTheme.build(dark ? AppPalette.dark : AppPalette.light),
              routerConfig: GoRouter(
                routes: [
                  GoRoute(
                    path: '/',
                    builder: (_, _) => const Directionality(
                      textDirection: TextDirection.rtl,
                      child: InventoryPage(autoAdd: 'product'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.byKey(const ValueKey('product-form-sheet')), findsOneWidget);
      expect(find.text('کالای جدید'), findsWidgets);
      expect(find.text('ثبت گردش برای کدام کالا؟'), findsNothing);
      await _capture(
        tester,
        key,
        'ui-preview/119-inventory-plus-add-product-$suffix.png',
      );
    });
  }
}
