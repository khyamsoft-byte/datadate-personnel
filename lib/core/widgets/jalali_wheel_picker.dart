import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import '../../app/theme/app_palette.dart';
import '../utils/fa_num.dart';
import '../utils/jalali.dart';

const _lime = Color(0xFFBFE35C);
TextStyle _vazir(double s, Color c, {FontWeight weight = FontWeight.w500, double? height}) => TextStyle(fontFamily: 'Vazirmatn', fontSize: s, color: c, fontWeight: weight, height: height);
TextStyle _lalezar(double s, Color c) => TextStyle(fontFamily: 'Lalezar', fontSize: s, color: c);

/// انتخابگر چرخی تاریخ شمسی مشخصات فاکتور.
///
/// سه ستون روز (راست) / ماه (وسط، با نام ماه) / سال (چپ) با اسکرول
/// بالا و پایین و نشستن نرم فنری؛ روی ردیف وسط یک حباب شفاف
/// گلس لیکوئید قرار می‌گیرد و عدد وسط کمی زوم می‌شود.
class JalaliWheelPicker extends StatefulWidget {
  const JalaliWheelPicker({
    super.key,
    required this.initial,
    required this.onChanged,
    this.yearRange = 10,
  });

  final JalaliDate initial;
  final ValueChanged<JalaliDate> onChanged;

  /// چند سال قبل و بعد از سال اولیه در چرخ سال دیده شود.
  final int yearRange;

  @override
  State<JalaliWheelPicker> createState() => _JalaliWheelPickerState();
}

class _JalaliWheelPickerState extends State<JalaliWheelPicker> {
  static const double _itemExtent = 48;
  static const double _height = 216;

  late int _day;
  late int _month;
  late int _year;
  late final int _firstYear;

  late final FixedExtentScrollController _dayCtrl;
  late final FixedExtentScrollController _monthCtrl;
  late final FixedExtentScrollController _yearCtrl;

  /// موقعیت کسری هر چرخ برای زوم و محوشدگی نرم اعداد نزدیک وسط.
  double _dayPos = 0;
  double _monthPos = 0;
  double _yearPos = 0;

  int get _monthLength => JalaliDate(_year, _month, 1).monthLength;
  int get _yearCount => widget.yearRange * 2 + 1;

  @override
  void initState() {
    super.initState();
    _day = widget.initial.day;
    _month = widget.initial.month;
    _year = widget.initial.year;
    _firstYear = _year - widget.yearRange;
    _dayCtrl = FixedExtentScrollController(initialItem: _day - 1);
    _monthCtrl = FixedExtentScrollController(initialItem: _month - 1);
    _yearCtrl = FixedExtentScrollController(
      initialItem: _year - _firstYear,
    );
    _dayPos = (_day - 1).toDouble();
    _monthPos = (_month - 1).toDouble();
    _yearPos = (_year - _firstYear).toDouble();
    _dayCtrl.addListener(() => _track(_dayCtrl, (v) => _dayPos = v));
    _monthCtrl.addListener(() => _track(_monthCtrl, (v) => _monthPos = v));
    _yearCtrl.addListener(() => _track(_yearCtrl, (v) => _yearPos = v));
  }

  void _track(FixedExtentScrollController ctrl, ValueChanged<double> set) {
    if (!ctrl.hasClients) return;
    final pos = ctrl.offset / _itemExtent;
    setState(() => set(pos));
  }

  @override
  void dispose() {
    _dayCtrl.dispose();
    _monthCtrl.dispose();
    _yearCtrl.dispose();
    super.dispose();
  }

  void _emit() {
    if (_day > _monthLength) {
      _day = _monthLength;
      // روز از طول ماه رد شده؛ چرخ روز با فنر نرم به آخرین روز برمی‌گردد.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _dayCtrl.hasClients) {
          _dayCtrl.animateToItem(
            _day - 1,
            duration: const Duration(milliseconds: 420),
            curve: Curves.easeOutBack,
          );
        }
      });
    }
    widget.onChanged(JalaliDate(_year, _month, _day));
  }

  void _tapItem(FixedExtentScrollController ctrl, int index) {
    HapticFeedback.selectionClick();
    ctrl.animateToItem(
      index,
      duration: const Duration(milliseconds: 460),
      curve: Curves.easeOutBack,
    );
  }

  Widget _wheel({
    required FixedExtentScrollController controller,
    required int count,
    required double position,
    required String Function(int index) label,
    required ValueChanged<int> onSelected,
    double fontSize = 17,
  }) {
    final pal = context.pal;
    return ListWheelScrollView.useDelegate(
      controller: controller,
      itemExtent: _itemExtent,
      diameterRatio: 1.7,
      perspective: 0.0028,
      squeeze: 0.92,
      physics: const FixedExtentScrollPhysics(),
      onSelectedItemChanged: (index) {
        HapticFeedback.selectionClick();
        onSelected(index);
      },
      childDelegate: ListWheelChildBuilderDelegate(
        childCount: count,
        builder: (context, index) {
          final distance = (position - index).abs();
          // زوم ملایم عدد وسط و کوچک و کم‌رنگ‌شدن تدریجی بقیه.
          final zoom = 1.28 - math.min(distance, 2.2) * 0.13;
          final opacity = (1 - math.min(distance, 2.6) * 0.30).clamp(
            0.18,
            1.0,
          );
          final centered = distance < 0.5;
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => _tapItem(controller, index),
            child: Center(
              child: Transform.scale(
                scale: zoom,
                child: Opacity(
                  opacity: opacity,
                  child: Text(
                    label(index),
                    maxLines: 1,
                    style: _vazir(
                      fontSize,
                      centered ? pal.textPrimary : pal.textSecondary,
                      weight: centered ? FontWeight.w800 : FontWeight.w500,
                      height: 1.1,
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            for (final title in const ['روز', 'ماه', 'سال'])
              Expanded(
                flex: title == 'ماه' ? 3 : 2,
                child: Center(
                  child: Text(
                    title,
                    style: _vazir(
                      11.5,
                      pal.textMuted,
                      weight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 4),
        SizedBox(
          height: _height,
          child: RepaintBoundary(child: Stack(
            alignment: Alignment.center,
            children: [
              // حباب شفاف گلس لیکوئید روی ردیف وسط؛ اعداد روی آن شفاف می‌مانند.
              IgnorePointer(
                child: Container(
                  height: 56,
                  margin: const EdgeInsets.symmetric(horizontal: 2),
                  child: GlassContainer(
                    useOwnLayer: true,
                    quality: GlassQuality.premium,
                    shape: const LiquidRoundedSuperellipse(borderRadius: 28),
                    color: _lime.withValues(alpha: 0.10),
                    settings: LiquidGlassSettings(
                      glassColor: _lime.withValues(alpha: 0.08),
                      blur: 1.6,
                      saturation: 1.25,
                    ),
                    child: Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(28),
                        color: _lime.withValues(alpha: 0.06),
                        border: Border.all(
                          color: _lime.withValues(alpha: 0.45),
                          width: 0.9,
                        ),
                      ),
                      child: Stack(
                        children: [
                          Positioned(
                            top: 4,
                            right: 28,
                            left: 28,
                            child: Container(
                              height: 8,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(999),
                                gradient: LinearGradient(
                                  colors: [
                                    Colors.white.withValues(alpha: 0),
                                    Colors.white.withValues(alpha: 0.55),
                                    Colors.white.withValues(alpha: 0),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              // محوشدگی لبه‌های بالا و پایین چرخ‌ها.
              Positioned.fill(
                child: Row(
                  children: [
                    Expanded(
                      flex: 2,
                      child: _wheel(
                        controller: _dayCtrl,
                        count: _monthLength,
                        position: _dayPos,
                        label: (i) => FaNum.ofInt(i + 1),
                        onSelected: (i) {
                          _day = i + 1;
                          _emit();
                        },
                      ),
                    ),
                    Expanded(
                      flex: 3,
                      child: _wheel(
                        controller: _monthCtrl,
                        count: 12,
                        position: _monthPos,
                        fontSize: 16,
                        label: (i) => JalaliDate.monthNames[i],
                        onSelected: (i) {
                          _month = i + 1;
                          setState(() {});
                          _emit();
                        },
                      ),
                    ),
                    Expanded(
                      flex: 2,
                      child: _wheel(
                        controller: _yearCtrl,
                        count: _yearCount,
                        position: _yearPos,
                        label: (i) => FaNum.convert('${_firstYear + i}'),
                        onSelected: (i) {
                          _year = _firstYear + i;
                          setState(() {});
                          _emit();
                        },
                      ),
                    ),
                  ],
                ),
              ),
              // گرادیان محوکننده بالا و پایین برای حس چرخ واقعی.
              Positioned(
                top: 0,
                right: 0,
                left: 0,
                height: 52,
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          pal.surface,
                          pal.surface.withValues(alpha: 0),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                bottom: 0,
                right: 0,
                left: 0,
                height: 52,
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.bottomCenter,
                        end: Alignment.topCenter,
                        colors: [
                          pal.surface,
                          pal.surface.withValues(alpha: 0),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          )),
        ),
      ],
    );
  }
}

/// دیالوگ انتخاب تاریخ شمسی با چرخ گلس لیکوئید.
Future<JalaliDate?> showJalaliWheelPicker(
  BuildContext context, {
  required JalaliDate initial,
  required String title,
  JalaliDate? minDate,
  JalaliDate? maxDate,
}) {
  JalaliDate clamp(JalaliDate d) =>
      minDate != null && d.isBefore(minDate) ? minDate : (maxDate != null && d.isAfter(maxDate) ? maxDate : d);
  var selected = clamp(initial);
  final span = [
    if (minDate != null) (selected.year - minDate.year).abs(),
    if (maxDate != null) (maxDate.year - selected.year).abs(),
    10,
  ].reduce((a, b) => a > b ? a : b);
  return showDialog<JalaliDate>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setLocal) => AlertDialog(
        title: Text(title, style: _lalezar(18, ctx.pal.textPrimary)),
        content: SizedBox(
          width: 320,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              JalaliWheelPicker(
                initial: selected,
                yearRange: span,
                onChanged: (date) => setLocal(() => selected = clamp(date)),
              ),
              const SizedBox(height: 6),
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 260),
                transitionBuilder: (child, animation) => FadeTransition(
                  opacity: animation,
                  child: ScaleTransition(
                    scale: Tween<double>(begin: 0.92, end: 1).animate(
                      CurvedAnimation(
                        parent: animation,
                        curve: Curves.easeOutBack,
                      ),
                    ),
                    child: child,
                  ),
                ),
                child: Text(
                  selected.long,
                  key: ValueKey(selected.long),
                  style: _vazir(
                    14,
                    ctx.pal.textPrimary,
                    weight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text('لغو', style: _vazir(13, ctx.pal.textSecondary)),
          ),
          FilledButton(onPressed: () => Navigator.pop(ctx, selected), child: const Text('تأیید')),
        ],
      ),
    ),
  );
}
