import 'dart:convert';

import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:datetime/features/business/business_models.dart';
import 'package:datetime/features/business/business_provider.dart';
import 'package:datetime/features/business/image_processing.dart';
import 'package:datetime/features/business/invoice_pdf.dart';
import 'package:datetime/app/theme/app_palette.dart';
import 'package:datetime/app/theme/app_theme.dart';
import 'package:datetime/data/local/app_database.dart';
import 'package:datetime/data/repositories/settings_repository.dart';
import 'package:datetime/features/business/settings_models.dart';
import 'package:datetime/features/settings/presentation/pages/settings_page.dart';
import 'package:datetime/features/settings/presentation/providers/settings_provider.dart';
import 'package:provider/provider.dart';

/// تست‌های مرحلهٔ ۶: مدل تنظیمات، برچسب تگ، تگ پیگیری، PDF با
/// سوییچ‌ها/قالب‌ها و اعتبارسنجی/فشرده‌سازی تصویر.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('مدل تنظیمات', () {
    test('پیش‌فرض‌ها مطابق کانسپت‌اند', () {
      const settings = AppSettings();
      expect(settings.general.language, AppLanguage.fa);
      expect(settings.general.calendar, AppCalendar.jalali);
      expect(settings.general.digits, DigitsMode.byLanguage);
      expect(settings.general.currency, CurrencyUnit.toman);
      expect(settings.invoice.defaultRoundingUnit, 0);
      expect(settings.invoice.defaultTaxPercent, 0);
      expect(settings.invoice.defaultSettlementDays, 0);
      expect(settings.invoice.printTemplate, InvoicePrintTemplate.brandColor);
      expect(settings.invoice.showSellerSignature, isTrue);
      expect(settings.invoice.showStamp, isTrue);
      expect(settings.invoice.showTaxBreakdown, isTrue);
      expect(settings.invoice.showPaymentDetails, isTrue);
      expect(settings.invoice.showItemBarcode, isFalse);
      expect(settings.invoice.showCustomerBalance, isTrue);
      expect(settings.invoice.showSettlementDate, isTrue);
      expect(settings.invoice.showUnitCalculation, isTrue);
      expect(settings.invoice.showDiscount, isFalse);
    });

    test('مالیات پیش‌فرض قدیمی ۱۰ در تنظیمات ذخیره‌شده صفر می‌شود', () {
      expect(
        InvoiceSettings.fromJson(const {
          'defaultTaxPercent': 10,
        }).defaultTaxPercent,
        0,
      );
      expect(
        InvoiceSettings.fromJson(const {
          'defaultTaxPercent': 10,
          'defaultsVersion': 2,
        }).defaultTaxPercent,
        10,
      );
    });

    test('رفت‌وبرگشت JSON همهٔ فیلدها را حفظ می‌کند', () {
      const original = AppSettings(
        general: GeneralSettings(
          digits: DigitsMode.english,
          currency: CurrencyUnit.rial,
        ),
        invoice: InvoiceSettings(
          showSellerSignature: false,
          showStamp: false,
          showTaxBreakdown: false,
          showPaymentDetails: false,
          showItemBarcode: true,
          showCustomerBalance: false,
          showSettlementDate: false,
          showUnitCalculation: false,
          showDiscount: true,
          settlementMethod: SettlementMethod.fixedDate,
          defaultSettlementDays: 45,
          reminderMessage: 'یادآوری {شماره}',
          defaultRoundingUnit: 5000,
          printTemplate: InvoicePrintTemplate.englishLtr,
          defaultTaxPercent: 9,
          headerTitle: 'عنوان بالا',
          footerTitle: 'عنوان پایین',
          paymentInfoLine1: 'سطر یک',
          paymentInfoLine2: 'سطر دو',
          sellerAddress: 'نشانی فروشنده',
        ),
        tags: TagLabelSettings(
          invoice: {'urgent': 'خیلی فوری'},
          customer: {'vip': 'مشتری طلایی'},
          followUp: {'important': 'اولویت‌دار'},
        ),
      );
      final restored = AppSettings.fromJson(
        Map<String, dynamic>.from(
          jsonDecode(jsonEncode(original.toJson())) as Map,
        ),
      );
      expect(jsonEncode(restored.toJson()), jsonEncode(original.toJson()));
    });

    test('JSON خالی و خراب به پیش‌فرض برمی‌گردد', () {
      final restored = AppSettings.fromJson(const {
        'general': {'digits': 'نامعتبر', 'currency': 42},
        'invoice': {'printTemplate': 'نامعتبر'},
        'tags': {'invoice': 'خراب'},
      });
      expect(restored.general.digits, DigitsMode.byLanguage);
      expect(restored.invoice.printTemplate, InvoicePrintTemplate.brandColor);
      expect(restored.tags.invoice, isEmpty);
    });

    test('قالب‌بندی پیش‌نمایش: ارقام و واحد پول', () {
      const faToman = GeneralSettings();
      expect(faToman.formatMoney(2080500), '۲٬۰۸۰٬۵۰۰ تومان');
      const enRial = GeneralSettings(
        digits: DigitsMode.english,
        currency: CurrencyUnit.rial,
      );
      expect(enRial.formatMoney(2080500), '20,805,000 ریال');
      expect(enRial.convertDigits('۱۲۴'), '124');
      const faDigits = GeneralSettings(digits: DigitsMode.persian);
      expect(faDigits.convertDigits('124'), '۱۲۴');
    });

    test('پیام یادآوری جای‌نگهدارها را پر می‌کند', () {
      const inv = InvoiceSettings();
      final text = inv.renderReminder(
        customerName: 'آقای رضایی',
        invoiceNumber: '۱۲۴',
        amountText: '۲٬۰۸۰٬۵۰۰ تومان',
        dueDateText: '۶ دی ۱۴۰۵',
      );
      expect(text, contains('آقای رضایی'));
      expect(text, contains('۱۲۴'));
      expect(text, isNot(contains('{')));
    });
  });

  group('برچسب تگ‌ها', () {
    test('برچسب سفارشی بر پیش‌فرض اولویت دارد و خالی یعنی پیش‌فرض', () {
      const tags = TagLabelSettings(
        invoice: {'urgent': 'خیلی فوری', 'wholesale': '  '},
        customer: {'vip': 'مشتری طلایی'},
        followUp: {'agreed': 'قطعی شده'},
      );
      expect(tags.invoiceTagLabel(InvoiceTag.urgent), 'خیلی فوری');
      expect(tags.invoiceTagLabel(InvoiceTag.wholesale), 'عمده');
      expect(tags.invoiceTagLabel(InvoiceTag.none), 'بدون برچسب');
      expect(tags.customerTagLabel(CustomerTag.vip), 'مشتری طلایی');
      expect(tags.customerTagLabel(CustomerTag.regular), 'دائمی');
      expect(tags.followUpTagLabel(FollowUpTag.agreed), 'قطعی شده');
      expect(tags.followUpTagLabel(FollowUpTag.review), 'بررسی');
    });

    test('رنگ تگ‌های پیگیری ثابت و متمایز است', () {
      final colors = FollowUpTag.values.map((t) => t.colorValue).toSet();
      expect(colors.length, FollowUpTag.values.length);
      expect(FollowUpTag.values.map((t) => t.label), [
        'مهم',
        'فوری',
        'پیگیری',
        'توافق‌شده',
        'مذاکره',
        'نمایشگاه',
        'بررسی',
      ]);
    });
  });

  group('تگ پیگیری', () {
    test('رفت‌وبرگشت JSON با تگ', () {
      final followUp = CustomerFollowUp(
        id: 'f1',
        customerName: 'مشتری',
        scheduledAt: DateTime(2026, 12, 28, 10),
        tag: FollowUpTag.negotiation,
      );
      final restored = CustomerFollowUp.fromJson(followUp.toJson());
      expect(restored.tag, FollowUpTag.negotiation);
    });

    test('دادهٔ قدیمی بدون تگ خوانده می‌شود', () {
      final restored = CustomerFollowUp.fromJson({
        'id': 'f-old',
        'customerName': 'مشتری قدیمی',
        'scheduledAt': DateTime(2026, 1, 1).toIso8601String(),
        'status': 'pending',
        'note': '',
      });
      expect(restored.tag, isNull);
      expect(restored.customerName, 'مشتری قدیمی');
    });

    test('copyWith تگ را عوض و پاک می‌کند', () {
      final followUp = CustomerFollowUp(
        id: 'f1',
        customerName: 'مشتری',
        scheduledAt: DateTime(2026, 12, 28),
        tag: FollowUpTag.important,
      );
      expect(
        followUp.copyWith(tag: FollowUpTag.review).tag,
        FollowUpTag.review,
      );
      expect(followUp.copyWith(clearTag: true).tag, isNull);
      expect(followUp.copyWith().tag, FollowUpTag.important);
    });
  });

  group('ماندگاری در پروایدر', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
            const MethodChannel('plugins.it_nomads.com/flutter_secure_storage'),
            (call) async => null,
          );
    });

    test('تنظیمات ذخیره و در نمونهٔ تازه خوانده می‌شود', () async {
      final provider = BusinessSuiteProvider();
      await provider.load();
      await provider.updateGeneralSettings(
        const GeneralSettings(currency: CurrencyUnit.rial),
      );
      await provider.updateInvoiceSettings(
        provider.invoiceSettings.copyWith(
          showItemBarcode: true,
          defaultTaxPercent: 9,
        ),
      );
      await provider.updateTagLabels(
        const TagLabelSettings(invoice: {'urgent': 'خیلی فوری'}),
      );
      expect(provider.invoiceTagLabel(InvoiceTag.urgent), 'خیلی فوری');

      final reloaded = BusinessSuiteProvider();
      await reloaded.load();
      expect(reloaded.generalSettings.currency, CurrencyUnit.rial);
      expect(reloaded.invoiceSettings.showItemBarcode, isTrue);
      expect(reloaded.invoiceSettings.defaultTaxPercent, 9);
      expect(reloaded.invoiceTagLabel(InvoiceTag.urgent), 'خیلی فوری');
      expect(reloaded.customerTagLabel(CustomerTag.vip), 'ویژه');
    });

    test('ماندهٔ مشتری و بارکد انبار برای چاپ محاسبه می‌شود', () async {
      final provider = BusinessSuiteProvider();
      await provider.load();
      await provider.addCustomer(
        BizCustomer(id: 'c1', firstName: 'مشتری', lastName: 'آزمایشی'),
      );
      await provider.addInventoryItem(
        const InventoryItem(
          id: 's1',
          name: 'کالا',
          barcode: '6260123456789',
          stockQty: 10,
        ),
      );
      final invoice = Invoice(
        id: 'i1',
        number: '124',
        customerId: 'c1',
        customerName: 'مشتری آزمایشی',
        items: const [
          InvoiceItem(
            id: 'r1',
            name: 'کالا',
            unitPrice: 100000,
            inventoryItemId: 's1',
          ),
        ],
      );
      await provider.addInvoice(invoice);
      expect(provider.customerBalanceForInvoice(invoice), 100000);
      expect(provider.itemBarcodesFor(invoice), {'s1': '6260123456789'});
      // فاکتور فروش نقدی: ماندهٔ خودش
      final cash = Invoice(
        id: 'i2',
        number: '125',
        customerId: '',
        customerName: 'فروش نقدی',
        items: const [InvoiceItem(id: 'r2', name: 'خدمت', unitPrice: 5000)],
      );
      expect(provider.customerBalanceForInvoice(cash), 5000);
    });

    test('تنظیمات در خروجی و ورودی پشتیبان می‌ماند', () async {
      final provider = BusinessSuiteProvider();
      await provider.load();
      await provider.updateInvoiceSettings(
        provider.invoiceSettings.copyWith(
          printTemplate: InvoicePrintTemplate.bwLowInk,
          headerTitle: 'عنوان پشتیبان',
        ),
      );
      final exported = provider.exportJson();

      final restored = BusinessSuiteProvider();
      await restored.load();
      await restored.importJson(exported);
      expect(
        restored.invoiceSettings.printTemplate,
        InvoicePrintTemplate.bwLowInk,
      );
      expect(restored.invoiceSettings.headerTitle, 'عنوان پشتیبان');
    });
  });

  group('تصویر تنظیمات', () {
    // PNG کوچک ساخته‌شده در خود تست
    late String tinyPng;
    setUpAll(() async {
      final recorder = ui.PictureRecorder();
      Canvas(recorder).drawRect(
        const Rect.fromLTWH(0, 0, 12, 12),
        Paint()..color = const Color(0xFFBFE35C),
      );
      final image = await recorder.endRecording().toImage(12, 12);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      tinyPng =
          'data:image/png;base64,${base64Encode(data!.buffer.asUint8List())}';
    });

    test('قالب نامعتبر و حجم بیش از ۲ مگابایت رد می‌شود', () {
      final gif = 'data:image/gif;base64,${base64Encode('GIF89a'.codeUnits)}';
      expect(validateSettingsImageDataUrl(gif), contains('پشتیبانی نمی‌شود'));
      final huge = Uint8List(maxSettingsImageBytes + 1);
      huge.setAll(0, [0x89, 0x50, 0x4E, 0x47]);
      expect(
        validateSettingsImageDataUrl(
          'data:image/png;base64,${base64Encode(huge)}',
        ),
        contains('۲ مگابایت'),
      );
      expect(validateSettingsImageDataUrl(null), isNotNull);
      expect(validateSettingsImageDataUrl(tinyPng), isNull);
    });

    test('تصویر کوچک دست‌نخورده ذخیره می‌شود', () async {
      final result = await processSettingsImage(tinyPng);
      expect(result.ok, isTrue);
      expect(result.compressed, isFalse);
      expect(result.dataUrl, startsWith('data:image/png;base64,'));
    });

    test('تصویر بزرگ خودکار کوچک و فشرده می‌شود', () async {
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      canvas.drawRect(
        const Rect.fromLTWH(0, 0, 1600, 1200),
        Paint()..color = const Color(0xFFBFE35C),
      );
      final picture = recorder.endRecording();
      final image = await picture.toImage(1600, 1200);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      final source =
          'data:image/png;base64,${base64Encode(data!.buffer.asUint8List())}';

      final result = await processSettingsImage(source);
      expect(result.ok, isTrue);
      expect(result.compressed, isTrue);
      final bytes = base64Decode(result.dataUrl!.split(',').last);
      final codec = await ui.instantiateImageCodec(bytes);
      final frame = await codec.getNextFrame();
      expect(frame.image.width, lessThanOrEqualTo(maxSettingsImageDimension));
      expect(frame.image.height, lessThanOrEqualTo(maxSettingsImageDimension));
    });
  });

  group('PDF فاکتور با تنظیمات', () {
    Invoice buildInvoice() => Invoice(
      id: 'inv-1',
      number: '124',
      customerId: 'c1',
      customerName: 'فروشگاه مرکزی',
      customerPhone: '09123456789',
      items: const [
        InvoiceItem(
          id: 'row-1',
          name: 'کالای آزمایشی',
          qty: 2,
          unitPrice: 500000,
          discountPercent: 10,
          taxPercent: 10,
          inventoryItemId: 's1',
        ),
        InvoiceItem(id: 'row-2', name: 'خدمت نصب', qty: 1, unitPrice: 300000),
      ],
      totalDiscount: 50000,
      taxPercent: 10,
      roundingUnit: 100,
      issuedAt: DateTime(2026, 12, 27),
      dueAt: DateTime(2027, 1, 26),
      payments: [
        InvoicePayment(id: 'p1', amount: 400000, date: DateTime(2026, 12, 28)),
      ],
    );

    const profile = BusinessProfile(
      name: 'کسب‌وکار آزمایشی',
      address: 'تهران، خیابان نمونه',
      phone: '02112345678',
      bankName: 'بانک نمونه',
      iban: 'IR120170000000123456789012',
    );

    void expectPdf(Uint8List bytes) {
      expect(bytes.length, greaterThan(1000));
      expect(String.fromCharCodes(bytes.take(4)), '%PDF');
    }

    test('پیش‌فرض و همهٔ سوییچ‌های روشن ساخته می‌شود', () async {
      expectPdf(await buildInvoicePdf(buildInvoice(), profile));
      const allOn = AppSettings(
        invoice: InvoiceSettings(showItemBarcode: true, showDiscount: true),
      );
      final bytes = await buildInvoicePdf(
        buildInvoice(),
        profile,
        settings: allOn,
        customerBalance: 2500000,
        itemBarcodes: const {'s1': '6260123456789'},
      );
      expectPdf(bytes);
    });

    test('همهٔ سوییچ‌های خاموش ساخته می‌شود و کوچک‌تر است', () async {
      const allOff = AppSettings(
        invoice: InvoiceSettings(
          showSellerSignature: false,
          showStamp: false,
          showTaxBreakdown: false,
          showPaymentDetails: false,
          showItemBarcode: false,
          showCustomerBalance: false,
          showSettlementDate: false,
          showUnitCalculation: false,
          showDiscount: false,
        ),
      );
      const allOn = AppSettings(
        invoice: InvoiceSettings(showItemBarcode: true, showDiscount: true),
      );
      final offBytes = await buildInvoicePdf(
        buildInvoice(),
        profile,
        settings: allOff,
        customerBalance: 2500000,
        itemBarcodes: const {'s1': '6260123456789'},
      );
      final onBytes = await buildInvoicePdf(
        buildInvoice(),
        profile,
        settings: allOn,
        customerBalance: 2500000,
        itemBarcodes: const {'s1': '6260123456789'},
      );
      expectPdf(offBytes);
      expect(offBytes.length, lessThan(onBytes.length));
    });

    test('قالب‌های سیاه‌وسفید و انگلیسی LTR ساخته می‌شوند', () async {
      for (final template in InvoicePrintTemplate.values) {
        final bytes = await buildInvoicePdf(
          buildInvoice(),
          profile,
          settings: AppSettings(
            invoice: InvoiceSettings(printTemplate: template),
          ),
          customerBalance: 900000,
        );
        expectPdf(bytes);
      }
    });

    test('متن سفارشی، ریال و ارقام انگلیسی ساخته می‌شود', () async {
      const settings = AppSettings(
        general: GeneralSettings(
          digits: DigitsMode.english,
          currency: CurrencyUnit.rial,
        ),
        invoice: InvoiceSettings(
          headerTitle: 'عنوان سفارشی بالا',
          footerTitle: 'سپاس از خرید شما',
          paymentInfoLine1: 'شماره کارت نمونه',
          paymentInfoLine2: 'شماره شبای نمونه',
          sellerAddress: 'نشانی سفارشی فروشنده',
          showDiscount: true,
          showItemBarcode: true,
        ),
      );
      final bytes = await buildInvoicePdf(
        buildInvoice(),
        profile,
        settings: settings,
        customerBalance: 1234567,
      );
      expectPdf(bytes);
    });
  });

  group('صفحهٔ تنظیمات', () {
    testWidgets('تب‌ها و زیرتب‌ها باز می‌شوند و سوییچ/برچسب ذخیره می‌شود', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
            const MethodChannel('plugins.it_nomads.com/flutter_secure_storage'),
            (call) async => null,
          );
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      final db = AppDatabase();
      final business = BusinessSuiteProvider();
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<BusinessSuiteProvider>.value(
              value: business,
            ),
            ChangeNotifierProvider(
              create: (_) => SettingsProvider(LocalSettingsRepository(db), db),
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.build(AppPalette.pastelPink),
            home: const Directionality(
              textDirection: TextDirection.rtl,
              child: SettingsPage(),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.text('تنظیمات عمومی'), findsOneWidget);
      expect(find.text('پیش‌نمایش زندهٔ نمونه'), findsOneWidget);

      // تب تنظیمات فاکتور: زیرتب چاپ و خاموش‌کردن بارکد/روشن‌کردن آن
      await tester.tap(find.text('تنظیمات فاکتور').first);
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('روی فاکتور چاپ شود'), findsOneWidget);
      expect(business.invoiceSettings.showItemBarcode, isFalse);
      final barcodeRow = find.ancestor(
        of: find.text('بارکد کالا'),
        matching: find.byType(Row),
      );
      final barcodeSwitch = find.descendant(
        of: barcodeRow,
        matching: find.byType(Switch),
      );
      await tester.ensureVisible(barcodeSwitch);
      await tester.tap(barcodeSwitch);
      await tester.pump(const Duration(milliseconds: 300));
      expect(business.invoiceSettings.showItemBarcode, isTrue);

      // زیرتب‌های تسویه/قالب/مالی/سفارشی بدون خطای چیدمان
      for (final label in ['تسویه', 'قالب', 'مالی', 'سفارشی']) {
        await tester.ensureVisible(find.text(label).first);
        await tester.pump(const Duration(milliseconds: 200));
        await tester.tap(find.text(label).first);
        await tester.pump(const Duration(milliseconds: 400));
        expect(tester.takeException(), isNull, reason: label);
      }
      expect(find.text('متن‌های سفارشی فاکتور'), findsOneWidget);

      // تب تگ رنگی: ویرایش برچسب و ذخیره
      await tester.ensureVisible(find.text('تگ رنگی').first);
      await tester.pump(const Duration(milliseconds: 200));
      await tester.tap(find.text('تگ رنگی').first);
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('تگ‌های رنگی فاکتور'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 400));
      final firstField = find.byWidgetPredicate(
        (w) =>
            w is TextField &&
            (w.decoration?.hintText?.contains('فوری') ?? false),
      );
      await tester.ensureVisible(firstField);
      await tester.enterText(firstField, 'خیلی فوری');
      await tester.pump(const Duration(milliseconds: 200));
      final save = find.text('ذخیرهٔ برچسب‌ها');
      await tester.ensureVisible(save);
      await tester.tap(save);
      await tester.pump(const Duration(milliseconds: 400));
      expect(business.invoiceTagLabel(InvoiceTag.urgent), 'خیلی فوری');

      // تب اشتراک
      await tester.ensureVisible(find.text('اشتراک').first);
      await tester.pump(const Duration(milliseconds: 200));
      await tester.tap(find.text('اشتراک').first);
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('مشاهدهٔ لایسنس سالانه'), findsOneWidget);
      expect(tester.takeException(), isNull);
      // تخلیهٔ تایمر اسنک‌بار ذخیره
      await tester.pump(const Duration(seconds: 5));
    });
  });
}
