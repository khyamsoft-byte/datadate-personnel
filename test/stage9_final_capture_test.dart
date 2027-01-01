import 'dart:io';
import 'dart:ui' as ui;

import 'package:datetime/app/splash_screen.dart';
import 'package:datetime/app/theme/app_palette.dart';
import 'package:datetime/app/theme/app_theme.dart';
import 'package:datetime/core/responsive/app_shell.dart';
import 'package:datetime/data/local/app_database.dart';
import 'package:datetime/features/business/business_models.dart';
import 'package:datetime/features/business/business_provider.dart';
import 'package:datetime/features/business/business_reports_page.dart';
import 'package:datetime/features/business/voice_invoice_panel.dart';
import 'package:datetime/features/business/widgets.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:datetime/features/onboarding/help_center_page.dart';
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
    await rootBundle.load('assets/icons3d/reports.webp');
    await rootBundle.load('assets/icons3d/dashboard.webp');
    await rootBundle.load('assets/icons3d/ai.webp');
    final spheres = await rootBundle.load('assets/image/voice-spheres.webp');
    final codec = await ui.instantiateImageCodec(spheres.buffer.asUint8List());
    await codec.getNextFrame();
  });
}

Future<void> _capture(WidgetTester tester, GlobalKey key, String path) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 350)),
  );
  await tester.pump(const Duration(milliseconds: 700));
  final boundary =
      key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 2);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    await File(path).writeAsBytes(bytes!.buffer.asUint8List());
  });
}

Widget _app(
  GlobalKey key,
  Widget child,
  BusinessSuiteProvider provider, {
  bool actualAppTheme = false,
}) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider.value(value: provider),
      ChangeNotifierProvider(create: (_) => AppDatabase()),
    ],
    child: MaterialApp.router(
      debugShowCheckedModeBanner: false,
      // اسکرین‌شات فاکتور صوتی با تم واقعی اپ گرفته می‌شود تا ردیف‌ها
      // دقیقاً همان چیزی باشند که کاربر در اپ می‌بیند، نه تم سادهٔ تست.
      theme: actualAppTheme
          ? AppTheme.build(AppPalette.light)
          : ThemeData(
              fontFamily: 'Vazirmatn',
              scaffoldBackgroundColor: const Color(0xFFF4F4F1),
              extensions: const [AppPalette.pastelPink],
            ),
      routerConfig: GoRouter(
        routes: [
          GoRoute(
            path: '/',
            builder: (_, _) => Directionality(
              textDirection: TextDirection.rtl,
              child: RepaintBoundary(key: key, child: child),
            ),
          ),
        ],
      ),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('capture 29 voice invoice mobile', (tester) async {
    await _fonts(tester);
    tester.view.physicalSize = const Size(780, 1688);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final provider = BusinessSuiteProvider()
      ..loaded = true
      ..trialStartedAt = DateTime.now();
    final key = GlobalKey();
    await tester.pumpWidget(
      _app(
        key,
        Scaffold(
          backgroundColor: const Color(0xFF0E0E10),
          body: SafeArea(
            child: Column(
              children: [
                const Padding(
                  padding: EdgeInsets.fromLTRB(16, 10, 16, 4),
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: Text(
                      'فاکتور جدید',
                      style: TextStyle(
                        fontFamily: 'Lalezar',
                        fontSize: 24,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: VoiceInvoicePanel(
                    initialTranscript:
                        'برای آقای رضایی دو تا دریل شارژی چهار میلیون تومان و یک جعبه ابزار هشتصد و پنجاه هزار تومان',
                    autoParseOnInit: true,
                    initiallyRecording: true,
                    tinyAsrStatusOverride: 'not-downloaded',
                    tinyAsrProgressOverride: .45,
                    onSave: (_) async {},
                    onEditManual: (_) {},
                  ),
                ),
              ],
            ),
          ),
        ),
        provider,
        actualAppTheme: true,
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await _capture(tester, key, 'ui-preview/29-voice-invoice-mobile.png');
    expect(find.textContaining('رضایی'), findsWidgets);
    // متن «هوش مصنوعی خاموش است» در بخش بگو نشان داده نمی‌شود.
    expect(find.textContaining('هوش مصنوعی خاموش'), findsNothing);
    // ردیف‌ها مثل اسکرین‌شات مرجع: بدون حاشیه و با پس‌زمینهٔ خاکستری روشن،
    // حتی زیر تم واقعی اپ.
    final priceField = tester.widget<TextField>(
      find.byWidgetPredicate(
        (w) => w is TextField && w.controller?.text == '4,000,000',
      ),
    );
    expect(priceField.decoration?.fillColor, const Color(0xFFF0F0EC));
    expect(
      (priceField.decoration?.enabledBorder as OutlineInputBorder?)?.borderSide,
      BorderSide.none,
    );
    expect(priceField.textAlign, TextAlign.center);

    // خط پیشرفت دانلود از چپ به راست پر می‌شود، با اینکه کارت RTL است.
    final progress = find.byKey(const ValueKey('tinyasr-download-progress'));
    expect(progress, findsOneWidget);
    expect(Directionality.of(tester.element(progress)), TextDirection.ltr);
    expect(tester.widget<LinearProgressIndicator>(progress).value, .45);

    // کره‌های پشت میکروفون تمام‌عرض بخش صدا را می‌پوشانند.
    final spheres = find.byKey(const ValueKey('voice-spheres-background'));
    expect(spheres, findsOneWidget);
    expect(tester.getSize(spheres).width, 390);
    expect(tester.getTopLeft(spheres).dx, 0);

    // ترتیب ردیف ویس: اول نام مشتری، بعد نام قلم، قیمت تمام‌عرض،
    // و تعداد و واحد کنار هم در یک ردیف.
    Finder fieldByText(String text) => find.byWidgetPredicate(
      (w) => w is TextField && w.controller?.text == text,
    );
    final customerY = tester.getCenter(fieldByText('آقای رضایی')).dy;
    final nameY = tester.getCenter(fieldByText('دریل شارژی')).dy;
    final priceY = tester.getCenter(fieldByText('4,000,000')).dy;
    final qtyY = tester.getCenter(fieldByText('2')).dy;
    final unit = find.byType(DropdownButtonFormField<String>).first;
    expect(find.text('عدد'), findsWidgets);
    expect(customerY, lessThan(nameY));
    expect(nameY, lessThan(priceY));
    expect(priceY, lessThan(qtyY));
    expect(tester.getCenter(unit).dy, closeTo(qtyY, 1));
    // قیمت تمام‌عرض است؛ از فیلد تعداد پهن‌تر است.
    expect(
      tester.getSize(fieldByText('4,000,000')).width,
      greaterThan(tester.getSize(fieldByText('2')).width),
    );

    // تایپ زنده: متن گفته‌شده هنگام ضبط بالای میکروفون دیده می‌شود.
    expect(find.byKey(const ValueKey('voice-live-typing')), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('voice-live-typing')),
        matching: find.textContaining('دریل شارژی'),
      ),
      findsOneWidget,
    );

    // مالیات پیش‌فرض بخش ویس صفر است.
    final taxField = tester.widget<TextField>(
      find.byWidgetPredicate(
        (w) => w is TextField && w.decoration?.labelText == 'مالیات (٪)',
      ),
    );
    expect(taxField.controller?.text, '0');
  });

  testWidgets('capture 30 reports mobile', (tester) async {
    await _fonts(tester);
    tester.view.physicalSize = const Size(780, 1688);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final now = DateTime.now();
    final fixtureInvoices = <Invoice>[
      Invoice(
        id: 'inv-1',
        number: '101',
        customerName: 'آقای رضایی',
        customerId: 'c1',
        issuedAt: now,
        items: const [
          InvoiceItem(id: 'i1', name: 'دریل شارژی', qty: 2, unitPrice: 4000000),
          InvoiceItem(id: 'i2', name: 'جعبه ابزار', unitPrice: 850000),
        ],
        payments: [InvoicePayment(id: 'p1', amount: 400000, date: now)],
      ),
      Invoice(
        id: 'inv-2',
        number: '102',
        customerName: 'سارا احمدی',
        customerId: 'c2',
        issuedAt: now.subtract(const Duration(days: 2)),
        items: const [
          InvoiceItem(id: 'i3', name: 'رنگ مو', qty: 2, unitPrice: 250000),
        ],
      ),
    ];
    final provider = BusinessSuiteProvider()
      ..loaded = true
      ..trialStartedAt = now
      ..invoices = fixtureInvoices;
    final key = GlobalKey();
    await tester.pumpWidget(_app(key, const BusinessReportsPage(), provider));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    provider
      ..loaded = true
      ..trialStartedAt = DateTime.now()
      ..invoices = fixtureInvoices;
    await tester.pumpWidget(_app(key, const BusinessReportsPage(), provider));
    await tester.pump();
    await tester.drag(find.byType(ListView), const Offset(0, -900));
    await tester.pump(const Duration(milliseconds: 500));
    await _capture(tester, key, 'ui-preview/30-reports-mobile.png');
    expect(find.textContaining('Excel'), findsWidgets);
  });

  testWidgets('capture 31 help mobile', (tester) async {
    await _fonts(tester);
    tester.view.physicalSize = const Size(780, 1688);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final provider = BusinessSuiteProvider()..loaded = true;
    final key = GlobalKey();
    await tester.pumpWidget(_app(key, const HelpCenterPage(), provider));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await _capture(tester, key, 'ui-preview/31-help-mobile.png');
    expect(find.text('شروع سریع'), findsOneWidget);
  });

  testWidgets('capture 32 splash mobile', (tester) async {
    await _fonts(tester);
    tester.view.physicalSize = const Size(780, 1688);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final provider = BusinessSuiteProvider()..loaded = true;
    final key = GlobalKey();
    await tester.pumpWidget(_app(key, DataDateSplash(onDone: () {}), provider));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 650));
    await _capture(tester, key, 'ui-preview/32-splash-mobile.png');
    expect(find.text('دیتادیت'), findsOneWidget);
    expect(find.text('DataDate'), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('capture 33 bottom nav liquid bubble states', (tester) async {
    await _fonts(tester);
    tester.view.physicalSize = const Size(780, 1688);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final provider = BusinessSuiteProvider()..loaded = true;
    final key = GlobalKey();
    await tester.pumpWidget(
      _app(
        key,
        Scaffold(
          backgroundColor: const Color(0xFF0E0E10),
          body: SafeArea(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Text(
                  'حباب شیشه‌ای مایع ناوبری',
                  style: TextStyle(
                    fontFamily: 'Lalezar',
                    fontSize: 24,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 28),
                for (final location in [
                  '/dashboard',
                  '/invoices',
                  '/employees',
                  '/attendance',
                ]) ...[
                  MobileBottomNav(
                    location: location,
                    onSelect: (_) {},
                    onAdd: () {},
                  ),
                  const SizedBox(height: 18),
                ],
              ],
            ),
          ),
        ),
        provider,
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await _capture(tester, key, 'ui-preview/33-bottom-nav-mobile.png');
    expect(find.text('حضور و غیاب'), findsWidgets);
    expect(find.text('بیشتر'), findsNothing);
  });

  testWidgets('capture 34 voice idle mobile', (tester) async {
    await _fonts(tester);
    tester.view.physicalSize = const Size(780, 1688);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final provider = BusinessSuiteProvider()
      ..loaded = true
      ..trialStartedAt = DateTime.now();
    final key = GlobalKey();
    await tester.pumpWidget(
      _app(
        key,
        Scaffold(
          backgroundColor: const Color(0xFF0E0E10),
          body: SafeArea(
            child: VoiceInvoicePanel(
              onSave: (_) async {},
              onEditManual: (_) {},
            ),
          ),
        ),
        provider,
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await _capture(tester, key, 'ui-preview/34-voice-idle-mobile.png');
    expect(find.text('اسم مشتریت چیه؟'), findsOneWidget);
  });

  testWidgets('capture 35 app bar order menu title icons-left', (tester) async {
    await _fonts(tester);
    tester.view.physicalSize = const Size(780, 1688);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final provider = BusinessSuiteProvider()..loaded = true;
    final key = GlobalKey();
    await tester.pumpWidget(
      _app(
        key,
        ShellMenuScope(
          isMobile: true,
          openDrawer: () {},
          child: BizScaffold(
            title: 'فاکتورها',
            actions: [
              IconButton(
                tooltip: 'جست‌وجو',
                onPressed: () {},
                icon: const HugeIcon(
                  icon: HugeIcons.strokeRoundedSearch01,
                  size: 22,
                ),
              ),
            ],
            body: const Center(child: Text('منو، عنوان، آیکون‌ها گوشهٔ چپ')),
          ),
        ),
        provider,
      ),
    );
    await tester.pump();
    await _capture(tester, key, 'ui-preview/35-appbar-mobile.png');
    final menuX = tester.getCenter(find.bySemanticsLabel('منو')).dx;
    final titleX = tester.getCenter(find.text('فاکتورها')).dx;
    final searchX = tester.getCenter(find.byTooltip('جست‌وجو')).dx;
    // RTL: منو راست‌ترین، بعد عنوان، آیکون در گوشهٔ چپ.
    expect(menuX, greaterThan(titleX));
    expect(titleX, greaterThan(searchX));
  });
}
