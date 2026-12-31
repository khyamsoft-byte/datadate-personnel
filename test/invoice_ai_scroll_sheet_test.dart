import 'dart:io';
import 'dart:ui' as ui;

import 'package:datetime/app/theme/app_palette.dart';
import 'package:datetime/app/theme/app_theme.dart';
import 'package:datetime/core/responsive/app_shell.dart';
import 'package:datetime/core/widgets/feedback.dart';
import 'package:datetime/data/local/app_database.dart';
import 'package:datetime/features/business/business_models.dart';
import 'package:datetime/features/business/business_provider.dart';
import 'package:datetime/features/business/invoice_form_page.dart';
import 'package:datetime/features/business/invoice_issued_snack.dart';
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

  testWidgets('اسکرول بخش هوش مصنوعی تب‌ها و ناوبری را پنهان و برمی‌گرداند', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await _fonts(tester);
    tester.view.physicalSize = const Size(780, 1200);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    addTearDown(() => ShellNavVisibility.hidden.value = false);
    final provider = BusinessSuiteProvider()
      ..loaded = true
      ..inventory = [
        const InventoryItem(
          id: 'p1',
          name: 'دریل شارژی تسکو',
          unit: 'عدد',
          salePrice: 4500000,
        ),
      ];
    final key = GlobalKey();
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: provider),
          ChangeNotifierProvider(create: (_) => AppDatabase()),
        ],
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.build(AppPalette.light),
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: RepaintBoundary(key: key, child: const InvoiceFormPage()),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 600));
    await tester.tap(find.byKey(const ValueKey('invoice-tab-ai')));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.enterText(
      find.byKey(const ValueKey('voice-bottom-text-field')),
      'آقای سعیدی',
    );
    await tester.pump(const Duration(milliseconds: 300));
    await tester.ensureVisible(
      find.byKey(const ValueKey('voice-customer-confirm')),
    );
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.byKey(const ValueKey('voice-customer-confirm')));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.enterText(
      find.byKey(const ValueKey('voice-bottom-text-field')),
      'دریل شارژی تسکو ۲ عدد پنج میلیون تومان',
    );
    await tester.pump(const Duration(milliseconds: 300));
    // هیروی بلندتر یعنی تأیید مشتری با اسکرول دیده شده؛ برگرد بالا تا
    // تب‌ها دوباره ظاهر شوند.
    await tester.dragFrom(const Offset(8, 300), const Offset(0, 520));
    await tester.pump(const Duration(milliseconds: 600));
    await tester.dragFrom(const Offset(8, 300), const Offset(0, 520));
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.byKey(const ValueKey('invoice-tab-ai')), findsOneWidget);
    expect(ShellNavVisibility.hidden.value, isFalse);
    await _capture(tester, key, 'ui-preview/105-invoice-ai-scroll-top.png');

    await tester.dragFrom(const Offset(195, 180), const Offset(0, -260));
    await tester.pump(const Duration(milliseconds: 600));
    expect(
      find.byKey(const ValueKey('invoice-mode-tabs-hidden')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('invoice-tab-ai')), findsNothing);
    expect(ShellNavVisibility.hidden.value, isTrue);
    expect(find.byKey(const ValueKey('voice-mic-button')), findsOneWidget);
    await _capture(tester, key, 'ui-preview/106-invoice-ai-scroll-hidden.png');

    await tester.dragFrom(const Offset(8, 300), const Offset(0, 520));
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.byKey(const ValueKey('invoice-tab-ai')), findsOneWidget);
    expect(ShellNavVisibility.hidden.value, isFalse);
  });

  testWidgets('باتم‌شیت پیش‌نمایش فاکتور دکمه ضربدر بستن دارد', (tester) async {
    await _fonts(tester);
    tester.view.physicalSize = const Size(1000, 1600);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final provider = BusinessSuiteProvider()..loaded = true;
    final invoice = Invoice(
      id: 'inv1',
      number: '1',
      customerName: 'آقای سعیدی',
      customerId: '',
      items: [
        InvoiceItem(
          id: 'i1',
          name: 'دریل شارژی تسکو',
          qty: 2,
          unitPrice: 5000000,
        ),
      ],
    );
    final key = GlobalKey();
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: provider,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.build(AppPalette.dark),
          builder: (context, child) => RepaintBoundary(key: key, child: child),
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(
              body: Builder(
                builder: (context) => Center(
                  child: FilledButton(
                    onPressed: () => showInvoicePreviewSheet(context, invoice),
                    child: const Text('باز کردن شیت'),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('باز کردن شیت'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('invoice-sheet-close')), findsOneWidget);
    expect(find.byTooltip('بستن'), findsOneWidget);
    // عنوان فاکتور سمت راست، ضربدر بستن سمت چپ.
    expect(
      tester.getCenter(find.text('فاکتور ۱')).dx,
      greaterThan(
        tester.getCenter(find.byKey(const ValueKey('invoice-sheet-close'))).dx,
      ),
    );
    await _capture(
      tester,
      key,
      'ui-preview/110-invoice-sheet-title-right-close-left-dark.png',
    );
    await tester.tap(find.byKey(const ValueKey('invoice-sheet-close')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('invoice-sheet-close')), findsNothing);

    // همان چیدمان در تم روشن.
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: provider,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.build(AppPalette.light),
          builder: (context, child) => RepaintBoundary(key: key, child: child),
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(
              body: Builder(
                builder: (context) => Center(
                  child: FilledButton(
                    onPressed: () => showInvoicePreviewSheet(context, invoice),
                    child: const Text('باز کردن شیت'),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('باز کردن شیت'));
    await tester.pumpAndSettle();
    expect(
      tester.getCenter(find.text('فاکتور ۱')).dx,
      greaterThan(
        tester.getCenter(find.byKey(const ValueKey('invoice-sheet-close'))).dx,
      ),
    );
    await _capture(
      tester,
      key,
      'ui-preview/110-invoice-sheet-title-right-close-left-light.png',
    );
    await tester.tap(find.byKey(const ValueKey('invoice-sheet-close')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('invoice-sheet-close')), findsNothing);
  });

  testWidgets('شیت مشترک هم ضربدر بستن با تول‌تیپ فارسی دارد', (tester) async {
    tester.view.physicalSize = const Size(780, 1400);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.build(AppPalette.light),
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(
            body: Builder(
              builder: (context) => Center(
                child: FilledButton(
                  onPressed: () => showAppSheet<void>(
                    context,
                    title: 'عنوان شیت',
                    child: const Text('محتوای شیت'),
                  ),
                  child: const Text('شیت'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('شیت'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('app-sheet-close')), findsOneWidget);
    expect(find.byTooltip('بستن'), findsOneWidget);
    expect(
      tester.getCenter(find.text('عنوان شیت')).dx,
      greaterThan(
        tester.getCenter(find.byKey(const ValueKey('app-sheet-close'))).dx,
      ),
    );
    await tester.tap(find.byKey(const ValueKey('app-sheet-close')));
    await tester.pumpAndSettle();
    expect(find.text('محتوای شیت'), findsNothing);
  });
}
