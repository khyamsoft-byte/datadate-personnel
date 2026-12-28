import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import 'core/services/supabase_service.dart';
import 'data/repositories/supabase_auth_repository.dart';
import 'data/repositories/supabase_repository.dart';

import 'app/app.dart';
import 'data/local/app_database.dart';
import 'data/repositories/activity_repository.dart';
import 'data/repositories/customer_repository.dart';
import 'data/repositories/supabase_customer_repository.dart';
import 'data/repositories/supabase_service_catalog_repository.dart';
import 'data/repositories/dashboard_repository.dart';
import 'data/repositories/employee_repository.dart';
import 'data/repositories/supabase_employee_repository.dart';
import 'data/repositories/service_repository.dart';
import 'data/repositories/settings_repository.dart';
import 'data/repositories/business_settings_repository.dart';
import 'data/repositories/supabase_settings_repository.dart';
import 'data/repositories/sms_repository.dart';
import 'features/activity_logs/presentation/providers/activity_provider.dart';
import 'features/customers/presentation/providers/customers_provider.dart';
import 'features/employees/presentation/providers/employees_provider.dart';
import 'features/settings/presentation/providers/settings_provider.dart';
import 'features/settings/presentation/providers/business_settings_provider.dart';
import 'features/business/business_provider.dart';
import 'features/dashboard/presentation/providers/dashboard_provider.dart';
import 'features/cloud/supabase_config_store.dart';

/// مقداردهی Supabase در پس‌زمینه، بعد از اولین فریم. نتیجه‌اش شروع
/// برنامه را نگه نمی‌دارد؛ اگر تنظیم نشده باشد یا خطا بدهد، حالت
/// آفلاین دیتادیت سر جایش می‌ماند.
Future<void> _initializeSupabaseInBackground() async {
  await SupabaseService.initialize();
  try {
    await SupabaseConfigStore.instance.initializeIfConfigured();
  } catch (_) {}
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Keep the fallback error UI safe even when the failure happens before
  // MaterialApp has installed Directionality. This prevents error-widget
  // failures from recursively producing more errors on Flutter Web.
  ErrorWidget.builder = (details) => Directionality(
    textDirection: TextDirection.rtl,
    child: ColoredBox(
      color: const Color(0xFF0A1227),
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            kDebugMode
                ? 'خطا در نمایش این بخش\\n${details.exceptionAsString()}'
                : 'خطایی در نمایش این بخش رخ داد.',
            textAlign: TextAlign.center,
            style: const TextStyle(color: Color(0xFFFF6B6B), fontSize: 14),
          ),
        ),
      ),
    ),
  );

  FlutterError.onError = (details) {
    FlutterError.dumpErrorToConsole(details);
    debugPrint('[DataDate][FlutterError] ${details.exceptionAsString()}');
    if (details.stack != null) {
      debugPrintStack(stackTrace: details.stack);
    }
  };

  // Supabase is opt-in and must not block the first frame: startup never
  // awaits it. Initialization starts unawaited after the first frame, and
  // the repositories below are built with the offline/local fallback, so
  // the app is fully usable even if Supabase is unconfigured or fails.
  WidgetsBinding.instance.addPostFrameCallback((_) {
    unawaited(_initializeSupabaseInBackground());
    // آیکون‌های سه‌بعدی پیشخوان بعد از فریم اول پیش‌بارگذاری می‌شوند
    // تا هنگام اسکرول با تأخیر ظاهر نشوند؛ شروع برنامه را نگه نمی‌دارد.
    for (final name in const [
      'dashboard',
      'invoice',
      'attendance',
      'personnel',
      'cheque',
      'leave',
      'payroll',
      'menu',
    ]) {
      AssetImage('assets/icons3d/$name.webp')
          .resolve(const ImageConfiguration())
          .addListener(ImageStreamListener((_, _) {}, onError: (_, _) {}));
    }
  });

  if (!kIsWeb) {
    try {
      await SystemChrome.setPreferredOrientations([
        DeviceOrientation.portraitUp,
        DeviceOrientation.landscapeRight,
      ]);
    } catch (error, stackTrace) {
      debugPrint('Could not set preferred orientations: $error');
      debugPrintStack(stackTrace: stackTrace);
    }
  }

  // All application data is seeded locally in memory. Startup does not wait
  // for browser storage, network access, or any remote service.
  final database = AppDatabase();

  final supabaseClient = SupabaseService.client;
  final SupabaseEmployeeTenantScope? tenantScope = supabaseClient == null
      ? null
      : SupabaseEmployeeTenantScope(supabaseClient);

  final CustomerRepository customerRepository = SupabaseService.client == null
      ? UnavailableCustomerRepository()
      : SupabaseCustomerRepository(
          SupabaseService.client!,
          SupabaseCustomerTenantScope(SupabaseService.client!),
        );
  final ServiceRepository serviceRepository = tenantScope == null
      ? LocalServiceRepository(database)
      : SupabaseServiceCatalogRepository(supabaseClient!, tenantScope);
  final EmployeeRepository employeeRepository = tenantScope == null
      ? UnavailableEmployeeRepository()
      : SupabaseEmployeeRepository(supabaseClient!, tenantScope);
  final smsRepository = LocalSmsRepository(database);
  final settingsRepository = LocalSettingsRepository(database);
  final BusinessSettingsRepository businessSettingsRepository =
      SupabaseService.client == null
      ? UnavailableBusinessSettingsRepository()
      : SupabaseSettingsRepository(SupabaseService.client!);
  final dashboardRepository = LocalDashboardRepository(database);
  final activityRepository = LocalActivityRepository(database);

  runApp(
    MultiProvider(
      providers: [
        Provider<SupabaseRepository?>.value(
          value: SupabaseService.client == null
              ? null
              : SupabaseRepository(SupabaseService.client!),
        ),
        Provider<SupabaseAuthRepository?>.value(
          value: SupabaseService.client == null
              ? null
              : SupabaseAuthRepository(SupabaseService.client!),
        ),
        ChangeNotifierProvider<AppDatabase>.value(value: database),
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
        Provider<CustomerRepository>.value(value: customerRepository),
        Provider<ServiceRepository>.value(value: serviceRepository),
        Provider<EmployeeRepository>.value(value: employeeRepository),
        Provider<SmsRepository>.value(value: smsRepository),
        Provider<SettingsRepository>.value(value: settingsRepository),
        Provider<BusinessSettingsRepository>.value(
          value: businessSettingsRepository,
        ),
        Provider<DashboardRepository>.value(value: dashboardRepository),
        Provider<ActivityRepository>.value(value: activityRepository),
        ChangeNotifierProvider(
          create: (_) => SettingsProvider(settingsRepository, database),
        ),
        ChangeNotifierProvider(
          create: (_) => BusinessSettingsProvider(businessSettingsRepository),
        ),
        ChangeNotifierProvider(
          create: (_) => CustomersProvider(customerRepository, database),
        ),
        ChangeNotifierProvider(
          create: (_) => EmployeesProvider(employeeRepository),
        ),
        ChangeNotifierProvider(
          create: (_) => ActivityProvider(activityRepository, database),
        ),
      ],
      child: const DataDateApp(),
    ),
  );
}
