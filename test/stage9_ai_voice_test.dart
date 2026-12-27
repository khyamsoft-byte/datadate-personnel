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
      expect(draft.items[1].name, contains('کوتاهی مو'));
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

  testWidgets('پنل صوتی: تب‌نما، متن، پیش‌نمایش و قرص ضبط', (tester) async {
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
    expect(find.text('با صدات می‌درخشه'), findsOneWidget);
    expect(find.textContaining('تجزیه محلی'), findsWidgets);
    expect(find.byKey(const ValueKey('voice-pill')), findsOneWidget);
    expect(find.byKey(const ValueKey('voice-stop')), findsOneWidget);
    expect(find.byKey(const ValueKey('voice-timer')), findsOneWidget);
    expect(find.textContaining('۶۲۰'), findsWidgets);
  });
}
