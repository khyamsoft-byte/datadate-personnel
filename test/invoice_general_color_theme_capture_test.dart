import 'dart:io';
import 'dart:ui' as ui;

import 'package:datetime/features/business/business_models.dart';
import 'package:datetime/features/business/invoice_letterhead.dart';
import 'package:datetime/features/business/invoice_pdf.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qr_flutter/qr_flutter.dart';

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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  for (final (template, file) in [
    (LetterheadTemplate.general, 'ui-preview/85-invoice-general-theme.png'),
    (LetterheadTemplate.colorful, 'ui-preview/86-invoice-color-theme.png'),
  ]) {
    testWidgets('قالب ${template.label} فاکتور', (tester) async {
      await _fonts(tester);
      tester.view.physicalSize = const Size(1560, 2200);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);

      const profile = BusinessProfile(
        name: 'فروشگاه نمونه',
        phone: '09120000000',
        address: 'تهران',
        bankName: 'بانک نمونه',
        iban: 'IR120170000000123456789012',
      );
      final invoice = Invoice(
        id: 'inv-${template.name}',
        number: '1001',
        customerName: 'علی رضایی',
        customerPhone: '09121111111',
        customerAddress: 'تهران، خیابان نمونه',
        customerId: 'c1',
        letterhead: template,
        issuedAt: DateTime(2026, 12, 29),
        dueAt: DateTime(2027, 1, 28),
        settlementDays: 30,
        notes: 'این یک فاکتور نمونه است.',
        payments: [
          InvoicePayment(
            id: 'p1',
            amount: 100000,
            date: DateTime(2026, 12, 30),
            method: 'نقدی',
          ),
        ],
        items: const [
          InvoiceItem(
            id: 'i1',
            name: 'کالای نمونه ۱',
            qty: 2,
            unitPrice: 60000,
            discountPercent: 8.3333,
            taxPercent: 10,
          ),
          InvoiceItem(
            id: 'i2',
            name: 'کالای نمونه ۲',
            qty: 3,
            unit: 'متر',
            unitPrice: 30000,
            taxPercent: 10,
          ),
        ],
      );

      await tester.runAsync(() async {
        final pdf = await buildInvoicePdf(invoice, profile);
        expect(pdf.length, greaterThan(1000));
        expect(String.fromCharCodes(pdf.take(4)), '%PDF');
      });

      final key = GlobalKey();
      await tester.pumpWidget(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: ThemeData(fontFamily: 'Vazirmatn'),
          home: RepaintBoundary(
            key: key,
            child: Directionality(
              textDirection: TextDirection.rtl,
              child: Scaffold(
                backgroundColor: const Color(0xFFF4F4F1),
                body: Padding(
                  padding: const EdgeInsets.all(24),
                  child: InvoicePreview(invoice: invoice, profile: profile),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.text('فروشگاه نمونه'), findsWidgets);
      expect(find.text('شماره فاکتور'), findsOneWidget);
      expect(find.text('فروشنده'), findsOneWidget);
      expect(find.text('خریدار'), findsOneWidget);
      expect(find.text('شرح کالا'), findsOneWidget);
      expect(find.text('پرداخت‌ها'), findsOneWidget);
      expect(find.text('اطلاعات پرداخت'), findsOneWidget);
      expect(find.text('مانده حساب مشتری'), findsOneWidget);
      expect(find.text('توضیحات'), findsOneWidget);
      expect(find.text('جمع پس از مالیات'), findsOneWidget);
      expect(find.text('مبلغ قابل پرداخت'), findsOneWidget);
      expect(find.text('QR فاکتور'), findsOneWidget);
      expect(find.byType(QrImageView), findsOneWidget);
      expect(find.text('امضای فروشنده'), findsOneWidget);
      expect(find.text('مهر فروشگاه'), findsOneWidget);
      expect(find.text('از خرید شما سپاسگزاریم'), findsOneWidget);
      // هیچ برندی از عکس مرجع نباید در قالب باشد.
      expect(find.textContaining('فروشا'), findsNothing);
      expect(find.textContaining('froosha'), findsNothing);

      final boundary =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      await tester.runAsync(() async {
        final image = await boundary.toImage(pixelRatio: 2);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        await File(file).writeAsBytes(bytes!.buffer.asUint8List());
      });

      // عرض موبایل: قالب نباید سرریز کند.
      tester.view.physicalSize = const Size(780, 2600);
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('مبلغ قابل پرداخت'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
