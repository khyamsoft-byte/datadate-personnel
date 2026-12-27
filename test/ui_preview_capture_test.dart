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
import 'package:datetime/data/mock/app_database.dart';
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
    SharedPreferences.setMockInitialValues({'onboarding_seen': true});
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('plugins.it_nomads.com/flutter_secure_storage'),
      (call) async => null,
    );
    await tester.runAsync(_loadFonts);

    final db = AppDatabase();
    final customers = MockCustomerRepository(db);
    final services = MockServiceRepository(db);
    final employees = MockEmployeeRepository(db);
    final settings = MockSettingsRepository(db);
    final businessSettings = UnavailableBusinessSettingsRepository();
    final activity = MockActivityRepository(db);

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
              ChangeNotifierProxyProvider2<BusinessSuiteProvider, AppDatabase,
                  DashboardProvider>(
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
              Provider<SmsRepository>.value(value: MockSmsRepository(db)),
              Provider<SettingsRepository>.value(value: settings),
              Provider<BusinessSettingsRepository>.value(
                  value: businessSettings),
              Provider<ActivityRepository>.value(value: activity),
              ChangeNotifierProvider(
                  create: (_) => SettingsProvider(settings, db)),
              ChangeNotifierProvider(
                  create: (_) => BusinessSettingsProvider(businessSettings)),
              ChangeNotifierProvider(
                  create: (_) => CustomersProvider(customers, db)),
              ChangeNotifierProvider(
                  create: (_) => EmployeesProvider(employees)),
              ChangeNotifierProvider(
                  create: (_) => ActivityProvider(activity, db)),
            ],
            child: const DateTimeApp(),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 800));
      await tester.pump(const Duration(milliseconds: 800));
    }

    Future<void> capture(String name) async {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 800)));
      await tester.pump(const Duration(milliseconds: 1200));
      await tester.pump(const Duration(milliseconds: 1200));
      await tester.pump(const Duration(milliseconds: 1200));
      final boundary =
          boundaryKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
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

    tester.view.physicalSize = const Size(1280, 800);
    router.go('/dashboard');
    await capture('09-dashboard-new-desktop');
  });
}
