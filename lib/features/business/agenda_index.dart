import '../../core/utils/jalali.dart';
import 'business_models.dart';

/// برنامهٔ یک روز: پیگیری‌ها + سررسید فاکتورها + چک‌ها.
class AgendaDay {
  const AgendaDay({
    required this.followUps,
    required this.invoices,
    required this.checks,
  });

  static const empty = AgendaDay(followUps: [], invoices: [], checks: []);

  final List<CustomerFollowUp> followUps;
  final List<Invoice> invoices;
  final List<BizCheck> checks;

  bool get isEmpty => followUps.isEmpty && invoices.isEmpty && checks.isEmpty;

  bool get hasOpenFollowUp => followUps.any((f) => f.status.isOpen);
}

/// ایندکس روزانهٔ Agenda؛ یک بار روی همهٔ رکوردها ساخته می‌شود تا
/// سلول‌های تقویم و خلاصهٔ ماه هر کدام دوباره همهٔ فهرست‌ها را
/// فیلتر نکنند. ترتیب رکوردها دقیقاً مثل فیلتر مستقیم قبلی است:
/// پیگیری‌ها بر اساس ساعت، فاکتورها و چک‌ها به ترتیب فهرست ورودی.
class AgendaIndex {
  AgendaIndex._(this._byDay);

  factory AgendaIndex.build({
    required List<CustomerFollowUp> followUps,
    required List<Invoice> invoicesWithDueBalance,
    required List<BizCheck> checks,
  }) {
    final followUpsByDay = <int, List<CustomerFollowUp>>{};
    for (final followUp in followUps) {
      final key = JalaliDate.fromDateTime(followUp.scheduledAt).toJdn();
      (followUpsByDay[key] ??= []).add(followUp);
    }
    for (final dayFollowUps in followUpsByDay.values) {
      dayFollowUps.sort((a, b) => a.scheduledAt.compareTo(b.scheduledAt));
    }

    final invoicesByDay = <int, List<Invoice>>{};
    for (final invoice in invoicesWithDueBalance) {
      final dueAt = invoice.dueAt;
      if (dueAt == null) continue;
      final key = JalaliDate.fromDateTime(dueAt).toJdn();
      (invoicesByDay[key] ??= []).add(invoice);
    }

    final checksByDay = <int, List<BizCheck>>{};
    for (final check in checks) {
      if (check.status != CheckStatus.pending) continue;
      final key = JalaliDate.fromDateTime(check.dueAt).toJdn();
      (checksByDay[key] ??= []).add(check);
    }

    final keys = <int>{
      ...followUpsByDay.keys,
      ...invoicesByDay.keys,
      ...checksByDay.keys,
    };
    return AgendaIndex._({
      for (final key in keys)
        key: AgendaDay(
          followUps: List<CustomerFollowUp>.unmodifiable(
            followUpsByDay[key] ?? const [],
          ),
          invoices: List<Invoice>.unmodifiable(invoicesByDay[key] ?? const []),
          checks: List<BizCheck>.unmodifiable(checksByDay[key] ?? const []),
        ),
    });
  }

  final Map<int, AgendaDay> _byDay;

  AgendaDay agendaFor(JalaliDate day) => _byDay[day.toJdn()] ?? AgendaDay.empty;

  /// شمارش‌های خلاصهٔ ماه و امروز در یک عبور روی روزهای ایندکس،
  /// نه با فیلتر دوبارهٔ همهٔ رکوردها در هر بازسازی.
  ({
    int monthFollowUps,
    int monthInvoiceDues,
    int todayFollowUps,
    int overdueInvoices,
    int successfulThisMonth,
  })
  summary({required JalaliDate visibleMonth, required JalaliDate today}) {
    var monthFollowUps = 0;
    var monthInvoiceDues = 0;
    var todayFollowUps = 0;
    var overdueInvoices = 0;
    var successfulThisMonth = 0;
    final todayJdn = today.toJdn();
    for (final entry in _byDay.entries) {
      final day = JalaliDate.fromJdn(entry.key);
      final agenda = entry.value;
      if (entry.key == todayJdn) todayFollowUps = agenda.followUps.length;
      if (entry.key < todayJdn) overdueInvoices += agenda.invoices.length;
      if (day.year == visibleMonth.year && day.month == visibleMonth.month) {
        monthFollowUps += agenda.followUps.length;
        monthInvoiceDues += agenda.invoices.length;
        successfulThisMonth += agenda.followUps
            .where((f) => f.status == FollowUpStatus.successful)
            .length;
      }
    }
    return (
      monthFollowUps: monthFollowUps,
      monthInvoiceDues: monthInvoiceDues,
      todayFollowUps: todayFollowUps,
      overdueInvoices: overdueInvoices,
      successfulThisMonth: successfulThisMonth,
    );
  }
}
