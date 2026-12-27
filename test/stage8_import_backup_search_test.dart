import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:datetime/features/business/backup_page.dart';
import 'package:datetime/features/business/business_models.dart';
import 'package:datetime/features/business/business_provider.dart';
import 'package:datetime/features/business/excel_import.dart';
import 'package:datetime/features/business/global_search_page.dart';
import 'package:datetime/features/business/import_page.dart';

Future<void> _fonts() async {
  for (final entry in {
    'Vazirmatn': [
      'assets/fonts/Vazirmatn-Regular.ttf',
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
}

Future<void> _capture(WidgetTester tester, GlobalKey key, String path) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 250)),
  );
  await tester.pump(const Duration(milliseconds: 900));
  await tester.pump(const Duration(milliseconds: 900));
  final boundary =
      key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 2);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    await File(path).writeAsBytes(bytes!.buffer.asUint8List());
  });
}

Widget _app(BusinessSuiteProvider provider, GlobalKey key, Widget page) {
  return ChangeNotifierProvider.value(
    value: provider,
    child: MaterialApp.router(
      debugShowCheckedModeBanner: false,
      routerConfig: GoRouter(
        routes: [
          GoRoute(
            path: '/',
            builder: (_, __) => Directionality(
              textDirection: TextDirection.rtl,
              child: RepaintBoundary(key: key, child: page),
            ),
          ),
          GoRoute(
            path: '/import',
            builder: (_, __) => const Directionality(
              textDirection: TextDirection.rtl,
              child: ExcelImportPage(),
            ),
          ),
        ],
      ),
    ),
  );
}

void main() {
  test('csv parse, auto mapping and duplicate keys', () {
    final table = parseImportFile(
      'کالا.csv',
      Uint8List.fromList(
        utf8.encode(
          'بارکد,نام کالا,قیمت,موجودی,پوشه\n'
          '123,شامپو,۱۵۰٬۰۰۰,۲۰,بهداشتی\n'
          '124,"کرم, مرطوب",90000,5,بهداشتی\n',
        ),
      ),
    );
    expect(table.rows.length, 2);
    final mapping = autoMapColumns(ImportKind.products, table.headers);
    expect(mapping['name'], 1);
    expect(mapping['barcode'], 0);
    expect(mapping['salePrice'], 2);
    expect(cellValue(table.rows[1], mapping, 'name'), 'کرم, مرطوب');
    expect(parseImportNumber('۱۵۰٬۰۰۰ تومان'), 150000);
    expect(
      productDuplicateKey('شامپو', '123'),
      productDuplicateKey('دیگر', '۱۲۳'),
    );
    expect(
      customerDuplicateKey('الف', '09123456789', ''),
      customerDuplicateKey('ب', '۰۹۱۲۳۴۵۶۷۸۹', ''),
    );
  });

  test('xlsx template round-trips through parser; xls rejected in Persian', () {
    final bytes = templateXlsx(ImportKind.customers);
    final rows = parseXlsx(bytes);
    expect(rows.first, contains('نام و نام خانوادگی'));
    expect(
      () => parseImportFile('old.xls', Uint8List.fromList([1, 2, 3])),
      throwsA(
        isA<ImportException>().having(
          (e) => e.message,
          'message',
          contains('xlsx'),
        ),
      ),
    );
    expect(templateCsv(ImportKind.products), contains('نام کالا'));
  });

  test(
    'bulk import products/customers with duplicate skip and update',
    () async {
      SharedPreferences.setMockInitialValues({});
      final provider = BusinessSuiteProvider();
      await Future<void>.delayed(const Duration(milliseconds: 80));

      var result = await provider.importProducts([
        (
          const InventoryItem(
            id: 'p1',
            name: 'شامپو',
            barcode: '123',
            stockQty: 20,
            salePrice: 150000,
          ),
          'بهداشتی',
        ),
        (
          const InventoryItem(id: 'p2', name: 'شامپو', barcode: '123'),
          'بهداشتی',
        ),
      ], updateDuplicates: false);
      expect(result, (1, 0, 1));
      expect(provider.productFolders.single.name, 'بهداشتی');
      expect(provider.stockMovements.single.note, contains('ایمپورت'));

      result = await provider.importProducts([
        (
          const InventoryItem(
            id: 'p3',
            name: 'شامپو جدید',
            barcode: '123',
            salePrice: 170000,
          ),
          '',
        ),
      ], updateDuplicates: true);
      expect(result, (0, 1, 0));
      expect(provider.inventory.single.salePrice, 170000);
      expect(provider.inventory.single.stockQty, 20);

      var cust = await provider.importCustomers([
        BizCustomer(id: 'c1', name: 'فروشگاه مرکزی', phone: '09123456789'),
        BizCustomer(id: 'c2', name: 'تکراری', phone: '۰۹۱۲۳۴۵۶۷۸۹'),
      ], updateDuplicates: false);
      expect(cust, (1, 0, 1));
      cust = await provider.importCustomers([
        BizCustomer(
          id: 'c3',
          name: 'فروشگاه مرکزی',
          phone: '09123456789',
          city: 'تهران',
        ),
      ], updateDuplicates: true);
      expect(cust, (0, 1, 0));
      expect(provider.customers.single.city, 'تهران');
    },
  );

  testWidgets('capture import, backup and search pages mobile', (tester) async {
    late BusinessSuiteProvider provider;
    await tester.runAsync(() async {
      await _fonts();
      SharedPreferences.setMockInitialValues({});
      provider = BusinessSuiteProvider();
      await Future<void>.delayed(const Duration(milliseconds: 80));
      await provider.importCustomers([
        BizCustomer(
          id: 'c1',
          name: 'فروشگاه مرکزی',
          phone: '09123456789',
          city: 'تهران',
        ),
      ], updateDuplicates: false);
      await provider.importProducts([
        (
          const InventoryItem(
            id: 'p1',
            name: 'شامپو',
            barcode: '123',
            stockQty: 20,
            salePrice: 150000,
          ),
          'بهداشتی',
        ),
      ], updateDuplicates: false);
    });
    tester.view.physicalSize = const Size(780, 1688);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);

    var key = GlobalKey();
    await tester.pumpWidget(_app(provider, key, const ExcelImportPage()));
    await _capture(tester, key, 'ui-preview/26-import-mobile.png');
    expect(find.text('ایمپورت از اکسل'), findsWidgets);
    expect(find.text('قالب اکسل کالا'), findsOneWidget);

    key = GlobalKey();
    await tester.pumpWidget(_app(provider, key, const BackupPage()));
    await _capture(tester, key, 'ui-preview/27-backup-mobile.png');
    expect(find.text('پشتیبان امن در گوگل درایو'), findsOneWidget);

    key = GlobalKey();
    await tester.pumpWidget(_app(provider, key, const BizGlobalSearchPage()));
    await tester.enterText(find.byType(TextField), 'شامپو');
    await _capture(tester, key, 'ui-preview/28-search-mobile.png');
    expect(find.text('شامپو'), findsWidgets);
    expect(find.textContaining('نتیجه'), findsOneWidget);
  });
}
