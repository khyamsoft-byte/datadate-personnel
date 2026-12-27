import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:datetime/features/business/business_models.dart';
import 'package:datetime/features/business/business_provider.dart';
import 'package:datetime/features/business/customers_page.dart'
    show customerFormError;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('مشتری مرحلهٔ ۲', () {
    test('دادهٔ قدیمی مشتری بدون فیلدهای جدید خوانده می‌شود', () {
      final c = BizCustomer.fromJson({
        'id': '1',
        'name': 'علی رضایی',
        'phone': '09120000000',
        'address': 'تهران',
        'nationalId': '0012345678',
        'notes': '',
        'createdAt': '2026-01-01T00:00:00.000',
      });
      expect(c.firstName, 'علی');
      expect(c.lastName, 'رضایی');
      expect(c.tag, isNull);
      expect(c.gender, CustomerGender.unspecified);
      expect(c.phone2, '');
    });

    test('فیلدهای کامل و تگ در JSON رفت‌وبرگشت می‌شوند', () {
      final c = BizCustomer(
        id: '2',
        firstName: 'سارا',
        lastName: 'محمدی',
        phone: '09120000000',
        phone2: '02122000000',
        gender: CustomerGender.female,
        city: 'اصفهان',
        nationalId: '0012345678',
        email: 'sara@example.com',
        postalCode: '1234567890',
        cardNumber: '6037991234567890',
        accountNumber: '123456',
        iban: 'IR123456789012345678901234',
        tag: CustomerTag.vip,
      );
      final back = BizCustomer.fromJson(c.toJson());
      expect(back.name, 'سارا محمدی');
      expect(back.tag, CustomerTag.vip);
      expect(back.gender, CustomerGender.female);
      expect(back.iban, c.iban);
      expect(back.city, 'اصفهان');
    });

    test('اعتبارسنجی فارسی فرم مشتری', () {
      expect(customerFormError(firstName: ''), isNotNull);
      expect(customerFormError(firstName: 'علی', phone: '123'), isNotNull);
      expect(customerFormError(firstName: 'علی', email: 'bad'), isNotNull);
      expect(
        customerFormError(firstName: 'علی', cardNumber: '1234'),
        isNotNull,
      );
      expect(customerFormError(firstName: 'علی', iban: 'IR123'), isNotNull);
      expect(
        customerFormError(
          firstName: 'علی',
          phone: '۰۹۱۲۳۴۵۶۷۸۹',
          email: 'a@b.ir',
          postalCode: '1234567890',
          cardNumber: '6037991234567890',
          iban: 'IR123456789012345678901234',
        ),
        isNull,
      );
    });
  });

  group('فاکتور مرحلهٔ ۲', () {
    Invoice build({
      num taxPercent = 0,
      num roundingUnit = 0,
      num totalDiscount = 0,
      num totalDiscountPercent = 0,
    }) => Invoice(
      id: 'inv1',
      number: '1043',
      customerId: 'c1',
      customerName: 'فروشگاه مرکزی',
      title: 'فروش',
      tag: InvoiceTag.urgent,
      items: const [
        InvoiceItem(
          id: 'i1',
          name: 'کالا',
          qty: 2,
          unitPrice: 100000,
          inventoryItemId: 's1',
        ),
      ],
      totalDiscount: totalDiscount,
      totalDiscountPercent: totalDiscountPercent,
      taxPercent: taxPercent,
      roundingUnit: roundingUnit,
    );

    test('دادهٔ قدیمی فاکتور با پیش‌فرض‌ها خوانده می‌شود', () {
      final inv = Invoice.fromJson({
        'id': 'x',
        'number': '1001',
        'customerId': 'c1',
        'customerName': 'مشتری',
        'items': [
          {'id': 'i', 'name': 'کالا', 'qty': 1, 'unitPrice': 5000},
        ],
      });
      expect(inv.tag, InvoiceTag.none);
      expect(inv.taxPercent, 0);
      expect(inv.roundingUnit, 0);
      expect(inv.isCashSale, isFalse);
      expect(inv.grandTotal, 5000);
      expect(inv.displayTitle, 'فاکتور فروش');
    });

    test('مالیات کل و رند شدن در جمع نهایی', () {
      // ۲۰۰٬۰۰۰ + ۱۰٪ مالیات = ۲۲۰٬۰۰۰ → رند ۵۰۰۰ همان می‌ماند
      expect(build(taxPercent: 10, roundingUnit: 5000).grandTotal, 220000);
      // تخفیف ۱۲٬۳۴۵ → ۱۸۷٬۶۵۵ → رند ۱۰۰۰ = ۱۸۸٬۰۰۰
      final rounded = build(totalDiscount: 12345, roundingUnit: 1000);
      expect(rounded.grandTotal, 188000);
      expect(rounded.roundingAmount, 345);
    });

    test('تگ، عنوان و پیوند انبار در JSON حفظ می‌شود', () {
      final back = Invoice.fromJson(build().toJson());
      expect(back.tag, InvoiceTag.urgent);
      expect(back.title, 'فروش');
      expect(back.items.single.inventoryItemId, 's1');
    });

    test('شماره تکراری و پیگیری مشتری در پروایدر', () async {
      SharedPreferences.setMockInitialValues({});
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
            const MethodChannel('plugins.it_nomads.com/flutter_secure_storage'),
            (call) async => null,
          );
      final provider = BusinessSuiteProvider();
      await Future<void>.delayed(const Duration(milliseconds: 50));
      provider.invoices = [build()];
      provider.customers = [
        BizCustomer(id: 'c1', firstName: 'فروشگاه', lastName: 'مرکزی'),
      ];
      provider.followUps = [
        CustomerFollowUp(
          id: 'f1',
          customerName: 'فروشگاه مرکزی',
          customerId: 'c1',
          scheduledAt: DateTime.now(),
          note: 'پیگیری تسویه',
        ),
      ];
      expect(provider.invoiceNumberExists('1043'), isTrue);
      expect(provider.invoiceNumberExists('1043', excludeId: 'inv1'), isFalse);
      expect(provider.invoiceNumberExists('1044'), isFalse);
      expect(provider.followUpsForCustomer('c1'), hasLength(1));
    });
  });
}
