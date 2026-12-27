import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/utils/fa_num.dart';
import '../../../../core/utils/formatters.dart';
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

/// فشار چک‌های یک روز از هفتهٔ جاری شمسی (شنبه تا جمعه).
class WeekDayCheckPressure {
  const WeekDayCheckPressure({
    required this.weekday,
    required this.date,
    required this.count,
    required this.total,
    required this.intensity,
    required this.isToday,
  });

  /// ۰ = شنبه … ۶ = جمعه.
  final int weekday;
  final DateTime date;
  final int count;
  final num total;

  /// شدت فشار ۰ تا ۱؛ ترکیب مبلغ و تعداد نسبت به پرفشارترین روز هفته.
  final double intensity;
  final bool isToday;

  String get weekdayName => JalaliDate.weekdayNames[weekday];
}

/// نوع اعلان واقعی پیشخوان.
enum DashboardNotificationKind { check, invoice, leave, license, followUp }

/// یک اعلان ساخته‌شده از دادهٔ واقعی کسب‌وکار؛ دادهٔ نمونه ندارد.
class DashboardNotification {
  const DashboardNotification({
    required this.id,
    required this.kind,
    required this.title,
    required this.message,
    required this.route,
    required this.date,
    required this.isRead,
    required this.isUrgent,
  });

  final String id;
  final DashboardNotificationKind kind;
  final String title;
  final String message;
  final String route;
  final DateTime date;
  final bool isRead;
  final bool isUrgent;
}

/// وضعیت پیشخوان؛ همهٔ اعداد از دادهٔ واقعی
/// [BusinessSuiteProvider] و [AppDatabase] محاسبه می‌شوند.
/// دادهٔ خالی یعنی صفر و حالت خالی طراحی‌شده — هیچ عدد نمونه‌ای نیست.
class DashboardProvider extends ChangeNotifier {
  DashboardProvider(this._business, this._db) {
    _business.addListener(_forward);
    _db.addListener(_forward);
    _loadReadNotifications();
  }

  static const _readNotificationsKey = 'dashboard_read_notifications';
  Set<String> _readNotificationIds = {};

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
  /// فشار چک‌های در انتظار در هر روز هفتهٔ جاری شمسی، از دادهٔ واقعی.
  List<WeekDayCheckPressure> get weekCheckPressure {
    final range = DashboardPeriod.week.range();
    final counts = List<int>.filled(7, 0);
    final totals = List<num>.filled(7, 0);
    for (final check in _business.checks) {
      if (check.status != CheckStatus.pending) continue;
      final due = DateTime(
        check.dueAt.year,
        check.dueAt.month,
        check.dueAt.day,
      );
      if (due.isBefore(range.start) || !due.isBefore(range.end)) continue;
      final weekday = JalaliDate.fromDateTime(due).weekday;
      counts[weekday]++;
      totals[weekday] += check.amount;
    }
    final maxTotal = totals.fold<num>(0, (m, t) => t > m ? t : m);
    final maxCount = counts.fold<int>(0, (m, c) => c > m ? c : m);
    final todayWeekday = JalaliDate.today().weekday;
    return [
      for (var weekday = 0; weekday < 7; weekday++)
        WeekDayCheckPressure(
          weekday: weekday,
          date: range.start.add(Duration(days: weekday)),
          count: counts[weekday],
          total: totals[weekday],
          intensity: maxTotal <= 0
              ? 0
              : (0.72 * (totals[weekday] / maxTotal) +
                        0.28 * (maxCount == 0 ? 0 : counts[weekday] / maxCount))
                    .clamp(0, 1)
                    .toDouble(),
          isToday: weekday == todayWeekday,
        ),
    ];
  }

  List<BizCheck> get upcomingChecks => _business.upcomingChecks;
  num get upcomingChecksTotal => _business.upcomingChecksTotal;
  num get overdueChecksTotal => _business.overdueChecksTotal;
  int get overdueChecksCount => _business.overdueChecks.length;
  List<CustomerFollowUp> get upcomingFollowUps => _business.upcomingFollowUps;
  List<CustomerFollowUp> get latestFollowUps =>
      _business.latestFollowUps.take(3).toList();

  // ------------------------------------------------------------ اعلان‌ها
  /// اعلان‌های واقعی: چک و فاکتور سررسید، مرخصی در انتظار،
  /// پایان/تمدید لایسنس و پیگیری‌های نزدیک یا گذشته.
  List<DashboardNotification> get notifications {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final items = <DashboardNotification>[];

    DashboardNotification item({
      required String id,
      required DashboardNotificationKind kind,
      required String title,
      required String message,
      required String route,
      required DateTime date,
      bool urgent = false,
    }) => DashboardNotification(
      id: id,
      kind: kind,
      title: title,
      message: message,
      route: route,
      date: date,
      isRead: _readNotificationIds.contains(id),
      isUrgent: urgent,
    );

    for (final check in _business.checks) {
      if (check.status != CheckStatus.pending ||
          check.daysUntilDue > _business.checkReminderDays) {
        continue;
      }
      final overdue = check.isOverdue;
      final when = JalaliDate.fromDateTime(check.dueAt).relativeLabel();
      final who = check.customerName.trim().isEmpty
          ? 'بدون نام'
          : check.customerName.trim();
      items.add(
        item(
          id: 'check:${check.id}:${check.dueAt.toIso8601String()}',
          kind: DashboardNotificationKind.check,
          title: overdue ? 'چک سررسیدگذشته' : 'سررسید نزدیک چک',
          message: '$who · ${Fmt.compactMoney(check.amount)} · سررسید $when',
          route: '/checks',
          date: check.dueAt,
          urgent: overdue,
        ),
      );
    }

    for (final invoice in _business.invoices) {
      final due = invoice.dueAt;
      if (due == null ||
          invoice.remaining <= 0 ||
          invoice.status == InvoiceStatus.draft) {
        continue;
      }
      final dueDay = DateTime(due.year, due.month, due.day);
      final days = dueDay.difference(today).inDays;
      if (days > 3) continue;
      final overdue = invoice.isOverdue;
      final who = invoice.customerName.trim().isEmpty
          ? 'مشتری بدون نام'
          : invoice.customerName.trim();
      items.add(
        item(
          id: 'invoice:${invoice.id}:${due.toIso8601String()}',
          kind: DashboardNotificationKind.invoice,
          title: overdue ? 'فاکتور سررسیدگذشته' : 'سررسید نزدیک فاکتور',
          message:
              '$who · فاکتور ${FaNum.convert(invoice.number)} · مانده ${Fmt.compactMoney(invoice.remaining)} · ${JalaliDate.fromDateTime(due).relativeLabel()}',
          route: '/invoices/${invoice.id}/edit',
          date: due,
          urgent: overdue,
        ),
      );
    }

    for (final request in _business.requests) {
      if (request.kind != RequestKind.leave ||
          request.status != RequestStatus.pending) {
        continue;
      }
      items.add(
        item(
          id: 'leave:${request.id}:${request.createdAt.toIso8601String()}',
          kind: DashboardNotificationKind.leave,
          title: 'درخواست مرخصی در انتظار',
          message:
              '${request.employeeName} · مرخصی ${request.leaveType.label} · ${JalaliDate.fromDateTime(request.date).long}',
          route: '/attendance',
          date: request.date,
          urgent: !request.date.isAfter(today),
        ),
      );
    }

    final license = _business.annualLicense;
    if (license.isExpired) {
      items.add(
        item(
          id: 'license:expired:${license.expiresAt!.toIso8601String()}',
          kind: DashboardNotificationKind.license,
          title: 'لایسنس سالانه تمام شده',
          message: 'برای ادامهٔ استفاده، لایسنس را تمدید کنید.',
          route: '/subscription',
          date: license.expiresAt!,
          urgent: true,
        ),
      );
    } else if (license.renewalDue) {
      items.add(
        item(
          id: 'license:renewal:${license.expiresAt!.toIso8601String()}',
          kind: DashboardNotificationKind.license,
          title: 'تمدید لایسنس نزدیک است',
          message:
              '${FaNum.ofInt(license.daysLeft)} روز تا پایان لایسنس سالانه مانده است.',
          route: '/subscription',
          date: license.expiresAt!,
        ),
      );
    }

    final followUpLimit = today.add(const Duration(days: 2));
    for (final followUp in _business.followUps) {
      if (!followUp.status.isOpen ||
          !followUp.scheduledAt.isBefore(followUpLimit)) {
        continue;
      }
      final overdue = followUp.scheduledAt.isBefore(today);
      items.add(
        item(
          id: 'follow-up:${followUp.id}:${followUp.scheduledAt.toIso8601String()}',
          kind: DashboardNotificationKind.followUp,
          title: overdue ? 'پیگیری انجام‌نشده' : 'پیگیری نزدیک',
          message:
              '${followUp.customerName} · ${JalaliDate.fromDateTime(followUp.scheduledAt).relativeLabel()} ساعت ${Fmt.clock(followUp.scheduledAt)}',
          route: '/follow-ups',
          date: followUp.scheduledAt,
          urgent: overdue,
        ),
      );
    }

    items.sort((a, b) {
      if (a.isRead != b.isRead) return a.isRead ? 1 : -1;
      if (a.isUrgent != b.isUrgent) return a.isUrgent ? -1 : 1;
      return a.date.compareTo(b.date);
    });
    return items;
  }

  int get unreadNotificationCount =>
      notifications.where((n) => !n.isRead).length;

  Future<void> _loadReadNotifications() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _readNotificationIds =
          (prefs.getStringList(_readNotificationsKey) ?? const []).toSet();
      notifyListeners();
    } catch (_) {
      // خوانده‌شدن اعلان نباید مانع بازشدن پیشخوان شود.
    }
  }

  Future<void> markNotificationRead(String id) async {
    if (!_readNotificationIds.add(id)) return;
    notifyListeners();
    await _persistReadNotifications();
  }

  Future<void> markAllNotificationsRead() async {
    final before = _readNotificationIds.length;
    _readNotificationIds.addAll(notifications.map((n) => n.id));
    if (_readNotificationIds.length == before) return;
    notifyListeners();
    await _persistReadNotifications();
  }

  Future<void> _persistReadNotifications() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      // فقط شناسه‌های اعلان‌های فعلی نگه داشته می‌شوند تا حافظه بی‌نهایت رشد نکند.
      final current = notifications.map((n) => n.id).toSet();
      _readNotificationIds = _readNotificationIds.intersection(current);
      await prefs.setStringList(
        _readNotificationsKey,
        _readNotificationIds.toList(),
      );
    } catch (_) {}
  }

  String get accountName => _db.currentAccessAccount.name;
  SubscriptionPlan get plan => _business.plan;
  bool get isTrialActive => _business.isTrialActive;
  int get trialDaysLeft => _business.trialDaysLeft;
}
