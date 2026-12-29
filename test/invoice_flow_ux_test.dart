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
    // هر دو دکمهٔ افزودن زیر ردیف‌اند و بالای بخش نیستند.
    expect(find.text('خدمت / ردیف دستی'), findsNothing);
    expect(find.text('افزودن از انبار'), findsOneWidget);
    expect(find.text('خدمت / کالای جدید'), findsOneWidget);
    final rowY = tester.getTopLeft(find.text('نام کالا/خدمت *')).dy;
    expect(
      tester.getTopLeft(find.text('افزودن از انبار')).dy,
      greaterThan(rowY),
    );
    expect(
      tester.getTopLeft(find.text('خدمت / کالای جدید')).dy,
      greaterThan(rowY),
    );
    expect(find.textContaining('تا انتها بکشید'), findsNothing);
    // ترتیب ردیف: نام، قیمت و واحد هم‌ردیف، تعداد، تخفیف و مالیات.
    final nameY = tester.getTopLeft(find.text('نام کالا/خدمت *')).dy;
    final priceY = tester.getTopLeft(find.text('قیمت')).dy;
    final unitY = tester.getTopLeft(find.text('واحد')).dy;
    final qtyY = tester.getTopLeft(find.text('تعداد')).dy;
    final discountY = tester.getTopLeft(find.text('تخفیف ردیف')).dy;
    expect(nameY, lessThan(priceY));
    expect(unitY, priceY);
    expect(priceY, lessThan(qtyY));
    expect(qtyY, lessThan(discountY));
    // قیمت ردیف جدید خالی است، نه صفر.
    expect(
      find.byWidgetPredicate(
        (w) =>
            w is TextField &&
            w.controller?.text.isEmpty == true &&
            w.decoration?.suffixText == 'تومان',
      ),
      findsOneWidget,
    );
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
    // بعد از افزودن، دکمه‌ها زیر ردیف دوم پدید آمده‌اند.
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('invoice-add-next-item')),
      500,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pump(const Duration(milliseconds: 400));
    final secondRowY = tester.getTopLeft(find.text('نام کالا/خدمت *').last).dy;
    expect(
      tester.getTopLeft(find.text('خدمت / کالای جدید')).dy,
      greaterThan(secondRowY),
    );
    // پیش‌فرض فاکتور جدید: بدون رند و بدون سررسید.
    expect(find.textContaining('بدون رند'), findsWidgets);
    expect(find.text('بدون سررسید'), findsOneWidget);
    expect(find.textContaining('سررسید:'), findsNothing);
    // مالیات کل فاکتور جدید پیش‌فرض صفر است.
    expect(find.textContaining('مالیات ۰٪'), findsOneWidget);
    await _capture(tester, key, 'ui-preview/87-invoice-add-buttons-below.png');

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
    for (var i = 0; i < 16; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    // بدون هیچ افکت موجی: برگشت به لیست فاکتورها و اسنک‌بار گلس سبز
    // تایمردار صدور روی آن.
    expect(find.byKey(const ValueKey('invoice-distortion-wave')), findsNothing);
    expect(find.byKey(const ValueKey('invoice-issued-snack')), findsOneWidget);
    expect(find.byKey(const ValueKey('invoice-issued-fill')), findsOneWidget);
    expect(find.text('صدور فاکتور'), findsNothing);
    await _capture(
      tester,
      key,
      'ui-preview/36-invoice-issued-snack.png',
      settle: false,
    );
    // لمس اسنک‌بار نمایش فاکتور با چاپ/اشتراک را باز می‌کند.
    await tester.tap(find.byKey(const ValueKey('invoice-issued-snack')));
    await tester.pump(const Duration(milliseconds: 800));
    expect(find.text('چاپ'), findsOneWidget);
    expect(find.text('اشتراک PDF'), findsOneWidget);
    await _capture(tester, key, 'ui-preview/82-invoice-preview.png');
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
    // پدینگ پایین فرم برای دکمه‌های انتهایی زیر ناوبری شناور کافی است.
    final listPadding =
        tester.widget<ListView>(find.byType(ListView).first).padding!
            as EdgeInsets;
    expect(listPadding.bottom, 124);
    await _capture(tester, key, 'ui-preview/37-invoice-form-end.png');
  });
}
