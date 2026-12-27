import 'dart:io';
import 'dart:ui' as ui;

import 'package:datetime/app/app.dart';
import 'package:datetime/core/responsive/app_shell.dart';
import 'package:datetime/data/local/app_database.dart';
import 'package:datetime/data/repositories/activity_repository.dart';
import 'package:datetime/data/repositories/appointment_repository.dart';
import 'package:datetime/data/repositories/business_settings_repository.dart';
import 'package:datetime/data/repositories/customer_repository.dart';
import 'package:datetime/data/repositories/dashboard_repository.dart';
import 'package:datetime/data/repositories/employee_repository.dart';
import 'package:datetime/data/repositories/service_repository.dart';
import 'package:datetime/data/repositories/settings_repository.dart';
import 'package:datetime/data/repositories/sms_repository.dart';
import 'package:datetime/data/repositories/supabase_repository.dart';
import 'package:datetime/features/activity_logs/presentation/providers/activity_provider.dart';
import 'package:datetime/features/appointments/presentation/providers/appointments_provider.dart';
import 'package:datetime/features/booking/presentation/providers/booking_provider.dart';
import 'package:datetime/features/business/business_provider.dart';
import 'package:datetime/features/calendar/presentation/providers/calendar_provider.dart';
import 'package:datetime/features/customers/presentation/providers/customers_provider.dart';
import 'package:datetime/features/dashboard/presentation/providers/dashboard_provider.dart';
import 'package:datetime/features/employees/presentation/providers/employees_provider.dart';
import 'package:datetime/features/reports/presentation/providers/reports_provider.dart';
import 'package:datetime/features/services/presentation/providers/services_provider.dart';
import 'package:datetime/features/settings/presentation/providers/business_settings_provider.dart';
import 'package:datetime/features/settings/presentation/providers/settings_provider.dart';
import 'package:datetime/features/sms/presentation/providers/sms_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/seeded_database.dart';

void main() {
  testWidgets(
    'nav backdrop has no container in calendar/personnel/attendance',
    (tester) async {
      await tester.runAsync(() async {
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
      });
      SharedPreferences.setMockInitialValues({'onboarding_seen': true});
      final db = seededTestDatabase();
      final appointments = LocalAppointmentRepository(db);
      final customers = LocalCustomerRepository(db);
      final services = LocalServiceRepository(db);
      final employees = LocalEmployeeRepository(db);
      final settings = LocalSettingsRepository(db);
      final businessSettings = UnavailableBusinessSettingsRepository();
      tester.view.physicalSize = const Size(780, 1688);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      final key = GlobalKey();
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<AppDatabase>.value(value: db),
            Provider<AppointmentRepository>.value(value: appointments),
            Provider<CustomerRepository>.value(value: customers),
            Provider<EmployeeRepository>.value(value: employees),
            Provider<ServiceRepository>.value(value: services),
            Provider<SupabaseRepository?>.value(value: null),
            Provider<BusinessSettingsRepository>.value(value: businessSettings),
            ChangeNotifierProvider(
              create: (_) => SettingsProvider(settings, db),
            ),
            ChangeNotifierProvider(
              create: (_) => BusinessSettingsProvider(businessSettings),
            ),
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
            ChangeNotifierProvider(
              create: (_) => AppointmentsProvider(appointments, db),
            ),
            ChangeNotifierProvider(
              create: (_) =>
                  CalendarProvider(appointments, employees, services, db),
            ),
            ChangeNotifierProvider(
              create: (_) => CustomersProvider(customers, db),
            ),
            ChangeNotifierProvider(
              create: (_) => ServicesProvider(services, db),
            ),
            ChangeNotifierProvider(
              create: (_) => EmployeesProvider(employees, db),
            ),
            ChangeNotifierProvider(
              create: (_) => SmsProvider(LocalSmsRepository(db), db),
            ),
            ChangeNotifierProvider(
              create: (_) => ReportsProvider(LocalDashboardRepository(db), db),
            ),
            ChangeNotifierProvider(
              create: (_) => ActivityProvider(LocalActivityRepository(db), db),
            ),
            ChangeNotifierProvider(
              create: (_) => BookingProvider(
                appointments,
                services,
                employees,
                customers,
                db,
              ),
            ),
          ],
          child: RepaintBoundary(key: key, child: const DataDateApp()),
        ),
      );
      for (var i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 400));
      }
      final router = GoRouter.of(tester.element(find.byType(AppShell)));
      for (final (route, file) in [
        ('/follow-ups/calendar', 'ui-preview/46-nav-calendar-mobile.png'),
        ('/employees', 'ui-preview/47-nav-personnel-mobile.png'),
        ('/attendance', 'ui-preview/48-nav-attendance-mobile.png'),
      ]) {
        router.go(route);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 700));
        expect(
          find.byKey(const ValueKey('nav-crystal-backdrop')),
          findsOneWidget,
        );
        final bubbleFinder = find.byKey(const ValueKey('nav-liquid-bubble'));
        if (bubbleFinder.evaluate().isNotEmpty) {
          expect(tester.getRect(bubbleFinder).height, 82, reason: route);
        }
        // فقط اسکفولد پوسته پس‌زمینه دارد؛ اسکفولد داخلی بخش شفاف است
        // تا پشت ناوبری هیچ کانتینر سفیدی نباشد.
        final scaffolds = tester
            .widgetList<Scaffold>(find.byType(Scaffold))
            .toList();
        final opaque = scaffolds
            .where((s) => s.backgroundColor != Colors.transparent)
            .toList();
        // دو اسکفولد پوسته (پس‌زمینه و صفحه) مات‌اند؛ داخلی باید شفاف باشد.
        expect(
          opaque.length,
          lessThanOrEqualTo(2),
          reason: '$route scaffolds=$scaffolds',
        );
        expect(
          scaffolds.last.backgroundColor,
          Colors.transparent,
          reason: route,
        );
        final boundary =
            key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        await tester.runAsync(() async {
          final image = await boundary.toImage(pixelRatio: 1);
          final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
          await File(file).writeAsBytes(bytes!.buffer.asUint8List());
        });
      }
    },
  );
}
