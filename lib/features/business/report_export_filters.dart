import '../../core/utils/jalali.dart';

/// نوع خروجی‌های بخش گزارش‌ها.
enum ReportExportType {
  all('همه', 'all'),
  invoices('فاکتورها', 'invoices'),
  attendance('حضور و غیاب', 'attendance'),
  payroll('حقوق و پورسانت', 'payroll'),
  projects('پروژه‌ها و سود', 'projects'),
  inventory('کالا و انبارداری', 'inventory');

  const ReportExportType(this.label, this.fileSlug);

  final String label;
  final String fileSlug;
}

/// بازه زمانی خروجی گزارش‌ها.
///
/// تعریف‌ها:
/// - امروز: روز محلی جاری.
/// - این هفته: ۷ روز اخیر با احتساب امروز.
/// - این ماه: ماه شمسی جاری، از روز اول تا ابتدای ماه بعد.
/// - همه: بدون محدودیت زمانی.
enum ReportExportRange {
  today('امروز', 'today'),
  week('این هفته', 'last-7-days'),
  month('این ماه', 'jalali-month'),
  all('همه', 'all');

  const ReportExportRange(this.label, this.fileSuffix);

  final String label;
  final String fileSuffix;

  ReportExportDateRange resolve({DateTime? now}) {
    final current = now ?? DateTime.now();
    final todayStart = DateTime(current.year, current.month, current.day);
    return switch (this) {
      ReportExportRange.today => ReportExportDateRange(
        start: todayStart,
        endExclusive: todayStart.add(const Duration(days: 1)),
      ),
      ReportExportRange.week => ReportExportDateRange(
        start: todayStart.subtract(const Duration(days: 6)),
        endExclusive: todayStart.add(const Duration(days: 1)),
      ),
      ReportExportRange.month => _jalaliMonthRange(current),
      ReportExportRange.all => const ReportExportDateRange(),
    };
  }

  static ReportExportDateRange _jalaliMonthRange(DateTime now) {
    final jalali = JalaliDate.fromDateTime(now);
    final start = JalaliDate(jalali.year, jalali.month, 1);
    final end = start.addMonths(1);
    return ReportExportDateRange(
      start: start.toDateTime(),
      endExclusive: end.toDateTime(),
    );
  }
}

/// بازه نیم‌باز [start, endExclusive)؛ هر دو سر می‌توانند نامحدود باشند.
class ReportExportDateRange {
  const ReportExportDateRange({this.start, this.endExclusive});

  final DateTime? start;
  final DateTime? endExclusive;

  bool contains(DateTime date) {
    if (start != null && date.isBefore(start!)) return false;
    if (endExclusive != null && !date.isBefore(endExclusive!)) return false;
    return true;
  }
}
