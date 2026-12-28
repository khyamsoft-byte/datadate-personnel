import 'dart:io';
import 'dart:ui' as ui;

import 'package:datetime/app/theme/app_palette.dart';
import 'package:datetime/app/theme/app_theme.dart';
import 'package:datetime/data/local/app_database.dart';
import 'package:datetime/data/repositories/settings_repository.dart';
import 'package:datetime/features/business/business_provider.dart';
import 'package:datetime/features/business/invoice_form_page.dart';
import 'package:datetime/features/business/settings_models.dart';
import 'package:datetime/features/business/widgets.dart';
import 'package:datetime/features/settings/presentation/pages/settings_page.dart';
import 'package:datetime/features/settings/presentation/providers/settings_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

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

Future<void> _capture(WidgetTester tester, GlobalKey key, String path) async {
  await tester.pump(const Duration(milliseconds: 500));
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

  test('جداکننده هزارگان و ذخیره سوییچ‌های ردیف', () {
    expect(groupedAmountText('1000000'), '1,000,000');
    expect(groupedAmountText('۱۲۵۰۰۰'), '125,000');
    expect(groupedAmountText(''), '');
    const settings = InvoiceSettings(
      enableRowDiscount: false,
      enableRowTax: false,
    );
    final restored = InvoiceSettings.fromJson(settings.toJson());
    expect(restored.enableRowDiscount, isFalse);
    expect(restored.enableRowTax, isFalse);
    expect(const InvoiceSettings().enableRowDiscount, isTrue);
    expect(const InvoiceSettings().enableRowTax, isTrue);
  });

  testWidgets('سوییچ تخفیف/مالیات ردیف در تنظیمات و قیمت گروه‌بندی‌شده', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await _fonts(tester);
    tester.view.physicalSize = const Size(780, 1688);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final db = AppDatabase();
    final business = BusinessSuiteProvider();
    final key = GlobalKey();
    Widget app(Widget home) => MultiProvider(
      providers: [
        ChangeNotifierProvider<BusinessSuiteProvider>.value(value: business),
        ChangeNotifierProvider<AppDatabase>.value(value: db),
        ChangeNotifierProvider(
          create: (_) => SettingsProvider(LocalSettingsRepository(db), db),
        ),
      ],
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.build(AppPalette.pastelPink),
        home: RepaintBoundary(
          key: key,
          child: Directionality(textDirection: TextDirection.rtl, child: home),
        ),
      ),
    );

    await tester.pumpWidget(app(const SettingsPage(initialTab: 'invoice')));
    await tester.pump(const Duration(milliseconds: 600));
    await tester.scrollUntilVisible(
      find.text('مالی'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('مالی').first);
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('ردیف‌های فاکتور'), findsOneWidget);
    expect(find.text('تخفیف ردیف'), findsOneWidget);
    expect(find.text('مالیات ردیف'), findsOneWidget);
    await _capture(tester, key, 'ui-preview/77-invoice-row-settings.png');

    // خاموش‌کردن هر دو سوییچ، فیلدها را از فرم فاکتور حذف می‌کند.
    for (final label in ['تخفیف ردیف', 'مالیات ردیف']) {
      final row = find.ancestor(
        of: find.text(label),
        matching: find.byType(Row),
      );
      final toggle = find.descendant(of: row, matching: find.byType(Switch));
      await tester.ensureVisible(toggle);
      await tester.tap(toggle);
      await tester.pump(const Duration(milliseconds: 300));
    }
    expect(business.invoiceSettings.enableRowDiscount, isFalse);
    expect(business.invoiceSettings.enableRowTax, isFalse);

    await tester.pumpWidget(app(const InvoiceFormPage()));
    await tester.pump(const Duration(milliseconds: 600));
    await tester.scrollUntilVisible(
      find.text('قیمت'),
      400,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('تخفیف ردیف'), findsNothing);
    expect(find.text('مالیات ردیف'), findsNothing);

    // تایپ قیمت: هر سه رقم یک کاما.
    final priceField = find.ancestor(
      of: find.text('تومان'),
      matching: find.byType(TextField),
    );
    await tester.enterText(priceField.first, '1250000');
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('1,250,000'), findsOneWidget);
    await _capture(tester, key, 'ui-preview/78-invoice-price-grouped.png');
  });
}
