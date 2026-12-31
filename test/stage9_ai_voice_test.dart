import 'package:datetime/features/business/ai_service.dart';
import 'package:datetime/features/business/business_models.dart';
import 'package:datetime/features/business/business_provider.dart';
import 'package:datetime/features/business/voice_invoice_panel.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

void main() {
  group('تجزیه محلی فاکتور فارسی', () {
    test('کانسپت: مشتری، تعداد گفتاری و قیمت تومنی', () {
      final draft = AiService.parseInvoiceLocally(
        'برای آقای رضایی دو تا شامپو ۱۸۰ تومن و یه کوتاهی مو ۲۶۰ تومن',
      );
      expect(draft, isNotNull);
      expect(draft!.customerName, 'آقای رضایی');
      expect(draft.sourceLabel, 'تجزیه محلی');
      expect(draft.items, hasLength(2));
      expect(draft.items[0].name, contains('شامپو'));
      expect(draft.items[0].qty, 2);
      expect(draft.items[0].unitPrice, 180000);
      expect(draft.items[1].name, 'کوتاهی مو');
      expect(draft.items[1].qty, 1);
      expect(draft.items[1].unitPrice, 260000);
      expect(draft.grandTotal, 620000);
    });

    test('تخفیف، مالیات و تسویه', () {
      final draft = AiService.parseInvoiceLocally(
        'برای علی اصلاح مو ۳۰۰ هزار، تخفیف ۱۰ درصد، مالیات ۹ درصد، تسویه هفته دیگر',
      );
      expect(draft, isNotNull);
      expect(draft!.discountPercent, 10);
      expect(draft.taxPercent, 9);
      expect(draft.settlementDays, 7);
      expect(draft.grandTotal, closeTo(300000 * .9 * 1.09, .01));
    });

    test('قیمت گفتاری و تعداد رقمی', () {
      final draft = AiService.parseInvoiceLocally(
        'مشتری سارا احمدی رنگ مو 2 جلسه دویست و پنجاه هزار تومان',
      );
      expect(draft, isNotNull);
      expect(draft!.customerName, 'سارا احمدی');
      expect(draft.items.single.qty, 2);
      expect(draft.items.single.unit, 'جلسه');
      expect(draft.items.single.unitPrice, 250000);
    });

    test('پر شدن زنده: مشتری، کالا، تعداد و واحد قبل از قیمت', () {
      // فقط مشتری گفته شده؛ فیلد مشتری همان لحظه پر می‌شود.
      var draft = AiService.parseInvoiceLivePartial('برای آقای رضایی');
      expect(draft, isNotNull);
      expect(draft!.customerName, 'آقای رضایی');
      expect(draft.items, isEmpty);

      // کالا و تعداد و واحد گفته شده، قیمت هنوز نه.
      draft = AiService.parseInvoiceLivePartial('برای آقای رضایی دو بسته چای');
      expect(draft!.items.single.name, 'چای');
      expect(draft.items.single.qty, 2);
      expect(draft.items.single.unit, 'بسته');
      expect(draft.items.single.unitPrice, 0);

      // قیمت که گفته شد روی همان ردیف می‌نشیند.
      draft = AiService.parseInvoiceLivePartial(
        'برای آقای رضایی دو بسته چای چهارصد هزار تومان',
      );
      expect(draft!.items.single.name, 'چای');
      expect(draft.items.single.qty, 2);
      expect(draft.items.single.unit, 'بسته');
      expect(draft.items.single.unitPrice, 400000);

      // تجزیهٔ نهایی همچنان قلم بدون قیمت را قبول نمی‌کند.
      expect(
        AiService.parseInvoiceLocally('برای آقای رضایی دو بسته چای'),
        isNull,
      );
    });

    test('متن بدون قلم نتیجه ندارد', () {
      expect(AiService.parseInvoiceLocally('سلام چطوری'), isNull);
    });

    test('هوش مصنوعی خاموش یعنی تجزیه محلی بدون فراخوانی', () async {
      final draft = await AiService.parseInvoice(
        transcript: 'برای علی اصلاح مو ۳۰۰ هزار',
        settings: const AiSettings(enabled: false),
        apiKey: 'key-that-must-not-be-used',
      );
      expect(draft!.sourceLabel, 'تجزیه محلی');
    });

    test('پیش‌فرض سوییچ اصلی خاموش است و ارائه‌دهنده‌ها کامل‌اند', () {
      expect(const AiSettings().enabled, isFalse);
      expect(AiProvider.values, hasLength(4));
      expect(AiProvider.gemini.defaultEndpoint, contains('generativelanguage'));
      expect(AiProvider.anthropic.defaultEndpoint, contains('anthropic'));
    });
  });

  testWidgets('پنل صوتی مرحله‌ای: مشتری، ردیف و هیروی مشکی بدون حلقه', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(780, 1688);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => BusinessSuiteProvider(),
        child: MaterialApp(
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(
              body: VoiceInvoicePanel(
                initialTranscript:
                    'برای آقای رضایی دو تا شامپو ۱۸۰ تومن و یه کوتاهی مو ۲۶۰ تومن',
                autoParseOnInit: true,
                initiallyRecording: true,
                onSave: (_) async {},
                onEditManual: (_) {},
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.textContaining('در حال گوش دادن'), findsOneWidget);
    expect(find.textContaining('هوش مصنوعی خاموش'), findsNothing);
    expect(find.byKey(const ValueKey('voice-mic-button')), findsOneWidget);
    expect(find.byKey(const ValueKey('voice-stage-hero')), findsOneWidget);
    expect(find.byKey(const ValueKey('voice-hero-mic-button')), findsOneWidget);
    expect(
      find.byKey(const ValueKey('voice-bottom-text-field')),
      findsOneWidget,
    );
    expect(find.textContaining('۶۲۰'), findsWidgets);
  });

  testWidgets('کالا بدون قیمت از انبار قیمت می‌گیرد؛ قیمت گفته‌شده مقدم است', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(780, 2600);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);

    Future<void> pumpPanel(String transcript) async {
      final provider = BusinessSuiteProvider()
        ..loaded = true
        ..inventory = [
          const InventoryItem(
            id: 'p1',
            name: 'چای',
            unit: 'بسته',
            salePrice: 400000,
          ),
        ];
      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: provider,
          child: MaterialApp(
            home: Directionality(
              textDirection: TextDirection.rtl,
              child: Scaffold(
                body: VoiceInvoicePanel(
                  key: ValueKey(transcript),
                  initialTranscript: transcript,
                  autoParseOnInit: true,
                  onSave: (_) async {},
                  onEditManual: (_) {},
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
    }

    // بدون قیمت گفته‌شده: قیمت فروش انبار روی ردیف می‌نشیند.
    await pumpPanel('برای آقای رضایی دو بسته چای');
    expect(
      find.byWidgetPredicate(
        (w) => w is TextField && w.controller?.text == '400,000',
      ),
      findsOneWidget,
    );

    // قیمت گفته‌شده بر قیمت انبار مقدم است و فیلد قابل ویرایش است.
    await pumpPanel('برای آقای رضایی دو بسته چای پانصد هزار تومان');
    final priceField = find.byWidgetPredicate(
      (w) => w is TextField && w.controller?.text == '500,000',
    );
    expect(priceField, findsOneWidget);
    expect(tester.widget<TextField>(priceField).readOnly, isFalse);
  });

  testWidgets('مشتری موجود با نام تطبیق و تلفن و سابقه‌اش نشان داده می‌شود', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(780, 2600);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final provider = BusinessSuiteProvider()
      ..loaded = true
      ..customers = [
        BizCustomer(id: 'c1', name: 'علی رضایی', phone: '09121234567'),
      ]
      ..invoices = [
        Invoice(
          id: 'inv1',
          number: '1',
          customerName: 'علی رضایی',
          customerId: 'c1',
          items: [
            InvoiceItem(id: 'i1', name: 'چای', qty: 1, unitPrice: 400000),
          ],
        ),
      ]
      ..inventory = [
        const InventoryItem(
          id: 'p1',
          name: 'چای',
          unit: 'بسته',
          salePrice: 400000,
        ),
      ];
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: provider,
        child: MaterialApp(
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(
              body: VoiceInvoicePanel(
                initialTranscript: 'برای آقای رضایی دو بسته چای',
                autoParseOnInit: true,
                onSave: (_) async {},
                onEditManual: (_) {},
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    // نام ثبت‌شدهٔ مشتری موجود در خلاصهٔ مرحلهٔ ردیف می‌نشیند.
    expect(find.text('علی رضایی'), findsOneWidget);
    expect(find.textContaining('مشتری موجود'), findsOneWidget);
    expect(find.textContaining('۰۹۱۲۱۲۳۴۵۶۷'), findsOneWidget);
    expect(find.textContaining('۱ فاکتور'), findsOneWidget);
    // ردیف کامل است؛ بخش جمع و دکمه صدور ظاهر شده است.
    expect(find.text('ثبت فاکتور'), findsOneWidget);
  });
}
