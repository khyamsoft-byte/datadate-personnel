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

import 'package:datetime/app/app.dart';
import 'package:datetime/core/responsive/app_shell.dart';
import 'package:datetime/data/local/app_database.dart';
import 'package:datetime/data/models/employee.dart';
import 'package:datetime/data/repositories/activity_repository.dart';
import 'package:datetime/data/repositories/business_settings_repository.dart';
import 'package:datetime/data/repositories/customer_repository.dart';
import 'package:datetime/data/repositories/employee_repository.dart';
import 'package:datetime/data/repositories/service_repository.dart';
import 'package:datetime/data/repositories/settings_repository.dart';
import 'package:datetime/data/repositories/sms_repository.dart';
import 'package:datetime/data/repositories/supabase_auth_repository.dart';
import 'package:datetime/data/repositories/supabase_repository.dart';
import 'package:datetime/features/activity_logs/presentation/providers/activity_provider.dart';
import 'package:datetime/features/business/business_provider.dart';
import 'package:datetime/features/customers/presentation/providers/customers_provider.dart';
import 'package:datetime/features/dashboard/presentation/providers/dashboard_provider.dart';
import 'package:datetime/features/employees/presentation/providers/employees_provider.dart';
import 'package:datetime/features/settings/presentation/providers/business_settings_provider.dart';
import 'package:datetime/features/settings/presentation/providers/settings_provider.dart';

Future<void> _loadFonts() async {
  final fonts = <String, List<String>>{
    'Vazirmatn': [
      'assets/fonts/Vazirmatn-Regular.ttf',
      'assets/fonts/Vazirmatn-Medium.ttf',
      'assets/fonts/Vazirmatn-SemiBold.ttf',
      'assets/fonts/Vazirmatn-Bold.ttf',
    ],
    'Lalezar': ['assets/fonts/Lalezar-Regular.ttf'],
  };
  for (final entry in fonts.entries) {
    final loader = FontLoader(entry.key);
    for (final path in entry.value) {
      final bytes = await File(path).readAsBytes();
      loader.addFont(Future.value(ByteData.view(bytes.buffer)));
    }
    await loader.load();
  }
}

/// کپچر پیشخوان جدید (مرحلهٔ ۱) در موبایل و دسکتاپ با دادهٔ واقعی خالی؛
/// هیچ دادهٔ نمونه‌ای تزریق نمی‌شود.
void main() {
  testWidgets('capture new dashboard screenshots', (tester) async {
    // دادهٔ صرفاً تستی برای اسکرین‌شات مرحلهٔ ۲ (هرگز در اپ seed نمی‌شود).
    final now = DateTime.now();
    String iso(DateTime d) => d.toIso8601String();
    final seedCustomers = [
      {
        'id': 'c1',
        'name': 'فروشگاه مرکزی',
        'firstName': 'فروشگاه',
        'lastName': 'مرکزی',
        'phone': '09123456789',
        'city': 'تهران',
        'tag': 'vip',
        'createdAt': iso(now.subtract(const Duration(days: 300))),
      },
      {
        'id': 'c2',
        'name': 'شرکت پارس',
        'firstName': 'شرکت',
        'lastName': 'پارس',
        'phone': '02188776655',
        'city': 'کرج',
        'tag': 'regular',
        'createdAt': iso(now.subtract(const Duration(days: 200))),
      },
      {
        'id': 'c3',
        'name': 'محمد رضایی',
        'firstName': 'محمد',
        'lastName': 'رضایی',
        'phone': '09351123344',
        'city': 'مشهد',
        'tag': 'badPayer',
        'createdAt': iso(now.subtract(const Duration(days: 90))),
      },
    ];
    Map<String, dynamic> seedInvoice({
      required String id,
      required String number,
      required String customerId,
      required String customerName,
      required num total,
      required num paid,
      required DateTime issued,
      DateTime? due,
      String tag = 'none',
      String? projectId,
    }) => {
      'id': id,
      'number': number,
      'customerId': customerId,
      'customerName': customerName,
      'title': 'فروش',
      'tag': tag,
      'items': [
        {
          'id': '${id}i1',
          'name': 'کالای نمونه تست',
          'qty': 1,
          'unit': 'عدد',
          'unitPrice': total,
          'discountPercent': 0,
          'taxPercent': 0,
        },
      ],
      'status': paid >= total ? 'paid' : (paid > 0 ? 'partial' : 'unpaid'),
      'issuedAt': iso(issued),
      'dueAt': due == null ? null : iso(due),
      'payments': paid > 0
          ? [
              {
                'id': '${id}p1',
                'amount': paid,
                'date': iso(issued),
                'method': 'کارت‌به‌کارت',
                'note': '',
              },
            ]
          : [],
      'createdAt': iso(issued),
      'staffId': id == 'inv1' ? 'e1' : (id == 'inv2' ? 'e2' : null),
      'projectId': projectId,
    };
    final seedInvoices = [
      seedInvoice(
        id: 'inv1',
        number: '1042',
        customerId: 'c1',
        customerName: 'فروشگاه مرکزی',
        total: 25000000,
        paid: 12500000,
        issued: now.subtract(const Duration(days: 2)),
        due: now.add(const Duration(days: 5)),
        tag: 'awaitingPayment',
      ),
      seedInvoice(
        id: 'inv2',
        number: '1041',
        customerId: 'c2',
        customerName: 'شرکت پارس',
        total: 30000000,
        paid: 0,
        issued: now.subtract(const Duration(days: 4)),
        due: now.add(const Duration(days: 1)),
      ),
      // فاکتورهای صرفاً تستی مرحله ۵: سررسید امروز + درآمد پروژه‌ها
      seedInvoice(
        id: 'inv4',
        number: '124',
        customerId: 'c3',
        customerName: 'خانم محمدی',
        total: 9000000,
        paid: 4500000,
        issued: now.subtract(const Duration(days: 15)),
        due: DateTime(now.year, now.month, now.day),
      ),
      seedInvoice(
        id: 'inv5',
        number: '125',
        customerId: 'c1',
        customerName: 'آقای رضایی',
        total: 40000000,
        paid: 20000000,
        issued: now.subtract(const Duration(days: 18)),
        due: now.add(const Duration(days: 12)),
        projectId: 'p1',
      ),
      seedInvoice(
        id: 'inv6',
        number: '126',
        customerId: 'c2',
        customerName: 'خانم محمدی',
        total: 25000000,
        paid: 25000000,
        issued: now.subtract(const Duration(days: 8)),
        due: now.add(const Duration(days: 8)),
        projectId: 'p2',
      ),
      seedInvoice(
        id: 'inv3',
        number: '1038',
        customerId: 'c3',
        customerName: 'محمد رضایی',
        total: 4200000,
        paid: 0,
        issued: now.subtract(const Duration(days: 40)),
        due: now.subtract(const Duration(days: 10)),
        tag: 'followUp',
      ),
    ];
    SharedPreferences.setMockInitialValues({
      'onboarding_seen': true,
      'biz_customers': jsonEncode(seedCustomers),
      'biz_invoices': jsonEncode(seedInvoices),
      'biz_follow_ups': jsonEncode([
        {
          'id': 'f1',
          'customerName': 'فروشگاه مرکزی',
          'customerId': 'c1',
          'scheduledAt': iso(now.add(const Duration(days: 2))),
          'status': 'followUp',
          'note': 'پیگیری تسویه فاکتور ۱۰۴۲',
          'createdAt': iso(now),
        },
        // پیگیری‌های صرفاً تستی مرحله ۵ (تقویم روزانه)
        {
          'id': 'f2',
          'customerName': 'آقای رضایی',
          'customerId': 'c1',
          'scheduledAt': iso(DateTime(now.year, now.month, now.day, 10)),
          'status': 'pending',
          'note': 'پیگیری پرداخت فاکتور ۱۲۴',
          'createdAt': iso(now),
        },
        {
          'id': 'f3',
          'customerName': 'شرکت پارس',
          'customerId': 'c2',
          'scheduledAt': iso(now.subtract(const Duration(days: 4))),
          'status': 'successful',
          'note': 'قرارداد بسته شد',
          'createdAt': iso(now),
        },
        {
          'id': 'f4',
          'customerName': 'محمد رضایی',
          'customerId': 'c3',
          'scheduledAt': iso(now.subtract(const Duration(days: 3))),
          'status': 'followUp',
          'note': 'تماس بی‌پاسخ، دوباره پیگیری شود',
          'createdAt': iso(now),
        },
        {
          'id': 'f5',
          'customerName': 'خانم محمدی',
          'customerId': 'c3',
          'scheduledAt': iso(now.add(const Duration(days: 4))),
          'status': 'pending',
          'note': 'تحویل تجهیزات کافه',
          'createdAt': iso(now),
        },
      ]),
      // پروژه‌ها و چک‌های صرفاً تستی مرحله ۵ (در اپ seed نمی‌شوند).
      'biz_projects': jsonEncode([
        {
          'id': 'p1',
          'name': 'بازسازی فروشگاه مرکزی',
          'customerId': 'c1',
          'customerName': 'آقای رضایی',
          'status': 'active',
          'startAt': iso(now.subtract(const Duration(days: 20))),
          'materials': [
            {'id': 'm1', 'name': 'مصالح ساختمانی', 'qty': 1, 'unit': 'عدد', 'unitCost': 12500000, 'supplier': 'تأمین‌کننده مصالح', 'wastePercent': 0},
          ],
          'staffCosts': [
            {'id': 's1', 'staffId': 'e1', 'staffName': 'سارا رضایی', 'hours': 40, 'days': 0, 'rate': 125000, 'salaryShare': 0, 'commission': 1500000},
          ],
          'expenses': [],
          'notes': '',
          'createdAt': iso(now.subtract(const Duration(days: 20))),
        },
        {
          'id': 'p2',
          'name': 'نصب تجهیزات کافه',
          'customerId': 'c2',
          'customerName': 'خانم محمدی',
          'status': 'active',
          'startAt': iso(now.subtract(const Duration(days: 10))),
          'materials': [
            {'id': 'm2', 'name': 'تجهیزات', 'qty': 1, 'unit': 'عدد', 'unitCost': 9000000, 'supplier': '', 'wastePercent': 0},
          ],
          'staffCosts': [
            {'id': 's2', 'staffId': 'e2', 'staffName': 'محمد احمدی', 'hours': 0, 'days': 8, 'rate': 1000000, 'salaryShare': 0, 'commission': 0},
          ],
          'expenses': [],
          'notes': '',
          'createdAt': iso(now.subtract(const Duration(days: 10))),
        },
      ]),
      'biz_checks': jsonEncode([
        {
          'id': 'ch1', 'direction': 'received', 'amount': 15000000,
          'dueAt': iso(now.add(const Duration(days: 2))),
          'customerId': 'c1', 'customerName': 'آقای رضایی',
          'bank': 'ملت', 'checkNumber': '456781', 'status': 'pending',
          'invoiceId': 'inv5', 'projectId': 'p1', 'note': '',
          'createdAt': iso(now),
        },
        {
          'id': 'ch2', 'direction': 'issued', 'amount': 8500000,
          'dueAt': iso(now.add(const Duration(days: 5))),
          'customerName': 'تأمین‌کننده مواد',
          'bank': 'صادرات', 'checkNumber': '987654', 'status': 'pending',
          'note': '', 'createdAt': iso(now),
        },
        {
          'id': 'ch3', 'direction': 'received', 'amount': 10000000,
          'dueAt': iso(now.subtract(const Duration(days: 2))),
          'customerName': 'خانم محمدی',
          'bank': 'ملی', 'checkNumber': '123456', 'status': 'collected',
          'note': '', 'createdAt': iso(now),
        },
        {
          'id': 'ch4', 'direction': 'received', 'amount': 15000000,
          'dueAt': iso(DateTime(now.year, now.month, now.day)),
          'customerName': 'آقای کریمی',
          'bank': 'تجارت', 'checkNumber': '778899', 'status': 'pending',
          'note': '', 'createdAt': iso(now),
        },
        {
          'id': 'ch5', 'direction': 'issued', 'amount': 3000000,
          'dueAt': iso(now.subtract(const Duration(days: 3))),
          'customerName': 'پیمانکار حمل',
          'bank': 'سپه', 'checkNumber': '112233', 'status': 'pending',
          'note': '', 'createdAt': iso(now),
        },
      ]),
      'biz_check_reminder_days': 3,
      // دادهٔ صرفاً تستی مرحلهٔ ۴ (پرسنل/حضور/حقوق) برای اسکرین‌شات.
      'biz_qr_attendance_enabled': true,
      'biz_payroll': jsonEncode([
        {'employeeId':'e1','baseSalary':18000000,'commissionRatePercent':5,'bonus':0,'deductions':0,'overtimeHourlyRate':150000,'annualLeaveQuotaDays':26,'serviceCommissionRates':{'نصب':8,'مشاوره':3}},
        {'employeeId':'e2','baseSalary':22000000,'commissionRatePercent':0,'bonus':1000000,'deductions':0,'overtimeHourlyRate':200000,'annualLeaveQuotaDays':26,'serviceCommissionRates':{'خدمت فنی':8}},
        {'employeeId':'e3','baseSalary':15000000,'commissionRatePercent':0,'bonus':0,'deductions':0,'overtimeHourlyRate':120000,'annualLeaveQuotaDays':26,'serviceCommissionRates':{}},
      ]),
      'biz_attendance': jsonEncode([
        for (var d = 1; d <= 12; d++)
          if (now.subtract(Duration(days: d)).weekday != DateTime.friday)
            {'id':'a$d','employeeId':'e1','employeeName':'سارا رضایی','checkIn':iso(DateTime(now.year,now.month,now.day).subtract(Duration(days:d)).add(Duration(hours: d==3?9:8, minutes: d==3?12:50))),'checkOut':iso(DateTime(now.year,now.month,now.day).subtract(Duration(days:d)).add(Duration(hours: d==5?18:16, minutes: d==5?30:5))),'expectedStart':540,'expectedEnd':1020,'method':'QR'},
        {'id':'a0','employeeId':'e1','employeeName':'سارا رضایی','checkIn':iso(DateTime(now.year,now.month,now.day,8,52)),'expectedStart':540,'expectedEnd':1020,'method':'QR'},
        {'id':'a00','employeeId':'e2','employeeName':'محمد احمدی','checkIn':iso(DateTime(now.year,now.month,now.day,9,12)),'expectedStart':540,'expectedEnd':1020,'method':'دستی'},
      ]),
      'biz_requests': jsonEncode([
        {'id':'r1','employeeId':'e3','employeeName':'نگار کریمی','kind':'leave','leaveType':'annual','date':iso(now),'endDate':iso(now.add(const Duration(days:1))),'status':'approved','note':'مرخصی خانوادگی','createdAt':iso(now.subtract(const Duration(days:2)))},
        {'id':'r2','employeeId':'e2','employeeName':'محمد احمدی','kind':'leave','leaveType':'hourly','hours':3,'date':iso(now.add(const Duration(days:3))),'status':'pending','note':'کار اداری','createdAt':iso(now)},
      ]),
      // دادهٔ صرفاً تستی مرحلهٔ ۳ (کالا/انبار/واحد) برای اسکرین‌شات.
      'biz_product_folders': jsonEncode([
        {'id': 'fd1', 'name': 'مواد اولیه', 'createdAt': iso(now)},
        {'id': 'fd2', 'name': 'بسته‌بندی', 'createdAt': iso(now)},
        {'id': 'fd3', 'name': 'محصول نهایی', 'createdAt': iso(now)},
      ]),
      'biz_custom_units': jsonEncode(['بطری', 'شیشه']),
      'biz_default_unit': 'عدد',
      'biz_auto_stock_deduction': true,
      'biz_inventory': jsonEncode([
        {
          'id': 's1',
          'name': 'روغن زیتون فرابکر ۱ لیتری',
          'barcode': '6260123456789',
          'folderId': 'fd1',
          'stockQty': 4,
          'unit': 'بطری',
          'salePrice': 385000,
          'purchasePrice': 300000,
          'minStock': 5,
        },
        {
          'id': 's2',
          'name': 'جعبه مقوایی سایز ۳',
          'barcode': '6260987654321',
          'folderId': 'fd2',
          'stockQty': 18,
          'unit': 'عدد',
          'salePrice': 24500,
          'purchasePrice': 15000,
          'minStock': 15,
        },
        {
          'id': 's3',
          'name': 'عسل طبیعی ۹۰۰ گرمی',
          'folderId': 'fd3',
          'stockQty': 126,
          'unit': 'شیشه',
          'salePrice': 520000,
          'purchasePrice': 380000,
          'minStock': 10,
        },
        {
          'id': 's4',
          'name': 'شیشه عسل خالی ۹۰۰ گرمی',
          'folderId': 'fd2',
          'stockQty': 340,
          'unit': 'عدد',
          'salePrice': 45000,
          'purchasePrice': 28000,
          'minStock': 50,
        },
      ]),
      'biz_stock_movements': jsonEncode([
        {
          'id': 'mv1',
          'itemId': 's1',
          'itemName': 'روغن زیتون فرابکر ۱ لیتری',
          'type': 'purchase',
          'qty': 48,
          'note': 'خرید از تأمین‌کننده',
          'unit': 'بطری',
          'balanceAfter': 52,
          'createdAt': iso(now.subtract(const Duration(hours: 3))),
        },
        {
          'id': 'mv2',
          'itemId': 's3',
          'itemName': 'عسل طبیعی ۹۰۰ گرمی',
          'type': 'sale',
          'qty': 6,
          'reference': 'فاکتور ۱۰۴۲',
          'note': 'کسر خودکار موجودی',
          'unit': 'شیشه',
          'balanceAfter': 126,
          'createdAt': iso(now.subtract(const Duration(hours: 6))),
        },
        {
          'id': 'mv3',
          'itemId': 's2',
          'itemName': 'جعبه مقوایی سایز ۳',
          'type': 'projectUse',
          'qty': 40,
          'reference': 'پروژه بسته‌بندی سفارش',
          'note': 'کسر خودکار موجودی',
          'unit': 'عدد',
          'balanceAfter': 18,
          'createdAt': iso(now.subtract(const Duration(days: 1))),
        },
        {
          'id': 'mv4',
          'itemId': 's4',
          'itemName': 'شیشه عسل خالی ۹۰۰ گرمی',
          'type': 'inStock',
          'qty': 120,
          'note': 'برگشت از مشتری',
          'unit': 'عدد',
          'balanceAfter': 340,
          'createdAt': iso(now.subtract(const Duration(days: 1, hours: 4))),
        },
      ]),
    });
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('plugins.it_nomads.com/flutter_secure_storage'),
      (call) async => null,
    );
    await tester.runAsync(_loadFonts);

    final db = AppDatabase();
    // پرسنل صرفاً تستی مرحلهٔ ۴ برای اسکرین‌شات (در اپ seed نمی‌شود).
    final weekSchedule = {
      for (var wd = 0; wd < 6; wd++) wd: [const Shift(start: '09:00', end: '17:00')],
    };
    db.addEmployee(Employee(id: 'e1', fullName: 'سارا رضایی', phone: '09120000001', title: 'کارشناس فروش', schedule: weekSchedule));
    db.addEmployee(Employee(id: 'e2', fullName: 'محمد احمدی', phone: '09120000002', title: 'تکنسین فنی', schedule: weekSchedule));
    db.addEmployee(Employee(id: 'e3', fullName: 'نگار کریمی', phone: '09120000003', title: 'پشتیبانی', schedule: weekSchedule));
    final customers = LocalCustomerRepository(db);
    final services = LocalServiceRepository(db);
    final employees = LocalEmployeeRepository(db);
    final settings = LocalSettingsRepository(db);
    final businessSettings = UnavailableBusinessSettingsRepository();
    final activity = LocalActivityRepository(db);

    final boundaryKey = GlobalKey();

    Future<void> pumpApp(Size size) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      await tester.pumpWidget(
        RepaintBoundary(
          key: boundaryKey,
          child: MultiProvider(
            providers: [
              Provider<SupabaseRepository?>.value(value: null),
              Provider<SupabaseAuthRepository?>.value(value: null),
              ChangeNotifierProvider<AppDatabase>.value(value: db),
              ChangeNotifierProvider(create: (_) => BusinessSuiteProvider()),
              ChangeNotifierProxyProvider2<
                BusinessSuiteProvider,
                AppDatabase,
                DashboardProvider
              >(
                create: (context) => DashboardProvider(
                  context.read<BusinessSuiteProvider>(),
                  context.read<AppDatabase>(),
                ),
                update: (context, business, database, previous) =>
                    previous ?? DashboardProvider(business, database),
              ),
              Provider<CustomerRepository>.value(value: customers),
              Provider<ServiceRepository>.value(value: services),
              Provider<EmployeeRepository>.value(value: employees),
              Provider<SmsRepository>.value(value: LocalSmsRepository(db)),
              Provider<SettingsRepository>.value(value: settings),
              Provider<BusinessSettingsRepository>.value(
                value: businessSettings,
              ),
              Provider<ActivityRepository>.value(value: activity),
              ChangeNotifierProvider(
                create: (_) => SettingsProvider(settings, db),
              ),
              ChangeNotifierProvider(
                create: (_) => BusinessSettingsProvider(businessSettings),
              ),
              ChangeNotifierProvider(
                create: (_) => CustomersProvider(customers, db),
              ),
              ChangeNotifierProvider(
                create: (_) => EmployeesProvider(employees),
              ),
              ChangeNotifierProvider(
                create: (_) => ActivityProvider(activity, db),
              ),
            ],
            child: const DataDateApp(),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 800));
      await tester.pump(const Duration(milliseconds: 800));
    }

    Future<void> capture(String name) async {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 800)),
      );
      await tester.pump(const Duration(milliseconds: 1200));
      await tester.pump(const Duration(milliseconds: 1200));
      await tester.pump(const Duration(milliseconds: 1200));
      final boundary =
          boundaryKey.currentContext!.findRenderObject()!
              as RenderRepaintBoundary;
      final bytes = await tester.runAsync(() async {
        final image = await boundary.toImage(pixelRatio: 2);
        return image.toByteData(format: ui.ImageByteFormat.png);
      });
      final file = File('ui-preview/$name.png');
      await tester.runAsync(() async {
        await file.parent.create(recursive: true);
        await file.writeAsBytes(bytes!.buffer.asUint8List());
      });
      // ignore: avoid_print
      print('captured $name (${bytes?.lengthInBytes} bytes)');
    }

    addTearDown(tester.view.resetPhysicalSize);
    await pumpApp(const Size(390, 844));

    final shell = find.byType(AppShell);
    expect(shell, findsOneWidget);
    final router = GoRouter.of(tester.element(shell));
    router.go('/dashboard');
    await capture('08-dashboard-new-mobile');

    // کشو با آیکون برند جدید
    await tester.tap(find.bySemanticsLabel('منو').first);
    await capture('80-drawer-mobile');
    await capture('80-drawer-mobile');
    await tester.tapAt(const Offset(360, 420));
    await tester.pump(const Duration(milliseconds: 400));

    tester.view.physicalSize = const Size(1280, 800);
    router.go('/dashboard');
    await capture('09-dashboard-new-desktop');

    // مرحلهٔ ۲: مشتریان و فاکتورها (موبایل، دادهٔ صرفاً تستی بالا)
    tester.view.physicalSize = const Size(390, 844);
    router.go('/business-customers');
    await capture('10-customers-mobile');
    router.go('/business-customers/c1');
    await capture('11-customer-profile-mobile');
    router.go('/invoices');
    await capture('12-invoices-mobile');
    router.go('/invoices/new?customerId=c1');
    await capture('13-invoice-form-mobile');

    // مرحلهٔ ۳: کالا و گردش انبار (موبایل، دادهٔ صرفاً تستی بالا)
    router.go('/inventory');
    await capture('14-products-mobile');
    router.go('/inventory?tab=movements');
    await capture('15-inventory-mobile');

    // مرحلهٔ ۴: پرسنل، تقویم حضور و حقوق (موبایل، دادهٔ صرفاً تستی بالا)
    router.go('/employees');
    await capture('16-personnel-mobile');
    router.go('/attendance');
    await capture('17-attendance-mobile');
    await tester.drag(find.byType(ListView).first, const Offset(0, -700));
    await capture('17b-attendance-calendar-mobile');
    router.go('/leave');
    await capture('79-leave-mobile');
    // کپچر دوم بعد از دیکد آیکون مرخصی
    await capture('79-leave-mobile');
    router.go('/payroll');
    await capture('18-payroll-mobile');
    // کپچر دوم بعد از دیکد آیکون حقوق
    await capture('18-payroll-mobile');

    // مرحلهٔ ۵: پروژه‌ها، چک‌ها و تقویم پیگیری روزانه (دادهٔ صرفاً تستی بالا)
    router.go('/projects');
    await capture('20-projects-mobile');
    router.go('/checks');
    await capture('21-checks-mobile');
    router.go('/follow-ups/calendar');
    await capture('22-followup-calendar-mobile');

    // تنظیمات: سوییچ QR حضور اینجاست؛ پیشخوان/حضور با گلس لیکوئید
    router.go('/settings');
    await capture('19-settings-mobile');

    // مرحلهٔ ۶: تنظیمات عمومی + تنظیمات فاکتور (تب چاپ)
    router.go('/settings');
    await capture('23-settings-mobile');
    router.go('/settings?tab=invoice');
    await capture('24-invoice-settings-mobile');
    router.go('/attendance');
    await capture('17-attendance-mobile');
    router.go('/dashboard');
    await capture('08-dashboard-new-mobile');
  });
}
