import 'package:flutter/foundation.dart';

import '../../../../core/utils/jalali.dart';
import '../../../../data/local/app_database.dart';
import '../../../../data/models/employee.dart';
import '../../../../data/models/employee_schedule.dart';
import '../../../business/business_models.dart';
import '../../../business/business_provider.dart';

/// بازهٔ زمانی فیلتر شاخص‌های پیشخوان (تقویم شمسی).
enum DashboardPeriod {
  today('امروز'),
  week('هفته جاری'),
  month('ماه جاری'),
  year('سال جاری');

  const DashboardPeriod(this.label);
  final String label;

  /// بازهٔ [شروع، پایان) به تاریخ میلادی معادل بازهٔ شمسی جاری.
  ({DateTime start, DateTime end}) range([DateTime? now]) {
    final today = JalaliDate.fromDateTime(now ?? DateTime.now());
    final JalaliDate start;
    final JalaliDate end;
    switch (this) {
      case DashboardPeriod.today:
        start = today;
        end = today.addDays(1);
      case DashboardPeriod.week:
        // هفتهٔ شمسی از شنبه شروع می‌شود (weekday: ۰=شنبه).
        start = today.addDays(-today.weekday);
        end = start.addDays(7);
      case DashboardPeriod.month:
        start = JalaliDate(today.year, today.month, 1);
        end = start.addMonths(1);
      case DashboardPeriod.year:
        start = JalaliDate(today.year, 1, 1);
        end = JalaliDate(today.year + 1, 1, 1);
    }
    return (start: start.toDateTime(), end: end.toDateTime());
  }

  bool contains(DateTime value, [DateTime? now]) {
    final r = range(now);
    return !value.isBefore(r.start) && value.isBefore(r.end);
  }
}

/// وضعیت حضور یک نفر در نوار «پرسنل حاضر امروز».
enum PresenceState { present, onLeave }

class PresenceItem {
  const PresenceItem({required this.name, required this.state});
  final String name;
  final PresenceState state;

  String get initial =>
      name.trim().isEmpty ? '؟' : String.fromCharCode(name.trim().runes.first);
  String get firstName => name.trim().split(RegExp(r'\s+')).first;
}

/// یک روز از نمودار فروش هفته.
class WeekDaySales {
  const WeekDaySales({
    required this.date,
    required this.total,
    required this.isToday,
  });
  final DateTime date;
  final num total;
  final bool isToday;

  String get dayLetter =>
      JalaliDate.weekdayShortNames[JalaliDate.fromDateTime(date).weekday];
}

/// وضعیت پیشخوان؛ همهٔ اعداد از دادهٔ واقعی
/// [BusinessSuiteProvider] و [AppDatabase] محاسبه می‌شوند.
/// دادهٔ خالی یعنی صفر و حالت خالی طراحی‌شده — هیچ عدد نمونه‌ای نیست.
class DashboardProvider extends ChangeNotifier {
  DashboardProvider(this._business, this._db) {
    _business.addListener(_forward);
    _db.addListener(_forward);
  }

  final BusinessSuiteProvider _business;
  final AppDatabase _db;

  DashboardPeriod _period = DashboardPeriod.today;
  DashboardPeriod get period => _period;

  void setPeriod(DashboardPeriod value) {
    if (_period == value) return;
    _period = value;
    notifyListeners();
  }

  void _forward() => notifyListeners();

  @override
  void dispose() {
    _business.removeListener(_forward);
    _db.removeListener(_forward);
    super.dispose();
  }

  bool get loaded => _business.loaded;
  bool get loadError => _business.loadError;
  Future<void> retry() => _business.load();

  // ------------------------------------------------------------ فروش و فاکتور
  List<Invoice> get _periodInvoices =>
      _business.invoices.where((i) => _period.contains(i.issuedAt)).toList();

  /// فروش بازهٔ انتخاب‌شده = جمع مبلغ نهایی فاکتورهای صادرشده در بازه.
  num get periodSales =>
      _periodInvoices.fold<num>(0, (sum, i) => sum + i.grandTotal);

  int get periodInvoiceCount => _periodInvoices.length;

  /// دریافتی بازه = جمع پرداخت‌های ثبت‌شده با تاریخ داخل بازه.
  num get periodCollected => _business.invoices.fold<num>(
    0,
    (sum, i) =>
        sum +
        i.payments
            .where((p) => _period.contains(p.date))
            .fold<num>(0, (s, p) => s + p.amount),
  );

  /// ماندهٔ فاکتورهای صادرشده در بازه.
  num get periodRemaining =>
      _periodInvoices.fold<num>(0, (sum, i) => sum + i.remaining);

  /// فروش امروز (مستقل از فیلتر، برای برچسب هیرو وقتی بازه «امروز» است).
  num get todaySales => _business.invoices
      .where((i) => DashboardPeriod.today.contains(i.issuedAt))
      .fold<num>(0, (sum, i) => sum + i.grandTotal);

  /// تعداد فاکتورهای صادرشدهٔ امروز (برای زبانهٔ خلاصهٔ هیرو).
  int get todayInvoiceCount => _business.invoices
      .where((i) => DashboardPeriod.today.contains(i.issuedAt))
      .length;

  /// فاکتورهای باز (پرداخت‌نشده یا نیمه‌پرداخت)، جدیدترین اول.
  List<Invoice> get openInvoices {
    final list =
        _business.invoices
            .where(
              (i) =>
                  i.effectiveStatus == InvoiceStatus.unpaid ||
                  i.effectiveStatus == InvoiceStatus.partial,
            )
            .toList()
          ..sort((a, b) => b.issuedAt.compareTo(a.issuedAt));
    return list;
  }

  int get openInvoiceCount => openInvoices.length;

  /// فاکتورهای سررسیدگذشته و جمع ماندهٔ آن‌ها.
  List<Invoice> get overdueInvoices =>
      _business.invoices.where((i) => i.isOverdue).toList()..sort(
        (a, b) => (a.dueAt ?? a.issuedAt).compareTo(b.dueAt ?? b.issuedAt),
      );

  num get overdueRemaining =>
      overdueInvoices.fold<num>(0, (sum, i) => sum + i.remaining);

  /// توزیع وضعیت پرداخت فاکتورهای بازه (برای نوارهای وضعیت).
  ({int paid, int partial, int unpaid}) get paymentStatusCounts {
    var paid = 0, partial = 0, unpaid = 0;
    for (final invoice in _periodInvoices) {
      switch (invoice.effectiveStatus) {
        case InvoiceStatus.paid:
          paid++;
        case InvoiceStatus.partial:
          partial++;
        case InvoiceStatus.unpaid:
          unpaid++;
        case InvoiceStatus.draft:
          break;
      }
    }
    return (paid: paid, partial: partial, unpaid: unpaid);
  }

  /// فروش ۷ روز اخیر (امروز آخرین ستون).
  List<WeekDaySales> get weekSales {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    return [
      for (var offset = 6; offset >= 0; offset--)
        () {
          final day = today.subtract(Duration(days: offset));
          final total = _business.invoices
              .where(
                (i) =>
                    i.issuedAt.year == day.year &&
                    i.issuedAt.month == day.month &&
                    i.issuedAt.day == day.day,
              )
              .fold<num>(0, (sum, i) => sum + i.grandTotal);
          return WeekDaySales(date: day, total: total, isToday: offset == 0);
        }(),
    ];
  }

  num get weekSalesTotal => weekSales.fold<num>(0, (sum, d) => sum + d.total);

  // ------------------------------------------------------------ پرسنل و حضور
  List<Employee> get employees => _db.employees;
  int get totalEmployees => employees.length;

  /// شناسهٔ پرسنل حاضر امروز از روی ورودهای ثبت‌شده.
  Set<String> get _presentIds =>
      _business.todayEntries.map((e) => e.employeeId).toSet();

  int get presentCount {
    final ids = _presentIds;
    final matched = employees.where((e) => ids.contains(e.id)).length;
    // اگر ورود برای فردی خارج از فهرست پرسنل ثبت شده باشد هم شمرده می‌شود.
    return matched > 0 || employees.isNotEmpty ? matched : ids.length;
  }

  /// شناسهٔ پرسنل در مرخصی امروز (درخواست تأییدشده یا وضعیت «در مرخصی»).
  Set<String> get _leaveIds {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final ids = <String>{
      for (final request in _business.requests)
        if (request.kind == RequestKind.leave &&
            request.status == RequestStatus.approved &&
            request.date.year == today.year &&
            request.date.month == today.month &&
            request.date.day == today.day)
          request.employeeId,
      for (final leave in _db.employeeLeaves)
        if (leave.status == EmployeeLeaveStatus.approved &&
            !leave.startAt.isAfter(today.add(const Duration(days: 1))) &&
            leave.endAt.isAfter(today))
          leave.employeeId,
      for (final employee in employees)
        if (employee.employmentStatus == EmployeeStatus.onLeave) employee.id,
    };
    return ids;
  }

  /// نوار حضور: حاضرها اول (سبز)، بعد مرخصی‌ها (خاکستری).
  List<PresenceItem> get presence {
    final presentIds = _presentIds;
    final leaveIds = _leaveIds;
    final items = <PresenceItem>[];
    final seen = <String>{};
    for (final employee in employees) {
      if (presentIds.contains(employee.id)) {
        items.add(
          PresenceItem(name: employee.fullName, state: PresenceState.present),
        );
        seen.add(employee.id);
      }
    }
    // ورودهایی که به پرسنل فهرست وصل نیستند، با نام ثبت‌شده در ورود نمایش داده می‌شوند.
    for (final entry in _business.todayEntries) {
      if (!seen.contains(entry.employeeId) &&
          !employees.any((e) => e.id == entry.employeeId)) {
        items.add(
          PresenceItem(name: entry.employeeName, state: PresenceState.present),
        );
        seen.add(entry.employeeId);
      }
    }
    for (final employee in employees) {
      if (leaveIds.contains(employee.id) && !presentIds.contains(employee.id)) {
        items.add(
          PresenceItem(name: employee.fullName, state: PresenceState.onLeave),
        );
      }
    }
    return items;
  }

  // ------------------------------------------------------------ چک و پیگیری
  List<BizCheck> get upcomingChecks => _business.upcomingChecks;
  num get upcomingChecksTotal => _business.upcomingChecksTotal;
  num get overdueChecksTotal => _business.overdueChecksTotal;
  int get overdueChecksCount => _business.overdueChecks.length;
  List<CustomerFollowUp> get upcomingFollowUps => _business.upcomingFollowUps;
  List<CustomerFollowUp> get latestFollowUps =>
      _business.latestFollowUps.take(3).toList();

  String get accountName => _db.currentAccessAccount.name;
  SubscriptionPlan get plan => _business.plan;
  bool get isTrialActive => _business.isTrialActive;
  int get trialDaysLeft => _business.trialDaysLeft;
}
