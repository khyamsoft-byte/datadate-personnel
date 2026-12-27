import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:datetime/features/business/business_models.dart';
import 'package:datetime/features/business/business_provider.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.it_nomads.com/flutter_secure_storage'),
          (call) async => null,
        );
  });

  Future<BusinessSuiteProvider> loadedProvider() async {
    final provider = BusinessSuiteProvider();
    for (var i = 0; i < 50 && !provider.loaded; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    expect(provider.loaded, isTrue);
    return provider;
  }

  test('پوشه، بارکد تکراری، بایگانی و سطح موجودی', () async {
    final provider = await loadedProvider();
    final folder = await provider.addProductFolder('مواد اولیه');
    expect(provider.folderNameExists('مواد اولیه'), isTrue);
    await provider.renameProductFolder(folder.id, 'مواد خام');
    expect(provider.folderName(folder.id), 'مواد خام');

    await provider.addInventoryItem(
      InventoryItem(
        id: 'p1',
        name: 'روغن زیتون',
        barcode: '6260123456789',
        folderId: folder.id,
        stockQty: 4,
        unit: 'بطری',
        salePrice: 385000,
        purchasePrice: 300000,
        minStock: 5,
      ),
    );
    expect(provider.barcodeExists('6260123456789'), isTrue);
    expect(provider.barcodeExists('6260123456789', excludeId: 'p1'), isFalse);
    expect(provider.inventory.single.stockLevel, StockLevel.low);
    expect(provider.lowStockItems.length, 1);
    // موجودی اولیه به‌عنوان گردش ورود با مانده ثبت می‌شود.
    expect(provider.stockMovements.single.type, StockMovementType.inStock);
    expect(provider.stockMovements.single.balanceAfter, 4);

    await provider.setProductArchived('p1', true);
    expect(provider.activeInventory, isEmpty);
    expect(provider.lowStockItems, isEmpty);
    expect(provider.inventoryPurchaseValue, 0);

    await provider.deleteProductFolder(folder.id);
    expect(provider.inventory.single.folderId, isNull);
  });

  test('واحدهای پیش‌فرض کامل، سفارشی و پیش‌فرض', () async {
    final provider = await loadedProvider();
    expect(provider.units.length, 33);
    expect(
      provider.units,
      containsAll(['عدد', 'مترمربع', 'گیگابایت', 'اشتراک']),
    );
    expect(provider.defaultUnit, 'عدد');
    expect(await provider.addCustomUnit('بطری'), isNull);
    expect(await provider.addCustomUnit('بطری'), isNotNull);
    expect(await provider.addCustomUnit('عدد'), isNotNull);
    await provider.setDefaultUnit('بطری');
    expect(provider.defaultUnit, 'بطری');
    await provider.removeCustomUnit('بطری');
    expect(provider.defaultUnit, 'عدد');
    expect(provider.units.length, 33);
  });

  test('کسر خودکار فاکتور/پروژه، پیش‌نویس و سوییچ خاموش', () async {
    final provider = await loadedProvider();
    await provider.addInventoryItem(
      const InventoryItem(
        id: 'p1',
        name: 'جعبه مقوایی',
        stockQty: 100,
        unit: 'عدد',
        purchasePrice: 10000,
        salePrice: 24500,
        minStock: 10,
      ),
    );
    Invoice invoice(InvoiceStatus status) => Invoice(
      id: 'inv1',
      number: '1001',
      customerName: 'فروش نقدی',
      customerId: '',
      isCashSale: true,
      status: status,
      items: const [
        InvoiceItem(
          id: 'i1',
          name: 'جعبه مقوایی',
          qty: 6,
          unitPrice: 24500,
          inventoryItemId: 'p1',
        ),
      ],
    );
    // پیش‌نویس کسر نمی‌کند.
    await provider.addInvoice(invoice(InvoiceStatus.draft));
    expect(provider.inventoryById('p1')!.stockQty, 100);
    // قطعی‌شدن فاکتور: فروش و ماندهٔ بعد از گردش.
    await provider.updateInvoice(invoice(InvoiceStatus.unpaid));
    expect(provider.inventoryById('p1')!.stockQty, 94);
    final sale = provider.stockMovements.first;
    expect(sale.type, StockMovementType.sale);
    expect(sale.balanceAfter, 94);
    expect(sale.signedQty, -6);

    // مصرف پروژه با ضایعات.
    await provider.addProject(
      BizProject(
        id: 'pr1',
        name: 'بسته‌بندی سفارش',
        materials: const [
          ProjectMaterial(
            id: 'm1',
            name: 'جعبه مقوایی',
            qty: 10,
            wastePercent: 10,
            inventoryItemId: 'p1',
          ),
        ],
      ),
    );
    expect(provider.inventoryById('p1')!.stockQty, 83);
    expect(provider.stockMovements.first.type, StockMovementType.projectUse);

    // سوییچ خاموش: فاکتور جدید موجودی را تغییر نمی‌دهد.
    await provider.setAutoStockDeduction(false);
    await provider.addInvoice(
      Invoice(
        id: 'inv2',
        number: '1002',
        customerName: 'فروش نقدی',
        customerId: '',
        isCashSale: true,
        status: InvoiceStatus.unpaid,
        items: const [
          InvoiceItem(
            id: 'i2',
            name: 'جعبه مقوایی',
            qty: 5,
            unitPrice: 24500,
            inventoryItemId: 'p1',
          ),
        ],
      ),
    );
    expect(provider.inventoryById('p1')!.stockQty, 83);

    // گردش دستی خرید و خروج بیش از موجودی.
    expect(
      await provider.adjustStock(
        'p1',
        type: StockMovementType.purchase,
        qty: 17,
        note: 'خرید از تأمین‌کننده',
      ),
      isTrue,
    );
    expect(provider.inventoryById('p1')!.stockQty, 100);
    expect(provider.stockMovements.first.balanceAfter, 100);
    expect(
      await provider.adjustStock(
        'p1',
        type: StockMovementType.outStock,
        qty: 101,
      ),
      isFalse,
    );
  });

  test('گزارش ارزش به تفکیک پوشه و خروجی CSV', () async {
    final provider = await loadedProvider();
    final folder = await provider.addProductFolder('بسته‌بندی');
    await provider.addInventoryItem(
      InventoryItem(
        id: 'p1',
        name: 'جعبه',
        folderId: folder.id,
        stockQty: 10,
        purchasePrice: 1000,
        salePrice: 2000,
      ),
    );
    await provider.addInventoryItem(
      const InventoryItem(
        id: 'p2',
        name: 'برچسب',
        stockQty: 5,
        purchasePrice: 200,
        salePrice: 400,
      ),
    );
    expect(provider.folderValueRows.length, 2);
    expect(provider.folderValueRows.first.folder, 'بسته‌بندی');
    expect(provider.inventoryPurchaseValue, 11000);
    final csv = provider.csvInventoryValueReport();
    expect(csv, contains('بسته‌بندی'));
    expect(csv, contains('11000'));
    // پشتیبان شامل کالا، پوشه و تنظیمات واحد/کسر خودکار است.
    final backup = jsonDecode(provider.exportJson()) as Map<String, dynamic>;
    final data = backup['data'] as Map<String, dynamic>;
    expect((data['inventory'] as List).length, 2);
    expect((data['productFolders'] as List).length, 1);
    expect((data['settings'] as Map)['defaultUnit'], 'عدد');
  });
}
