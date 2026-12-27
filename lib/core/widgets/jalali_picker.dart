import 'package:flutter/material.dart';

import '../../app/theme/app_palette.dart';
import '../../app/theme/app_tokens.dart';
import '../utils/formatters.dart';
import '../utils/jalali.dart';
import 'feedback.dart';
import 'jalali_wheel_picker.dart';

/// انتخابگر تاریخ شمسی با چرخ گلس لیکوئید روز/ماه/سال
/// (بدون دراپ‌داون و بدون نمایش تاریخ میلادی).
Future<JalaliDate?> showJalaliDatePicker(
  BuildContext context, {
  JalaliDate? initial,
  JalaliDate? minDate,
  JalaliDate? maxDate,
  String title = 'انتخاب تاریخ',
}) {
  return showJalaliWheelPicker(
    context,
    initial: initial ?? JalaliDate.today(),
    title: title,
    minDate: minDate,
    maxDate: maxDate,
  );
}

/// همان چرخ جلالی برای جاهایی که خروجی DateTime لازم است.
Future<DateTime?> showJalaliDateTimePicker(
  BuildContext context, {
  DateTime? initial,
  DateTime? first,
  DateTime? last,
  String title = 'انتخاب تاریخ',
}) async {
  final picked = await showJalaliDatePicker(
    context,
    initial: initial == null ? null : JalaliDate.fromDateTime(initial),
    minDate: first == null ? null : JalaliDate.fromDateTime(first),
    maxDate: last == null ? null : JalaliDate.fromDateTime(last),
    title: title,
  );
  return picked?.toDateTime();
}

/// انتخاب ساعت از خانه‌های زمانی موجود.
Future<TimeOfDayLite?> showTimePickerSheet(
  BuildContext context, {
  TimeOfDayLite? initial,
  List<TimeOfDayLite>? slots,
  String title = 'انتخاب ساعت',
}) {
  final options = slots ??
      [
        for (var hour = 8; hour < 21; hour++)
          for (var minute in const [0, 15, 30, 45]) TimeOfDayLite(hour, minute),
      ];
  return showAppSheet<TimeOfDayLite>(
    context,
    title: title,
    useRootNavigator: true,
    bottomOffset: MediaQuery.sizeOf(context).width < 900 ? 112 : 0,
    child: Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final slot in options)
          GestureDetector(
            onTap: () => Navigator.of(context).pop(slot),
            child: Container(
              width: 78,
              padding: const EdgeInsets.symmetric(vertical: 12),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: initial != null && initial.hour == slot.hour && initial.minute == slot.minute
                    ? context.pal.primary
                    : context.pal.surfaceAlt,
                borderRadius: BorderRadius.circular(AppRadius.sm),
                border: Border.all(color: context.pal.border),
              ),
              child: Text(
                Fmt.time(slot.hour, slot.minute),
                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: context.pal.textPrimary),
              ),
            ),
          ),
      ],
    ),
  );
}

/// ساختار سبک برای ساعت.
class TimeOfDayLite {
  const TimeOfDayLite(this.hour, this.minute);

  final int hour;
  final int minute;

  factory TimeOfDayLite.fromDate(DateTime date) => TimeOfDayLite(date.hour, date.minute);
}
