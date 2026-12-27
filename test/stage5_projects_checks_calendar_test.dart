import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:datetime/core/responsive/app_shell.dart';
import 'package:datetime/features/business/business_models.dart';
import 'package:datetime/features/business/business_provider.dart';
import 'package:datetime/features/business/follow_up_calendar_page.dart';

BizProject _project() => BizProject(
  id: 'p1',
  name: 'بازسازی فروشگاه',
  customerName: 'آقای رضایی',
  materials: const [
    ProjectMaterial(
      id: 'm1',
      name: 'مصالح',
      qty: 10,
      unit: 'عدد',
      unitCost: 1000000,
      supplier: 'تأمین‌کننده',
      wastePercent: 10,
    ),
  ],
  staffCosts: const [
    ProjectStaffCost(
      id: 's1',
      staffId: 'e1',
      staffName: 'سارا',
      hours: 10,
      rate: 200000,
      commission: 500000,
    ),
  ],
  expenses: const [ProjectExpense(id: 'x1', title: 'حمل', amount: 1000000)],
);

Invoice _invoice({required num total, DateTime? due, String? projectId}) =>
    Invoice(
      id: 'inv-$total-$projectId',
      number: '101',
      customerName: 'آقای رضایی',
      customerId: 'c1',
      projectId: projectId,
      dueAt: due,
      items: [InvoiceItem(id: 'i1', name: 'خدمت', qty: 1, unitPrice: total)],
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('stage5 projects profit', () {
    test('profit = income - materials - personnel - other, margin %', () {
      final project = _project();
      // مواد: ۱۰×۱م + ۱۰٪ ضایعات = ۱۱م؛ پرسنل: ۱۰×۲۰۰هزار + ۵۰۰هزار = ۲٫۵م
      expect(project.materialsCost, 11000000);
      expect(project.personnelCost, 2500000);
      expect(project.otherCost, 1000000);
      final finance = ProjectFinance(
        project: project,
        income: 29000000,
        collected: 0,
      );
      expect(finance.profit, 14500000);
      expect(finance.marginPercent, closeTo(50, 0.001));
    });

    test('provider totals, ranking and CSV report', () async {
      SharedPreferences.setMockInitialValues({});
      final provider = BusinessSuiteProvider();
      provider.projects = [_project()];
      provider.invoices = [_invoice(total: 29000000, projectId: 'p1')];
      expect(provider.totalProjectsIncome, 29000000);
      expect(provider.totalProjectsMaterialsCost, 11000000);
      expect(provider.totalProjectsPersonnelCost, 2500000);
      expect(provider.totalProjectsProfit, 14500000);
      expect(provider.projectProfitRanking.single.profit, 14500000);
      final csv = provider.csvProjectsReport();
      expect(csv, contains('بازسازی فروشگاه'));
      expect(csv, contains('14500000'));
      expect(csv, contains('جمع کل'));
    });
  });

  group('stage5 checks', () {
    BizCheck check(DateTime due, {CheckStatus status = CheckStatus.pending}) =>
        BizCheck(
          id: 'ch-${due.day}-$status',
          direction: CheckDirection.received,
          amount: 1000000,
          dueAt: due,
          status: status,
          projectId: 'p1',
          photoDataUrl: 'data:image/png;base64,AA==',
          note: 'یادداشت',
        );

    test('due today is not overdue; yesterday is', () {
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      expect(check(today).isOverdue, isFalse);
      expect(check(today).daysUntilDue, 0);
      expect(check(today.subtract(const Duration(days: 1))).isOverdue, isTrue);
      expect(
        check(
          today.subtract(const Duration(days: 1)),
          status: CheckStatus.collected,
        ).isOverdue,
        isFalse,
      );
      expect(check(today.add(const Duration(days: 2))).isDueWithin(3), isTrue);
      expect(check(today.add(const Duration(days: 5))).isDueWithin(3), isFalse);
    });

    test('json roundtrip keeps project, photo and note', () {
      final restored = BizCheck.fromJson(
        check(DateTime(2026, 12, 30)).toJson(),
      );
      expect(restored.projectId, 'p1');
      expect(restored.photoDataUrl, isNotNull);
      expect(restored.note, 'یادداشت');
    });

    test('provider overdue/upcoming totals', () async {
      SharedPreferences.setMockInitialValues({});
      final provider = BusinessSuiteProvider();
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      provider.checks = [
        check(today.subtract(const Duration(days: 2))),
        check(today.add(const Duration(days: 2))),
        check(today.add(const Duration(days: 30))),
      ];
      provider.checkReminderDays = 3;
      expect(provider.overdueChecks.length, 1);
      expect(provider.upcomingChecks.length, 2);
      expect(provider.upcomingChecksTotal, 2000000);
      expect(provider.checksDueWithin(7).length, 1);
    });
  });

  group('stage5 follow-up calendar', () {
    test('context add opens follow-up form from calendar too', () {
      expect(
        contextAddAction('/follow-ups/calendar').route,
        '/follow-ups/calendar?add=1',
      );
      expect(contextAddAction('/projects').route, '/projects?add=1');
      expect(contextAddAction('/checks').route, '/checks?add=1');
    });

    testWidgets('calendar shows month summary and today agenda', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      final provider = BusinessSuiteProvider();
      await tester.runAsync(() => provider.load());
      final now = DateTime.now();
      provider.loaded = true;
      provider.followUps = [
        CustomerFollowUp(
          id: 'f1',
          customerName: 'آقای رضایی',
          scheduledAt: DateTime(now.year, now.month, now.day, 10),
          note: 'پیگیری پرداخت فاکتور',
        ),
        CustomerFollowUp(
          id: 'f2',
          customerName: 'خانم محمدی',
          scheduledAt: now.subtract(const Duration(days: 2)),
          status: FollowUpStatus.successful,
        ),
      ];
      provider.invoices = [
        _invoice(total: 4500000, due: DateTime(now.year, now.month, now.day)),
      ];
      provider.checks = [
        BizCheck(
          id: 'ch1',
          direction: CheckDirection.received,
          amount: 15000000,
          dueAt: DateTime(now.year, now.month, now.day),
          customerName: 'آقای کریمی',
        ),
      ];

      tester.view.physicalSize = const Size(390, 1700);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final router = GoRouter(
        routes: [
          GoRoute(
            path: '/',
            builder: (_, _) => const Directionality(
              textDirection: TextDirection.rtl,
              child: FollowUpCalendarPage(),
            ),
          ),
        ],
      );
      await tester.pumpWidget(
        ChangeNotifierProvider<BusinessSuiteProvider>.value(
          value: provider,
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pump(const Duration(milliseconds: 900));

      expect(find.textContaining('پیگیری روزانه'), findsWidgets);
      expect(find.textContaining('خلاصه'), findsWidgets);
      expect(find.text('امروز'), findsWidgets);
      expect(find.textContaining('تماس با آقای رضایی'), findsOneWidget);
      expect(find.textContaining('سررسید فاکتور'), findsWidgets);
      expect(find.textContaining('چک دریافتی آقای کریمی'), findsOneWidget);
      // راهنمای نقطه‌های رنگی
      expect(find.text('سررسید فاکتور'), findsWidgets);
      expect(find.text('گذشته'), findsWidgets);
      expect(find.text('چک'), findsWidgets);
    });
  });
}
