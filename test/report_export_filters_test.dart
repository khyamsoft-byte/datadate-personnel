import 'dart:io';
import 'dart:ui' as ui;

import 'package:datetime/app/theme/app_palette.dart';
import 'package:datetime/app/theme/app_theme.dart';
import 'package:datetime/core/utils/jalali.dart';
import 'package:datetime/data/local/app_database.dart';
import 'package:datetime/features/business/business_models.dart';
import 'package:datetime/features/business/business_provider.dart';
import 'package:datetime/features/business/business_reports_page.dart';
import 'package:datetime/features/business/excel_import.dart';
import 'package:datetime/features/business/report_export_filters.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

Invoice _invoice(String id, DateTime issuedAt) => Invoice(
  id: id,
  number: id,
  customerName: 'مشتری $id',
  customerId: 'customer-$id',
  issuedAt: issuedAt,
  items: const [InvoiceItem(id: 'item', name: 'خدمت', unitPrice: 1000)],
);

AttendanceEntry _attendance(String id, DateTime checkIn) => AttendanceEntry(
  id: id,
  employeeId: 'employee-$id',
  employeeName: 'پرسنل $id',
  checkIn: checkIn,
);

Future<void> _fonts() async {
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
  await rootBundle.load('assets/icons3d/reports.webp');
}

Widget _app(GlobalKey key, BusinessSuiteProvider provider, AppPalette palette) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider.value(value: provider),
      ChangeNotifierProvider(create: (_) => AppDatabase()),
    ],
    child: MaterialApp.router(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.build(palette),
      routerConfig: GoRouter(
        routes: [
          GoRoute(
            path: '/',
            builder: (_, _) => Directionality(
              textDirection: TextDirection.rtl,
              child: RepaintBoundary(
                key: key,
                child: const BusinessReportsPage(),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

Future<void> _capture(WidgetTester tester, GlobalKey key, String path) async {
  await tester.pump(const Duration(milliseconds: 350));
  final boundary =
      key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 2);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    await File(path).writeAsBytes(bytes!.buffer.asUint8List());
  });
}

Future<void> _scrollToExports(WidgetTester tester) async {
  for (var i = 0; i < 5 && find.text('نوع خروجی').evaluate().isEmpty; i++) {
    await tester.drag(find.byType(ListView).first, const Offset(0, -650));
    await tester.pump(const Duration(milliseconds: 250));
  }
  await tester.ensureVisible(find.text('نوع خروجی'));
  await tester.pump(const Duration(milliseconds: 300));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('تعریف بازه‌ها: امروز، ۷ روز اخیر و ماه شمسی جاری', () {
    final now = DateTime(2026, 12, 31, 12);
    final today = ReportExportRange.today.resolve(now: now);
    expect(today.start, DateTime(2026, 12, 31));
    expect(today.endExclusive, DateTime(2027, 1, 1));

    final week = ReportExportRange.week.resolve(now: now);
    expect(week.start, DateTime(2026, 12, 25));
    expect(week.endExclusive, DateTime(2027, 1, 1));
    expect(week.contains(DateTime(2026, 12, 24, 23, 59)), isFalse);

    final jalali = JalaliDate.fromDateTime(now);
    final month = ReportExportRange.month.resolve(now: now);
    expect(month.start, JalaliDate(jalali.year, jalali.month, 1).toDateTime());
    expect(
      month.endExclusive,
      JalaliDate(jalali.year, jalali.month, 1).addMonths(1).toDateTime(),
    );
  });

  test('فیلتر زمانی واقعاً روی فاکتور و حضور اعمال می‌شود', () {
    final now = DateTime(2026, 12, 31, 12);
    final provider = BusinessSuiteProvider()
      ..invoices = [
        _invoice('today', now),
        _invoice('week-edge', DateTime(2026, 12, 25, 9)),
        _invoice('old', DateTime(2026, 12, 24, 9)),
      ]
      ..attendance = [
        _attendance('today', now),
        _attendance('week-edge', DateTime(2026, 12, 25, 9)),
        _attendance('old', DateTime(2026, 12, 24, 9)),
      ];

    expect(
      provider.rowsInvoices(range: ReportExportRange.today, now: now),
      hasLength(2),
    );
    expect(
      provider
          .rowsInvoices(range: ReportExportRange.week, now: now)
          .map((row) => row.first),
      containsAll(['شماره', 'today', 'week-edge']),
    );
    expect(
      provider.csvInvoices(range: ReportExportRange.week, now: now),
      isNot(contains('old')),
    );
    expect(
      provider.rowsAttendance(range: ReportExportRange.today, now: now),
      hasLength(2),
    );
    expect(
      provider
          .rowsAttendance(range: ReportExportRange.week, now: now)
          .map((row) => row.first),
      containsAll(['پرسنل', 'پرسنل today', 'پرسنل week-edge']),
    );
    expect(
      provider.csvAttendance(range: ReportExportRange.week, now: now),
      isNot(contains('پرسنل old')),
    );
  });

  test('پروژه با تاریخ شروع و انبار با گردش همان بازه فیلتر می‌شود', () {
    final now = DateTime(2026, 12, 31, 12);
    final provider = BusinessSuiteProvider()
      ..projects = [
        BizProject(id: 'new', name: 'پروژه جدید', startAt: now),
        BizProject(
          id: 'old',
          name: 'پروژه قدیمی',
          startAt: DateTime(2026, 12, 20),
        ),
      ]
      ..inventory = const [
        InventoryItem(id: 'moved', name: 'کالای گردش‌دار', stockQty: 2),
        InventoryItem(id: 'still', name: 'کالای بدون گردش', stockQty: 3),
      ]
      ..stockMovements = [
        StockMovement(
          id: 'movement',
          itemId: 'moved',
          itemName: 'کالای گردش‌دار',
          type: StockMovementType.inStock,
          qty: 2,
          createdAt: now,
        ),
      ];

    final projects = provider.rowsProjectsReport(
      range: ReportExportRange.today,
      now: now,
    );
    expect(
      projects.where((row) => row.length > 1).map((row) => row[1]),
      contains('پروژه جدید'),
    );
    expect(
      projects.where((row) => row.length > 1).map((row) => row[1]),
      isNot(contains('پروژه قدیمی')),
    );

    final inventory = provider.rowsInventory(
      range: ReportExportRange.today,
      now: now,
    );
    expect(
      inventory.where((row) => row.isNotEmpty).map((row) => row.first),
      contains('کالای گردش‌دار'),
    );
    expect(
      inventory.where((row) => row.isNotEmpty).map((row) => row.first),
      isNot(contains('کالای بدون گردش')),
    );
  });

  test('خروجی خالی فیلترشده CSV و Excel معتبرِ فقط‌سربرگ می‌سازد', () {
    final provider = BusinessSuiteProvider();
    final now = DateTime(2026, 12, 31, 12);
    expect(
      provider.csvInvoices(range: ReportExportRange.today, now: now),
      contains('شماره'),
    );
    expect(
      parseXlsx(
        provider.xlsxInvoices(range: ReportExportRange.today, now: now),
      ),
      hasLength(1),
    );
    expect(
      parseXlsx(
        provider.xlsxAttendance(range: ReportExportRange.today, now: now),
      ),
      hasLength(1),
    );
  });

  testWidgets('تب نوع فقط همان خروجی را نشان می‌دهد و اسکرین‌شات می‌گیرد', (
    tester,
  ) async {
    await tester.runAsync(_fonts);
    tester.view.physicalSize = const Size(780, 1688);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final provider = BusinessSuiteProvider()..loaded = true;
    provider.invoices = [_invoice('today', DateTime.now())];
    provider.attendance = [_attendance('today', DateTime.now())];

    final lightKey = GlobalKey();
    await tester.pumpWidget(_app(lightKey, provider, AppPalette.light));
    await tester.pump(const Duration(milliseconds: 300));
    provider.invoices = [_invoice('today', DateTime.now())];
    provider.attendance = [_attendance('today', DateTime.now())];
    provider.notifyListeners();
    await tester.pump(const Duration(milliseconds: 300));
    await _scrollToExports(tester);

    expect(find.text('CSV'), findsNWidgets(5));
    await tester.tap(find.text('حضور و غیاب').first);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('امروز'));
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('CSV'), findsOneWidget);
    expect(find.text('Excel'), findsOneWidget);
    expect(
      find.text('حقوق و پورسانت'),
      findsOneWidget,
    ); // فقط تب، نه ردیف خروجی
    await _capture(
      tester,
      lightKey,
      'ui-preview/99-reports-export-filters-light.png',
    );

    final darkKey = GlobalKey();
    await tester.pumpWidget(_app(darkKey, provider, AppPalette.dark));
    await tester.pump(const Duration(milliseconds: 300));
    await _scrollToExports(tester);
    await tester.tap(find.text('حضور و غیاب').first);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('امروز'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('CSV'), findsOneWidget);
    await _capture(
      tester,
      darkKey,
      'ui-preview/99-reports-export-filters-dark.png',
    );
  });

  testWidgets('برای حقوق محدودیت ماهانه شفاف نمایش داده می‌شود', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(780, 1688);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final provider = BusinessSuiteProvider()..loaded = true;
    await tester.pumpWidget(_app(GlobalKey(), provider, AppPalette.light));
    await tester.pump(const Duration(milliseconds: 300));
    await _scrollToExports(tester);
    await tester.tap(find.text('حقوق و پورسانت').first);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('امروز'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(
      find.textContaining('فیلتر زمانی روی آن اعمال نمی‌شود'),
      findsOneWidget,
    );
  });
}
