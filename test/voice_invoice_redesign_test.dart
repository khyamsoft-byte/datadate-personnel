import 'dart:io';
import 'dart:ui' as ui;

import 'package:datetime/app/theme/app_palette.dart';
import 'package:datetime/app/theme/app_theme.dart';
import 'package:datetime/features/business/ai_service.dart';
import 'package:datetime/features/business/business_models.dart';
import 'package:datetime/features/business/business_provider.dart';
import 'package:datetime/features/business/voice_invoice_panel.dart';
import 'package:datetime/features/business/voice_recognizer_contract.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

class _SupportedRecognizer implements VoiceRecognizerContract {
  @override
  bool get supported => true;
  @override
  bool get levelIsReal => true;
  @override
  bool get tinyAsrSupported => false;
  @override
  Future<String> tinyAsrStatus() async => 'unsupported';
  @override
  Future<bool> downloadTinyAsr(void Function(double) onProgress) async => false;
  @override
  Future<bool> start({
    required void Function(String, bool) onResult,
    required void Function(double) onLevel,
    required void Function(String) onError,
  }) async => true;
  @override
  Future<void> stop() async {}
}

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

BusinessSuiteProvider _provider() => BusinessSuiteProvider()
  ..loaded = true
  ..customers = [BizCustomer(id: 'c1', name: 'علی رضایی', phone: '09121234567')]
  ..invoices = [
    Invoice(
      id: 'inv1',
      number: '1',
      customerName: 'علی رضایی',
      customerId: 'c1',
      items: [InvoiceItem(id: 'i1', name: 'چای', qty: 1, unitPrice: 400000)],
    ),
  ]
  ..inventory = [
    const InventoryItem(
      id: 'p1',
      name: 'دریل شارژی تسکو',
      unit: 'عدد',
      salePrice: 4500000,
    ),
  ];

Future<void> _pump(
  WidgetTester tester, {
  BusinessSuiteProvider? provider,
  String initialTranscript = '',
  bool autoParse = false,
  bool dark = false,
  GlobalKey? captureKey,
  void Function(ParsedInvoiceDraft)? onSave,
}) async {
  tester.view.physicalSize = const Size(780, 1688);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  final panel = VoiceInvoicePanel(
    key: ValueKey('$initialTranscript-$dark'),
    initialTranscript: initialTranscript,
    autoParseOnInit: autoParse,
    tinyAsrStatusOverride: 'downloaded',
    recognizerOverride: _SupportedRecognizer(),
    onSave: (draft) async => onSave?.call(draft),
    onEditManual: (_) {},
  );
  await tester.pumpWidget(
    ChangeNotifierProvider.value(
      value: provider ?? _provider(),
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.build(dark ? AppPalette.dark : AppPalette.light),
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(
            body: captureKey == null
                ? panel
                : RepaintBoundary(key: captureKey, child: panel),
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

Future<void> _capture(WidgetTester tester, GlobalKey key, String path) async {
  await tester.pump(const Duration(milliseconds: 500));
  await tester.pump();
  final boundary =
      key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 2);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    await File(path).writeAsBytes(bytes!.buffer.asUint8List());
  });
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('مشتری جدید در فیلد می‌نشیند و بعد از ۲ ثانیه به ردیف می‌رود', (
    tester,
  ) async {
    await _pump(tester);
    expect(find.text('اسم مشتریت چیه؟'), findsOneWidget);
    expect(find.text('مثلاً آقای سعیدی'), findsOneWidget);
    await tester.enterText(
      find.byKey(const ValueKey('voice-bottom-text-field')),
      'آقای سعیدی',
    );
    await tester.pump(const Duration(milliseconds: 250));
    expect(_fieldWith('آقای سعیدی'), findsNWidgets(2));
    expect(find.text('مشتری جدید'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('voice-customer-confirm')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('voice-redo')), findsWidgets);
    await tester.pump(const Duration(seconds: 2));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('ردیف ۱'), findsOneWidget);
    expect(find.text('مثلاً ۲ عدد دریل شارژی تسکو'), findsOneWidget);
  });

  testWidgets('مشتری موجود انتخاب و سابقه‌اش نشان داده می‌شود', (tester) async {
    await _pump(tester);
    await tester.enterText(
      find.byKey(const ValueKey('voice-bottom-text-field')),
      'رضایی',
    );
    await tester.pump(const Duration(milliseconds: 250));
    expect(_fieldWith('علی رضایی'), findsOneWidget);
    expect(find.textContaining('مشتری موجود'), findsOneWidget);
    expect(find.textContaining('۰۹۱۲۱۲۳۴۵۶۷'), findsOneWidget);
    expect(find.textContaining('۱ فاکتور'), findsOneWidget);
  });

  testWidgets('ردیف کامل بعد از ۲ ثانیه ثبت و ردیف بعدی ساخته می‌شود', (
    tester,
  ) async {
    ParsedInvoiceDraft? saved;
    await _pump(
      tester,
      initialTranscript:
          'برای آقای سعیدی دریل شارژی تسکو ۲ عدد پنج میلیون تومان',
      autoParse: true,
      onSave: (draft) => saved = draft,
    );
    expect(find.text('ردیف ۱'), findsOneWidget);
    expect(_fieldWith('5,000,000'), findsOneWidget);
    expect(find.text('اقلام ثبت‌شده'), findsNothing);
    await tester.pump(const Duration(seconds: 2));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('اقلام ثبت‌شده'), findsOneWidget);
    expect(find.text('ردیف ۲'), findsOneWidget);
    expect(saved, isNull, reason: 'مکث نباید فاکتور را ذخیره کند');
    await tester.tap(find.byKey(const ValueKey('voice-final-save')));
    await tester.pump();
    expect(saved, isNotNull);
    expect(saved!.customerName, 'آقای سعیدی');
    expect(saved!.items.single.unitPrice, 5000000);
    expect(saved!.items.single.inventoryItemId, 'p1');
  });

  testWidgets('قیمت انبار وقتی قیمت گفته نشده و قیمت ویس وقتی گفته شده', (
    tester,
  ) async {
    await _pump(
      tester,
      initialTranscript: 'برای آقای سعیدی ۲ عدد دریل شارژی تسکو',
      autoParse: true,
    );
    expect(_fieldWith('4,500,000'), findsOneWidget);

    await _pump(
      tester,
      initialTranscript:
          'برای آقای سعیدی دریل شارژی تسکو ۲ عدد پنج میلیون تومان',
      autoParse: true,
    );
    expect(_fieldWith('5,000,000'), findsOneWidget);
  });

  testWidgets('کشیدن ردیف به بالا + را نشان می‌دهد و رهاکردن ثبت می‌کند', (
    tester,
  ) async {
    await _pump(
      tester,
      initialTranscript:
          'برای آقای سعیدی دریل شارژی تسکو ۲ عدد پنج میلیون تومان',
      autoParse: true,
    );
    final row = find.byKey(const ValueKey('voice-current-row'));
    final gesture = await tester.startGesture(tester.getCenter(row));
    await tester.pump();
    await gesture.moveBy(const Offset(0, -90));
    await tester.pump();
    expect(find.byKey(const ValueKey('voice-row-plus')), findsOneWidget);
    await gesture.up();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('اقلام ثبت‌شده'), findsOneWidget);
    expect(find.text('ردیف ۲'), findsOneWidget);
  });

  testWidgets('دکمه دوباره ردیف جاری را از اول می‌کند و ثبت نهایی گیت دارد', (
    tester,
  ) async {
    ParsedInvoiceDraft? saved;
    await _pump(
      tester,
      initialTranscript: 'برای آقای سعیدی ۲ عدد دریل شارژی تسکو',
      autoParse: true,
      onSave: (draft) => saved = draft,
    );
    expect(find.byKey(const ValueKey('voice-final-save')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('voice-redo')).last);
    await tester.pump();
    expect(_fieldWith('دریل شارژی تسکو'), findsNothing);
    expect(find.byKey(const ValueKey('voice-final-save')), findsNothing);
    expect(saved, isNull);
  });

  testWidgets('قیمت جاافتاده هایلایت می‌شود و خودکار ثبت نمی‌شود', (
    tester,
  ) async {
    final provider = _provider()..inventory = [];
    await _pump(
      tester,
      provider: provider,
      initialTranscript: 'برای آقای سعیدی ۲ عدد دریل شارژی تسکو',
      autoParse: true,
    );
    expect(find.text('قیمت این قلم را بگویید یا بنویسید.'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
    expect(find.text('اقلام ثبت‌شده'), findsNothing);
    expect(find.text('ردیف ۱'), findsOneWidget);
  });

  for (final dark in [false, true]) {
    final suffix = dark ? 'dark' : 'light';
    testWidgets('capture voice redesign stages $suffix', (tester) async {
      await _fonts(tester);
      final key = GlobalKey();

      await _pump(tester, dark: dark, captureKey: key);
      await tester.enterText(
        find.byKey(const ValueKey('voice-bottom-text-field')),
        'آقای سعیدی',
      );
      await tester.pump(const Duration(milliseconds: 250));
      await _capture(
        tester,
        key,
        'ui-preview/92-voice-redesign-1-customer-$suffix.png',
      );

      await tester.tap(find.byKey(const ValueKey('voice-customer-confirm')));
      await tester.pump(const Duration(milliseconds: 500));
      await tester.enterText(
        find.byKey(const ValueKey('voice-bottom-text-field')),
        'دریل شارژی تسکو ۲ عدد پنج میلیون تومان',
      );
      await tester.pump(const Duration(milliseconds: 250));
      await _capture(
        tester,
        key,
        'ui-preview/93-voice-redesign-2-row-$suffix.png',
      );

      final rowRect = tester.getRect(
        find.byKey(const ValueKey('voice-current-row')),
      );
      FocusManager.instance.primaryFocus?.unfocus();
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      final gesture = await tester.startGesture(rowRect.center);
      await tester.pump();
      await gesture.moveBy(const Offset(0, -90));
      await tester.pump();
      expect(find.byKey(const ValueKey('voice-row-plus')), findsOneWidget);
      await _capture(
        tester,
        key,
        'ui-preview/94-voice-redesign-3-swipe-$suffix.png',
      );
      await gesture.up();
      await tester.pump(const Duration(milliseconds: 500));
      await _capture(
        tester,
        key,
        'ui-preview/95-voice-redesign-4-registered-$suffix.png',
      );
      expect(find.text('ردیف ۲'), findsOneWidget);
    });
  }
}
