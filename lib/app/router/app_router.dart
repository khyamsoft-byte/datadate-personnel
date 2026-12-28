import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme/app_palette.dart';
import '../../data/local/app_database.dart';
import '../../core/responsive/app_shell.dart';
import '../../core/widgets/app_buttons.dart';
import '../../core/widgets/badges.dart';
import '../../features/activity_logs/presentation/pages/activity_logs_page.dart';
import '../../features/dashboard/presentation/pages/dashboard_page.dart';
import '../../features/employees/presentation/pages/employee_form_page.dart';
import '../../features/employees/presentation/pages/employee_finance_page.dart';
import '../../features/employees/presentation/pages/employee_wallet_page.dart';
import '../../features/employees/presentation/pages/employee_analytics_page.dart';
import '../../features/employees/presentation/pages/employee_attendance_page.dart';
import '../../features/employees/presentation/pages/employee_leave_requests_page.dart';
import '../../features/employees/presentation/pages/employee_notices_page.dart';
import '../../features/employees/presentation/pages/employee_profile_page.dart';
import '../../features/employees/presentation/pages/employee_schedule_page.dart';
import '../../features/employees/presentation/pages/employees_page.dart';
import '../../features/search/presentation/pages/global_search_page.dart';
import '../../data/repositories/global_search_repository.dart';
import '../../features/settings/presentation/pages/advanced_settings_page.dart';
import '../../features/settings/presentation/pages/appearance_settings_page.dart';
import '../../features/settings/presentation/pages/business_settings_page.dart';
import '../../features/settings/presentation/pages/location_settings_page.dart';
import '../../features/settings/presentation/pages/notifications_page.dart';
import '../../features/settings/presentation/pages/permissions_page.dart';
import '../../features/settings/presentation/pages/settings_page.dart';

import '../../features/business/ai_assistant_page.dart' deferred as ai_page;
import '../../features/business/attendance_hub_page.dart';
import '../../features/business/backup_page.dart' deferred as backup_page;
import '../../features/business/business_profile_page.dart';
import '../../features/business/business_reports_page.dart' deferred as reports_page;
import '../../features/business/checks_page.dart';
import '../../features/business/follow_up_calendar_page.dart';
import '../../features/business/follow_ups_page.dart';
import '../../features/business/customers_page.dart' as biz;
import '../../features/business/inventory_page.dart';
import '../../features/business/leave_page.dart';
import '../../features/business/invoice_form_page.dart';
import '../../features/business/invoice_history_page.dart';
import '../../features/business/invoices_page.dart';
import '../../features/business/import_page.dart' deferred as import_page;
import '../../features/business/global_search_page.dart' as biz_search;
import '../../features/business/payroll_hub_page.dart';
import '../../features/business/pdf_template_settings_page.dart' deferred as pdf_page;
import '../../features/business/projects_page.dart';
import '../../features/business/quotations_page.dart';
import '../../features/business/shifts_page.dart';
import '../../features/business/subscription_page.dart';
import '../../features/cloud/auth_page.dart';
import '../../features/cloud/cloud_settings_page.dart';
import '../../features/cloud/license_page.dart' as lic;
import '../../features/notifications/push_notifications_page.dart';
import '../../features/onboarding/help_center_page.dart';

final GlobalKey<NavigatorState> _rootNavigatorKey = GlobalKey<NavigatorState>(
  debugLabel: 'root',
);

CustomTransitionPage<void> _softPage(Widget child) =>
    CustomTransitionPage<void>(
      child: child,
      transitionDuration: const Duration(milliseconds: 380),
      reverseTransitionDuration: const Duration(milliseconds: 300),
      transitionsBuilder: (context, animation, secondary, child) {
        final curved = CurvedAnimation(
          parent: animation,
          curve: Curves.easeOutCubic,
          reverseCurve: Curves.easeInCubic,
        );
        return FadeTransition(
          opacity: curved,
          child: SlideTransition(
            position: Tween(
              begin: const Offset(-0.035, 0.012),
              end: Offset.zero,
            ).animate(curved),
            child: ScaleTransition(
              scale: Tween(begin: 0.985, end: 1.0).animate(curved),
              child: child,
            ),
          ),
        );
      },
    );

/// مسیرهای برنامه؛ ناوبری مستقل از منطق کسب‌وکار.
GoRouter buildRouter(AppDatabase database) {
  return GoRouter(
    navigatorKey: _rootNavigatorKey,
    initialLocation: '/dashboard',
    refreshListenable: database,
    redirect: (context, state) =>
        database.canOpenRoute(state.uri.path) ? null : '/access-denied',
    routes: [
      ShellRoute(
        builder: (context, state, child) =>
            AppShell(location: state.uri.path, child: child),
        routes: [
          GoRoute(
            path: '/dashboard',
            pageBuilder: (context, state) => _softPage(const DashboardPage()),
          ),
          GoRoute(
            path: '/my-wallet',
            builder: (context, state) {
              final employeeId = database.currentAccessAccount.employeeId;
              return employeeId == null
                  ? const Scaffold(
                      body: Center(child: Text('حساب پرسنلی فعال نیست.')),
                    )
                  : EmployeeWalletPage(employeeId: employeeId);
            },
          ),
          GoRoute(
            path: '/search',
            pageBuilder: (c, st) =>
                _softPage(const biz_search.BizGlobalSearchPage()),
          ),
          GoRoute(
            path: '/import',
            pageBuilder: (c, st) => _softPage(_DeferredPage(load: import_page.loadLibrary, builder: () => import_page.ExcelImportPage())),
          ),
          GoRoute(
            path: '/search/result',
            builder: (context, state) {
              final result = state.extra;
              return result is GlobalSearchResult
                  ? GlobalSearchResultDetailsPage(result: result)
                  : const GlobalSearchPage();
            },
          ),
          GoRoute(
            path: '/employees',
            pageBuilder: (context, state) => _softPage(const EmployeesPage()),
            routes: [
              GoRoute(
                path: 'new',
                builder: (context, state) => const EmployeeFormPage(),
              ),
              GoRoute(
                path: ':id',
                builder: (context, state) => EmployeeProfilePage(
                  employeeId: state.pathParameters['id']!,
                ),
                routes: [
                  GoRoute(
                    path: 'edit',
                    builder: (context, state) => EmployeeFormPage(
                      employeeId: state.pathParameters['id'],
                    ),
                  ),
                  GoRoute(
                    path: 'finance',
                    builder: (context, state) => EmployeeFinancePage(
                      employeeId: state.pathParameters['id']!,
                    ),
                  ),
                  GoRoute(
                    path: 'wallet',
                    builder: (context, state) => EmployeeWalletPage(
                      employeeId: state.pathParameters['id']!,
                    ),
                  ),
                  GoRoute(
                    path: 'schedule',
                    builder: (context, state) => EmployeeSchedulePage(
                      employeeId: state.pathParameters['id']!,
                    ),
                  ),
                  GoRoute(
                    path: 'analytics',
                    builder: (context, state) => EmployeeAnalyticsPage(
                      employeeId: state.pathParameters['id']!,
                    ),
                  ),
                  GoRoute(
                    path: 'attendance',
                    builder: (context, state) => EmployeeAttendancePage(
                      employeeId: state.pathParameters['id']!,
                    ),
                  ),
                  GoRoute(
                    path: 'leaves',
                    builder: (context, state) => EmployeeLeaveRequestsPage(
                      employeeId: state.pathParameters['id']!,
                    ),
                  ),
                  GoRoute(
                    path: 'notices',
                    builder: (context, state) => EmployeeNoticesPage(
                      employeeId: state.pathParameters['id']!,
                    ),
                  ),
                ],
              ),
            ],
          ),
          GoRoute(
            path: '/reports',
            pageBuilder: (c, st) => _softPage(_DeferredPage(load: reports_page.loadLibrary, builder: () => reports_page.BusinessReportsPage())),
          ),
          GoRoute(
            path: '/activity',
            pageBuilder: (context, state) =>
                _softPage(const ActivityLogsPage()),
          ),
          GoRoute(
            path: '/invoices',
            pageBuilder: (c, st) => _softPage(const InvoicesPage()),
            routes: [
              GoRoute(
                path: 'new',
                builder: (c, st) => InvoiceFormPage(
                  initialCustomerId: st.uri.queryParameters['customerId'],
                ),
              ),
              GoRoute(
                path: ':id/edit',
                builder: (c, st) =>
                    InvoiceFormPage(invoiceId: st.pathParameters['id']),
              ),
            ],
          ),
          GoRoute(
            path: '/invoice-history',
            pageBuilder: (c, st) => _softPage(const InvoiceHistoryPage()),
          ),
          GoRoute(
            path: '/business-profile',
            pageBuilder: (c, st) => _softPage(const BusinessProfilePage()),
          ),
          GoRoute(
            path: '/business-customers',
            pageBuilder: (c, st) => _softPage(
              biz.CustomersPage(autoAdd: st.uri.queryParameters['add'] == '1'),
            ),
            routes: [
              GoRoute(
                path: ':id',
                builder: (c, st) => biz.CustomerDetailPage(
                  customerId: st.pathParameters['id']!,
                ),
              ),
            ],
          ),
          GoRoute(
            path: '/attendance',
            pageBuilder: (c, st) => _softPage(const AttendanceHubPage()),
          ),
          GoRoute(
            path: '/leave',
            pageBuilder: (c, st) => _softPage(const LeavePage()),
          ),
          GoRoute(
            path: '/shifts',
            pageBuilder: (c, st) => _softPage(const ShiftsPage()),
          ),
          GoRoute(
            path: '/payroll',
            pageBuilder: (c, st) => _softPage(const PayrollHubPage()),
          ),
          GoRoute(
            path: '/ai',
            pageBuilder: (c, st) => _softPage(_DeferredPage(load: ai_page.loadLibrary, builder: () => ai_page.AiAssistantPage())),
          ),
          GoRoute(
            path: '/subscription',
            pageBuilder: (c, st) => _softPage(const SubscriptionPage()),
          ),
          GoRoute(
            path: '/business-reports',
            pageBuilder: (c, st) => _softPage(_DeferredPage(load: reports_page.loadLibrary, builder: () => reports_page.BusinessReportsPage())),
          ),
          GoRoute(
            path: '/pdf-templates',
            pageBuilder: (c, st) => _softPage(_DeferredPage(load: pdf_page.loadLibrary, builder: () => pdf_page.PdfTemplateSettingsPage())),
          ),
          GoRoute(
            path: '/push-notifications',
            pageBuilder: (c, st) => _softPage(const PushNotificationsPage()),
          ),
          GoRoute(
            path: '/backup',
            pageBuilder: (c, st) => _softPage(_DeferredPage(load: backup_page.loadLibrary, builder: () => backup_page.BackupPage())),
          ),
          GoRoute(
            path: '/projects',
            pageBuilder: (c, st) => _softPage(
              ProjectsPage(autoAdd: st.uri.queryParameters['add'] == '1'),
            ),
            routes: [
              GoRoute(
                path: ':id',
                builder: (c, st) =>
                    ProjectDetailPage(projectId: st.pathParameters['id']!),
              ),
            ],
          ),
          GoRoute(
            path: '/checks',
            pageBuilder: (c, st) => _softPage(
              ChecksPage(autoAdd: st.uri.queryParameters['add'] == '1'),
            ),
          ),
          GoRoute(
            path: '/follow-ups',
            pageBuilder: (c, st) => _softPage(
              FollowUpsPage(autoAdd: st.uri.queryParameters['add'] == '1'),
            ),
            routes: [
              GoRoute(
                path: 'calendar',
                pageBuilder: (c, st) => _softPage(
                  FollowUpCalendarPage(
                    autoAdd: st.uri.queryParameters['add'] == '1',
                  ),
                ),
              ),
            ],
          ),
          GoRoute(
            path: '/quotations',
            pageBuilder: (c, st) => _softPage(
              QuotationsPage(autoAdd: st.uri.queryParameters['add'] == '1'),
            ),
          ),
          GoRoute(
            path: '/inventory',
            pageBuilder: (c, st) => _softPage(
              InventoryPage(
                initialTab: st.uri.queryParameters['tab'] == 'movements'
                    ? 1
                    : 0,
                autoAdd: st.uri.queryParameters['add'],
              ),
            ),
          ),
          GoRoute(
            path: '/products',
            pageBuilder: (c, st) => _softPage(
              InventoryPage(autoAdd: st.uri.queryParameters['add']),
            ),
          ),
          GoRoute(
            path: '/cloud-settings',
            pageBuilder: (c, st) => _softPage(const CloudSettingsPage()),
          ),
          GoRoute(
            path: '/license',
            pageBuilder: (c, st) => _softPage(const lic.LicensePage()),
          ),
          GoRoute(
            path: '/auth',
            pageBuilder: (c, st) => _softPage(const AuthPage()),
          ),
          GoRoute(
            path: '/help',
            pageBuilder: (c, st) => _softPage(const HelpCenterPage()),
          ),
          GoRoute(
            path: '/settings',
            pageBuilder: (context, state) => _softPage(
              SettingsPage(
                key: ValueKey(state.uri.queryParameters['tab']),
                initialTab: state.uri.queryParameters['tab'],
              ),
            ),
            routes: [
              GoRoute(
                path: 'business',
                builder: (context, state) => const BusinessSettingsPage(),
              ),
              GoRoute(
                path: 'hours',
                builder: (context, state) => const AdvancedSettingsPage(),
              ),
              GoRoute(
                path: 'location',
                builder: (context, state) => const LocationSettingsPage(),
              ),
              GoRoute(
                path: 'appearance',
                builder: (context, state) => const AppearanceSettingsPage(),
              ),
              GoRoute(
                path: 'permissions',
                builder: (context, state) => const PermissionsPage(),
              ),
              GoRoute(
                path: 'notifications',
                builder: (context, state) => const NotificationsPage(),
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: '/access-denied',
        builder: (context, state) => Scaffold(
          backgroundColor: context.pal.background,
          body: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    HugeIcon(
                      icon: HugeIcons.strokeRoundedLock,
                      size: 58,
                      color: context.pal.primaryBright,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'دسترسی به این بخش مجاز نیست',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: context.pal.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'نقش فعال شما اجازه مشاهده یا انجام این عملیات را ندارد. اگر به این بخش نیاز دارید، از مدیر کسب‌وکار بخواهید دسترسی نقش شما را بررسی کند.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12,
                        color: context.pal.textMuted,
                      ),
                    ),
                    const SizedBox(height: 18),
                    DropdownButtonFormField<String>(
                      value: database.currentAccessAccount.id,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'حساب کاربری',
                      ),
                      items: database.accessAccounts
                          .map(
                            (account) => DropdownMenuItem(
                              value: account.id,
                              child: Text(account.name),
                            ),
                          )
                          .toList(),
                      onChanged: (id) {
                        if (id != null) {
                          database.switchLocalAccount(id);
                          context.go('/dashboard');
                        }
                      },
                    ),
                    const SizedBox(height: 12),
                    SolidButton(
                      label: 'بازگشت به پیشخوان',
                      icon: HugeIcons.strokeRoundedDashboardSquare01,
                      gradient: true,
                      onPressed: () => context.go('/dashboard'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    ],
    errorBuilder: (context, state) => Scaffold(
      backgroundColor: context.pal.background,
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              IconTile(
                icon: HugeIcons.strokeRoundedSearch01,
                color: context.pal.primaryBright,
                size: 66,
                radius: 22,
              ),
              const SizedBox(height: 18),
              Text(
                'صفحه مورد نظر یافت نشد',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: context.pal.textPrimary,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'آدرس «${state.uri.path}» در سامانه وجود ندارد.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: context.pal.textMuted),
              ),
              const SizedBox(height: 20),
              SolidButton(
                label: 'بازگشت به پیشخوان',
                icon: HugeIcons.strokeRoundedDashboardSquare01,
                gradient: true,
                onPressed: () => context.go('/dashboard'),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// صفحهٔ سنگین را فقط هنگام ورود لود می‌کند (deferred import) تا از
/// باندل اولیه و زمان بوت پیشخوان کم شود.
class _DeferredPage extends StatefulWidget {
  const _DeferredPage({required this.load, required this.builder});
  final Future<void> Function() load;
  final Widget Function() builder;
  @override
  State<_DeferredPage> createState() => _DeferredPageState();
}

class _DeferredPageState extends State<_DeferredPage> {
  late final Future<void> _future = widget.load();
  @override
  Widget build(BuildContext context) {
    return FutureBuilder<void>(
      future: _future,
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.done && !snap.hasError) {
          return widget.builder();
        }
        return Scaffold(
          backgroundColor: Colors.transparent,
          body: Center(
            child: snap.hasError
                ? const Text('بارگذاری این بخش ناموفق بود؛ دوباره تلاش کنید.')
                : const CircularProgressIndicator(),
          ),
        );
      },
    );
  }
}
