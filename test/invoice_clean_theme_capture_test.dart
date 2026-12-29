import 'dart:io';
import 'dart:ui' as ui;

import 'package:datetime/features/business/business_models.dart';
import 'package:datetime/features/business/invoice_letterhead.dart';
import 'package:datetime/features/business/invoice_pdf.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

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

  testWidgets('قالب رسمی ساده فاکتور', (tester) async {
    await _fonts(tester);
    tester.view.physicalSize = const Size(1560, 2200);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);

    const profile = BusinessProfile(
      name: 'فروشگاه نمونه',
      phone: '09120000000',
      address: 'تهران، خیابان نمونه',
      economicCode: '1234567890',
    );
    final invoice = Invoice(
      id: 'inv-clean',
      number: '1024',
      customerName: 'علی رضایی',
      customerPhone: '09121111111',
      customerAddress: 'کرج، خیابان نمونه',
      customerId: 'c1',
      letterhead: LetterheadTemplate.clean,
      issuedAt: DateTime(2026, 12, 29),
      items: const [
        InvoiceItem(id: 'i1', name: 'دریل شارژی', qty: 2, unitPrice: 4500000),
        InvoiceItem(id: 'i2', name: 'جعبه ابزار', qty: 1, unitPrice: 1200000),
      ],
    );

    // PDF قالب رسمی ساده هم باید ساخته شود.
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
    expect(find.text('اطلاعات فروشنده'), findsOneWidget);
    expect(find.text('اطلاعات خریدار'), findsOneWidget);
    expect(find.text('شرح کالا / خدمات'), findsOneWidget);
    expect(find.text('مبلغ قابل پرداخت'), findsOneWidget);
    expect(find.text('نام و امضای فروشنده'), findsOneWidget);
    expect(find.text('نام و امضای خریدار'), findsOneWidget);
    expect(find.textContaining('danapardaz'), findsNothing);

    final boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 2);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      await File(
        'ui-preview/83-invoice-clean-theme.png',
      ).writeAsBytes(bytes!.buffer.asUint8List());
    });
  });
}
