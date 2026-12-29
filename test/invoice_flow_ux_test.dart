import 'dart:io';
import 'dart:ui' as ui;

import 'package:datetime/app/theme/app_palette.dart';
import 'package:datetime/data/local/app_database.dart';
import 'package:datetime/features/business/business_models.dart';
import 'package:datetime/features/business/business_provider.dart';
import 'package:datetime/features/business/invoice_form_page.dart';
import 'package:datetime/features/business/invoices_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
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
    await rootBundle.load('assets/icons3d/invoice.webp');
  });
}

Future<void> _capture(
  WidgetTester tester,
  GlobalKey key,
  String path, {
  bool settle = true,
}) async {
  if (settle) await tester.pump(const Duration(milliseconds: 700));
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

  testWidgets('فلو سریع فاکتور و اسنک‌بار صدور', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await _fonts(tester);
    tester.view.physicalSize = const Size(780, 1688);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final provider = BusinessSuiteProvider();
    await provider.addCustomer(BizCustomer(id: 'c1', name: 'علی رضایی'));
    final key = GlobalKey();
    final router = GoRouter(
      initialLocation: '/invoices/new',
      routes: [
        GoRoute(path: '/invoices', builder: (_, _) => const InvoicesPage()),
        GoRoute(
          path: '/invoices/new',
          builder: (_, _) => const InvoiceFormPage(initialCustomerId: 'c1'),
        ),
      ],
    );
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: provider),
          ChangeNotifierProvider(create: (_) => AppDatabase()),
        ],
        child: MaterialApp.router(
          debugShowCheckedModeBanner: false,
          theme: ThemeData(
            fontFamily: 'Vazirmatn',
            scaffoldBackgroundColor: const Color(0xFFF4F4F1),
            extensions: const [AppPalette.pastelPink],
          ),
          routerConfig: router,
          builder: (_, child) => RepaintBoundary(
            key: key,
            child: Directionality(
              textDirection: TextDirection.rtl,
              child: child!,
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 600));

    // چاپ/اشتراک قبل از صدور نیست.
    expect(find.byTooltip('چاپ PDF'), findsNothing);
    expect(find.byTooltip('اشتراک‌گذاری PDF'), findsNothing);
    // یک ردیف خالی آماده است؛ دکمه افزودن ردیف بعدی را با انیمیشن می‌آورد.
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('invoice-add-next-item')),
      500,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('نام کالا/خدمت *'), findsOneWidget);
    expect(find.textContaining('تا انتها بکشید'), findsNothing);
    // ترتیب ردیف: نام، قیمت، تعداد و واحد، تخفیف و مالیات.
    final nameY = tester.getTopLeft(find.text('نام کالا/خدمت *')).dy;
    final priceY = tester.getTopLeft(find.text('قیمت')).dy;
    final qtyY = tester.getTopLeft(find.text('تعداد')).dy;
    final discountY = tester.getTopLeft(find.text('تخفیف ردیف')).dy;
    expect(nameY, lessThan(priceY));
    expect(priceY, lessThan(qtyY));
    expect(qtyY, lessThan(discountY));
    await tester.drag(find.byType(Scrollable).first, const Offset(0, 520));
    await tester.pump(const Duration(milliseconds: 400));
    await _capture(tester, key, 'ui-preview/75-invoice-item-order.png');
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('invoice-add-next-item')),
      500,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.byKey(const ValueKey('invoice-add-next-item')));
    await tester.pump(const Duration(milliseconds: 700));
    expect(find.text('نام کالا/خدمت *'), findsNWidgets(2));

    // پر کردن ردیف اول و صدور.
    final nameFields = find.byType(TextField);
    final focused = find.byWidgetPredicate(
      (w) => w is EditableText && w.focusNode.hasFocus,
    );
    await tester.enterText(focused, 'کوتاهی مو');
    expect(nameFields, findsWidgets);
    // صدور و پیش‌نویس آخر اسکرول‌اند.
    await tester.scrollUntilVisible(
      find.text('صدور فاکتور'),
      600,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('صدور فاکتور'));
    // گرفتن عکس واقعی فرم async واقعی است؛ در تست اجازهٔ اجراش را می‌دهیم.
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 600)),
    );
    // موج اعوجاجی از دکمهٔ صدور روی کانتینر پخش می‌شود؛
    // فریم‌به‌فریم جلو می‌رویم تا تیکر انیمیشن واقعاً حرکت کند.
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(
      find.byKey(const ValueKey('invoice-distortion-wave')),
      findsOneWidget,
    );
    await _capture(
      tester,
      key,
      'ui-preview/81-invoice-distortion-wave.png',
      settle: false,
    );
    // بعد موج، نمایش فاکتور با چاپ/اشتراک باز است.
    for (var i = 0; i < 22; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('چاپ'), findsOneWidget);
    expect(find.text('اشتراک PDF'), findsOneWidget);
    await _capture(tester, key, 'ui-preview/82-invoice-preview-after-wave.png');
    // بستن نمایش به لیست فاکتورها برمی‌گردد.
    await tester.tap(find.byKey(const ValueKey('invoice-wave-close')));
    await tester.pump(const Duration(milliseconds: 700));
  });

  testWidgets('پیش‌نمایش و قابل پرداخت آخر فرم', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await _fonts(tester);
    tester.view.physicalSize = const Size(780, 1688);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final provider = BusinessSuiteProvider();
    await provider.addCustomer(BizCustomer(id: 'c1', name: 'علی رضایی'));
    final key = GlobalKey();
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: provider),
          ChangeNotifierProvider(create: (_) => AppDatabase()),
        ],
        child: MaterialApp.router(
          debugShowCheckedModeBanner: false,
          theme: ThemeData(
            fontFamily: 'Vazirmatn',
            scaffoldBackgroundColor: const Color(0xFFF4F4F1),
            extensions: const [AppPalette.pastelPink],
          ),
          routerConfig: GoRouter(
            routes: [
              GoRoute(
                path: '/',
                builder: (_, _) =>
                    const InvoiceFormPage(initialCustomerId: 'c1'),
              ),
            ],
          ),
          builder: (_, child) => RepaintBoundary(
            key: key,
            child: Directionality(
              textDirection: TextDirection.rtl,
              child: child!,
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 600));
    await tester.scrollUntilVisible(
      find.text('قابل پرداخت'),
      600,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('پیش‌نمایش زنده سربرگ'), findsOneWidget);
    // پیش‌نمایش سربرگ پیش‌فرض خاموش است.
    expect(tester.widget<Switch>(find.byType(Switch).last).value, isFalse);
    expect(find.text('قابل پرداخت'), findsOneWidget);
    await _capture(tester, key, 'ui-preview/37-invoice-form-end.png');
  });
}
