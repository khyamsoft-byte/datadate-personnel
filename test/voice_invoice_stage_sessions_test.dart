import 'package:datetime/app/theme/app_palette.dart';
import 'package:datetime/app/theme/app_theme.dart';
import 'package:datetime/features/business/business_models.dart';
import 'package:datetime/features/business/business_provider.dart';
import 'package:datetime/features/business/voice_invoice_panel.dart';
import 'package:datetime/features/business/voice_recognizer_contract.dart';
import 'package:flutter/material.dart';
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

Future<void> _pump(
  WidgetTester tester,
  _FakeRecognizer recognizer, {
  String initialTranscript = '',
  bool autoParse = false,
}) async {
  tester.view.physicalSize = const Size(780, 1688);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ChangeNotifierProvider.value(
      value: _provider(),
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.build(AppPalette.light),
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(
            body: VoiceInvoicePanel(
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
  await tester.tap(find.byKey(const ValueKey('voice-ring-button')));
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
      recognizer.emit('آقای سعیدی');
      await tester.pump(const Duration(milliseconds: 250));
      expect(_fieldWith('آقای سعیدی'), findsNWidgets(2));
      expect(recognizer.stops, 0);

      // مکث دوثانیه‌ای: اول ویس مشتری استوپ، بعد ردیف محصول؛
      // نشست تازه خودکار شروع نمی‌شود.
      await tester.pump(const Duration(seconds: 2));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('ردیف ۱'), findsOneWidget);
      expect(recognizer.stops, 1);
      expect(recognizer.starts, 1);
      expect(find.text('بگو، فاکتورش می‌کنم'), findsNothing);

      // متن دیررس نشست مشتری نباید محصول را پر کند.
      recognizer.emitFromSession(0, 'دریل شارژی تسکو ۲ عدد پنج میلیون تومان');
      await tester.pump(const Duration(milliseconds: 300));
      expect(_fieldWith('دریل شارژی تسکو'), findsNothing);

      // محصول اول فقط با زدن دوبارهٔ میکروفون ویس می‌گیرد.
      await _tapMic(tester);
      expect(recognizer.starts, 2);
      recognizer.emit('دریل شارژی تسکو ۲ عدد پنج میلیون تومان');
      await tester.pump(const Duration(milliseconds: 250));
      expect(_fieldWith('دریل شارژی تسکو'), findsOneWidget);
      expect(_fieldWith('5,000,000'), findsOneWidget);

      await tester.pump(const Duration(seconds: 2));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('اقلام ثبت‌شده'), findsOneWidget);
      expect(find.text('ردیف ۲'), findsOneWidget);
      expect(recognizer.stops, 2);
      expect(recognizer.starts, 2);

      // محصول دوم هم تا زدن میکروفون شروع نمی‌شود.
      await tester.pump(const Duration(seconds: 3));
      expect(recognizer.starts, 2);
      await _tapMic(tester);
      expect(recognizer.starts, 3);
      recognizer.emit('چای ۱ عدد چهارصد هزار تومان');
      await tester.pump(const Duration(milliseconds: 250));
      expect(_fieldWith('چای'), findsOneWidget);

      // استوپ دستی همان محصول؛ متن نهایی فقط روی ردیف دوم می‌نشیند.
      await _tapMic(tester);
      await tester.pump(const Duration(milliseconds: 300));
      expect(recognizer.stops, 3);
      expect(recognizer.starts, 3);
      expect(find.text('ردیف ۲'), findsOneWidget);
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
    await tester.ensureVisible(
      find.byKey(const ValueKey('voice-customer-confirm')),
    );
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.byKey(const ValueKey('voice-customer-confirm')));
    await tester.pump(const Duration(milliseconds: 300));
    expect(recognizer.stops, 1);
    expect(recognizer.starts, 1);
    expect(find.text('ردیف ۱'), findsOneWidget);
    expect(find.text('آقای سعیدی'), findsOneWidget);

    await _tapMic(tester);
    recognizer.emit('دریل شارژی تسکو ۲ عدد چهار میلیون تومان');
    await tester.pump(const Duration(milliseconds: 250));
    expect(_fieldWith('4,000,000'), findsOneWidget);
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
}
