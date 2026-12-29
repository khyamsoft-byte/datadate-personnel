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

  testWidgets('قالب رسمی با QR فاکتور', (tester) async {
    await _fonts(tester);
    tester.view.physicalSize = const Size(1560, 2200);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);

    const profile = BusinessProfile(
      name: 'فروشگاه نمونه',
      phone: '09120000000',
      address: 'تهران، خیابان نمونه',
      bankName: 'بانک نمونه',
      iban: 'IR120170000000123456789012',
    );
    final invoice = Invoice(
      id: 'inv-formal-qr',
      number: '1025',
      customerName: 'علی رضایی',
      customerPhone: '09121111111',
      customerAddress: 'کرج، خیابان نمونه',
      customerId: 'c1',
      letterhead: LetterheadTemplate.formalQr,
      issuedAt: DateTime(2026, 12, 29),
      dueAt: DateTime(2027, 1, 28),
      items: const [
        InvoiceItem(
          id: 'i1',
          name: 'دریل شارژی',
          qty: 2,
          unitPrice: 4500000,
          discountPercent: 10,
          taxPercent: 10,
        ),
        InvoiceItem(id: 'i2', name: 'جعبه ابزار', qty: 1, unitPrice: 1200000),
      ],
    );

    // PDF قالب رسمی با QR هم باید ساخته شود.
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

    expect(find.text('فاکتور فروش'), findsOneWidget);
    expect(find.text('فروشگاه نمونه'), findsWidgets);
    expect(find.textContaining('تاریخ ثبت:'), findsOneWidget);
    expect(find.textContaining('تاریخ سررسید:'), findsOneWidget);
    expect(find.textContaining('شماره فاکتور:'), findsOneWidget);
    expect(find.textContaining('خریدار:'), findsOneWidget);
    expect(find.text('نام کالا/خدمات'), findsOneWidget);
    expect(find.text('جمع بدون تخفیف (تومان)'), findsOneWidget);
    expect(find.text('جمع کل (تومان)'), findsOneWidget);
    expect(find.text('مجموع:'), findsOneWidget);
    expect(find.text('ارزش افزوده:'), findsOneWidget);
    expect(find.text('مبلغ نهایی:'), findsOneWidget);
    expect(find.text('QR فاکتور'), findsOneWidget);
    expect(find.text('QR پرداخت'), findsOneWidget);
    expect(find.byType(QrImageView), findsNWidgets(2));
    expect(find.text('امضای فروشنده'), findsOneWidget);
    expect(find.text('امضای خریدار'), findsOneWidget);
    // هیچ برندی از عکس مرجع نباید در قالب باشد.
    expect(find.textContaining('آریا'), findsNothing);
    expect(find.textContaining('صبور'), findsNothing);

    final boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 2);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      await File(
        'ui-preview/84-invoice-formal-qr-theme.png',
      ).writeAsBytes(bytes!.buffer.asUint8List());
    });

    // عرض موبایل: جدول هفت‌ستونه و QRها نباید سرریز کنند.
    tester.view.physicalSize = const Size(780, 2400);
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('QR فاکتور'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
