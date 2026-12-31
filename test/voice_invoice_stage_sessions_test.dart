import 'package:datetime/app/theme/app_palette.dart';
import 'package:datetime/app/theme/app_theme.dart';
import 'package:datetime/features/business/business_models.dart';
import 'package:datetime/features/business/business_provider.dart';
import 'package:datetime/features/business/voice_invoice_panel.dart';
import 'package:datetime/features/business/voice_recognizer_contract.dart';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

class _FakeRecognizer implements VoiceRecognizerContract {
  int starts = 0;
  int stops = 0;
  final List<void Function(String, bool)> _resultCallbacks = [];
  String? finalOnStop;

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
    starts++;
    _resultCallbacks.add(onResult);
    return true;
  }

  @override
  Future<void> stop() async {
    stops++;
    final text = finalOnStop;
    finalOnStop = null;
    if (text != null && _resultCallbacks.isNotEmpty) {
      _resultCallbacks.last(text, true);
    }
  }

  void emit(String text, {bool isFinal = false}) {
    _resultCallbacks.last(text, isFinal);
  }

  void emitFromSession(int index, String text) {
    _resultCallbacks[index](text, true);
  }
}

BusinessSuiteProvider _provider() => BusinessSuiteProvider()
  ..loaded = true
  ..customers = [BizCustomer(id: 'c1', name: 'علی رضایی', phone: '09121234567')]
  ..inventory = [
    const InventoryItem(
      id: 'p1',
      name: 'دریل شارژی تسکو',
      unit: 'عدد',
      salePrice: 4500000,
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

Future<void> _pump(
  WidgetTester tester,
  _FakeRecognizer recognizer, {
  String initialTranscript = '',
  bool autoParse = false,
  bool dark = false,
  GlobalKey? captureKey,
}) async {
  tester.view.physicalSize = const Size(780, 1688);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ChangeNotifierProvider.value(
      value: _provider(),
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.build(dark ? AppPalette.dark : AppPalette.light),
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(
            body: RepaintBoundary(
              key: captureKey,
              child: VoiceInvoicePanel(
                initialTranscript: initialTranscript,
                autoParseOnInit: autoParse,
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
  if (autoParse) {
    await tester.pump(const Duration(milliseconds: 650));
    await tester.pump();
  }
}

Finder _fieldWith(String text) =>
    find.byWidgetPredicate((w) => w is TextField && w.controller?.text == text);

Future<void> _tapMic(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey('voice-mic-button')));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'مشتری و هر محصول ویس جدا دارند و بعد از هر مرحله ضبط استوپ می‌شود',
    (tester) async {
      final recognizer = _FakeRecognizer();
      await _pump(tester, recognizer);

      await _tapMic(tester);
      expect(recognizer.starts, 1);
      expect(find.byKey(const ValueKey('voice-radial-ring')), findsOneWidget);
      expect(find.byKey(const ValueKey('voice-mic-button')), findsOneWidget);
      expect(find.byKey(const ValueKey('voice-ring-stop')), findsOneWidget);
      recognizer.emit('آقای سعیدی');
      await tester.pump(const Duration(milliseconds: 250));
      // متن جزئی فقط نمایش است؛ فیلد مشتری هنوز پر نشده.
      expect(_fieldWith('آقای سعیدی'), findsOneWidget);
      expect(recognizer.stops, 0);

      // سکوت: ویس استوپ و متن کامل یک‌بار پارس می‌شود؛ بعد مکث
      // مرحله به ردیف محصول می‌رود و نشست تازه خودکار شروع نمی‌شود.
      await tester.pump(const Duration(seconds: 2));
      await tester.pump(const Duration(milliseconds: 300));
      expect(_fieldWith('آقای سعیدی'), findsNWidgets(2));
      await tester.pump(const Duration(seconds: 2));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('ردیف ۱'), findsOneWidget);
      expect(recognizer.stops, 1);
      expect(recognizer.starts, 1);
      expect(find.byKey(const ValueKey('voice-ring-stop')), findsNothing);
      expect(find.text('بگو، فاکتورش می‌کنم'), findsNothing);

      // متن دیررس نشست مشتری نباید محصول را پر کند.
      recognizer.emitFromSession(0, 'دریل شارژی تسکو ۲ عدد پنج میلیون تومان');
      await tester.pump(const Duration(milliseconds: 300));
      expect(_fieldWith('دریل شارژی تسکو'), findsNothing);

      // محصول اول فقط با زدن دوبارهٔ میکروفون ویس می‌گیرد.
      await _tapMic(tester);
      expect(recognizer.starts, 2);
      expect(find.byKey(const ValueKey('voice-radial-ring')), findsOneWidget);
      recognizer.emit('دریل شارژی تسکو ۲ عدد پنج میلیون تومان');
      await tester.pump(const Duration(milliseconds: 250));
      // جزئی‌ها فیلد محصول را پر نمی‌کنند.
      expect(_fieldWith('دریل شارژی تسکو'), findsNothing);
      expect(_fieldWith('5,000,000'), findsNothing);
      await tester.pump(const Duration(seconds: 2));
      await tester.pump(const Duration(milliseconds: 300));
      expect(_fieldWith('دریل شارژی تسکو'), findsOneWidget);
      expect(_fieldWith('5,000,000'), findsOneWidget);

      await tester.pump(const Duration(seconds: 2));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('اقلام ثبت‌شده'), findsOneWidget);
      expect(find.text('ردیف ۲'), findsOneWidget);
      expect(recognizer.stops, 2);
      expect(recognizer.starts, 2);
      expect(find.byKey(const ValueKey('voice-ring-stop')), findsNothing);

      // محصول دوم هم تا زدن میکروفون شروع نمی‌شود.
      await tester.pump(const Duration(seconds: 3));
      expect(recognizer.starts, 2);
      await _tapMic(tester);
      expect(recognizer.starts, 3);
      recognizer.emit('چای ۱ عدد چهارصد هزار تومان');
      await tester.pump(const Duration(milliseconds: 250));
      expect(_fieldWith('چای'), findsNothing);

      // بستن با ضربدر همان محصول را استوپ می‌کند و فیلدش می‌ماند.
      await tester.pump(const Duration(milliseconds: 500));
      await tester.ensureVisible(find.byKey(const ValueKey('voice-ring-stop')));
      await tester.pump(const Duration(milliseconds: 500));
      await tester.tap(find.byKey(const ValueKey('voice-ring-stop')));
      await tester.pump(const Duration(milliseconds: 500));
      expect(recognizer.stops, 3);
      expect(recognizer.starts, 3);
      expect(find.text('ردیف ۲'), findsOneWidget);
      expect(find.byKey(const ValueKey('voice-ring-stop')), findsNothing);
      expect(_fieldWith('چای'), findsOneWidget);
    },
  );

  testWidgets('متن نهایی هنگام استوپ مشتری و محصول گم یا تکرار نمی‌شود', (
    tester,
  ) async {
    final recognizer = _FakeRecognizer();
    await _pump(tester, recognizer);

    await _tapMic(tester);
    recognizer.emit('آقای سعید');
    await tester.pump(const Duration(milliseconds: 250));
    recognizer.finalOnStop = 'آقای سعیدی';
    // استوپ دستی: متن کامل یک‌بار پارس می‌شود، بعد مکث مرحله.
    await _tapMic(tester);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(seconds: 2));
    await tester.pump(const Duration(milliseconds: 300));
    expect(recognizer.stops, 1);
    expect(recognizer.starts, 1);
    expect(find.text('ردیف ۱'), findsOneWidget);
    expect(find.text('آقای سعیدی'), findsOneWidget);

    await _tapMic(tester);
    recognizer.emit('دریل شارژی تسکو ۲ عدد چهار میلیون تومان');
    await tester.pump(const Duration(milliseconds: 250));
    expect(_fieldWith('4,000,000'), findsNothing);
    recognizer.finalOnStop = 'دریل شارژی تسکو ۲ عدد پنج میلیون تومان';
    await _tapMic(tester);
    await tester.pump(const Duration(milliseconds: 300));
    expect(recognizer.stops, 2);
    expect(_fieldWith('5,000,000'), findsOneWidget);
    expect(_fieldWith('4,000,000'), findsNothing);
  });

  testWidgets('دکمه دوباره ویس همان مرحله را استوپ و از اول می‌کند', (
    tester,
  ) async {
    final recognizer = _FakeRecognizer();
    await _pump(tester, recognizer);

    await _tapMic(tester);
    recognizer.emit('آقای سعیدی');
    await tester.pump(const Duration(milliseconds: 250));
    await tester.tap(find.byKey(const ValueKey('voice-redo')).last);
    await tester.pump(const Duration(milliseconds: 300));

    expect(recognizer.stops, 1);
    expect(recognizer.starts, 1);
    expect(_fieldWith('آقای سعیدی'), findsNothing);
    expect(find.text('اسم مشتریت چیه؟'), findsOneWidget);
  });

  testWidgets('کشیدن ردیف به بالا آستانهٔ بیشتری دارد', (tester) async {
    final recognizer = _FakeRecognizer();
    await _pump(
      tester,
      recognizer,
      initialTranscript:
          'برای آقای سعیدی دریل شارژی تسکو ۲ عدد پنج میلیون تومان',
      autoParse: true,
    );
    final row = find.byKey(const ValueKey('voice-current-row'));

    var gesture = await tester.startGesture(tester.getCenter(row));
    await tester.pump();
    await gesture.moveBy(const Offset(0, -60));
    await tester.pump();
    expect(find.byKey(const ValueKey('voice-row-plus')), findsNothing);
    await gesture.up();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('ردیف ۱'), findsOneWidget);
    expect(find.text('اقلام ثبت‌شده'), findsNothing);

    gesture = await tester.startGesture(tester.getCenter(row));
    await tester.pump();
    await gesture.moveBy(const Offset(0, -80));
    await tester.pump();
    expect(find.byKey(const ValueKey('voice-row-plus')), findsOneWidget);
    await gesture.up();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('اقلام ثبت‌شده'), findsOneWidget);
    expect(find.text('ردیف ۲'), findsOneWidget);
  });

  for (final dark in [false, true]) {
    final suffix = dark ? 'dark' : 'light';
    testWidgets('capture restored radial voice ring $suffix', (tester) async {
      await _fonts(tester);
      final recognizer = _FakeRecognizer();
      final key = GlobalKey();
      await _pump(tester, recognizer, dark: dark, captureKey: key);
      await _tapMic(tester);
      recognizer.emit('آقای سعیدی');
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byKey(const ValueKey('voice-radial-ring')), findsOneWidget);
      var boundary =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      await tester.runAsync(() async {
        final image = await boundary.toImage(pixelRatio: 2);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        await File(
          'ui-preview/115-radial-ring-customer-$suffix.png',
        ).writeAsBytes(bytes!.buffer.asUint8List());
      });

      await tester.pump(const Duration(seconds: 4));
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('ردیف ۱'), findsOneWidget);
      await _tapMic(tester);
      recognizer.emit('دریل شارژی تسکو ۲ عدد پنج میلیون تومان');
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byKey(const ValueKey('voice-radial-ring')), findsOneWidget);
      boundary =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      await tester.runAsync(() async {
        final image = await boundary.toImage(pixelRatio: 2);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        await File(
          'ui-preview/116-radial-ring-row-$suffix.png',
        ).writeAsBytes(bytes!.buffer.asUint8List());
      });
      await tester.tap(find.byKey(const ValueKey('voice-ring-stop')));
      await tester.pump(const Duration(milliseconds: 500));
    });
  }
}
