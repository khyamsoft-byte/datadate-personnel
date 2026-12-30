import 'package:flutter/material.dart';

/// سیستم موشن مرکزی دیتادیت — فنری نرم آیفونی، فقط transform/opacity.
abstract final class AppMotion {
  static const fast = Duration(milliseconds: 220);
  static const normal = Duration(milliseconds: 380);
  static const slow = Duration(milliseconds: 560);
  static const spring = Curves.easeOutCubic;
  static const springIn = Curves.easeInCubic;
  static bool reduced(BuildContext c) => MediaQuery.disableAnimationsOf(c);
}

/// ورود پلکانی کارت‌ها و لیست‌ها.
class StaggeredEntrance extends StatelessWidget {
  const StaggeredEntrance({
    super.key,
    required this.index,
    required this.child,
  });
  final int index;
  final Widget child;
  @override
  Widget build(BuildContext context) {
    if (AppMotion.reduced(context)) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration:
          AppMotion.normal + Duration(milliseconds: (index.clamp(0, 10)) * 45),
      curve: AppMotion.spring,
      builder: (context, t, child) => t >= 1
          ? child!
          : Opacity(
              opacity: t.clamp(0, 1),
              child: Transform.translate(
                offset: Offset(0, 18 * (1 - t)),
                child: Transform.scale(scale: 0.97 + 0.03 * t, child: child),
              ),
            ),
      child: child,
    );
  }
}

/// بازخورد فشردن دکمه/کارت.
class PressScale extends StatefulWidget {
  const PressScale({super.key, required this.child, this.onTap});
  final Widget child;
  final VoidCallback? onTap;
  @override
  State<PressScale> createState() => _PressScaleState();
}

class _PressScaleState extends State<PressScale> {
  bool _down = false;
  @override
  Widget build(BuildContext context) {
    final reduced = AppMotion.reduced(context);
    return GestureDetector(
      onTap: widget.onTap,
      onTapDown: (_) => setState(() => _down = true),
      onTapUp: (_) => setState(() => _down = false),
      onTapCancel: () => setState(() => _down = false),
      child: AnimatedScale(
        scale: (_down && !reduced) ? 0.96 : 1,
        duration: AppMotion.fast,
        curve: AppMotion.spring,
        child: widget.child,
      ),
    );
  }
}

/// شمارنده افزایشی اعداد فارسی.
///
/// با [onceKey] انیمیشن از صفر فقط نخستین بار در نشست اپ اجرا می‌شود؛
/// برگشت به تب یا بازسازی صفحه مقدار نهایی را نشان می‌دهد. اگر مقدار
/// واقعاً عوض شود، فقط از مقدار قبلی تا مقدار تازه حرکت می‌کند.
class CounterUp extends StatefulWidget {
  const CounterUp({
    super.key,
    required this.value,
    required this.format,
    this.style,
    this.onceKey,
  });
  final double value;
  final String Function(double) format;
  final TextStyle? style;

  /// شناسهٔ پایدار همین شاخص؛ مثلاً `dashboard-sales-today`.
  final String? onceKey;

  static final Set<String> _completedOnceKeys = <String>{};
  static final Map<String, double> _lastValues = <String, double>{};

  /// فقط برای تست؛ حافظهٔ نشست را پاک می‌کند.
  @visibleForTesting
  static void resetOnceCacheForTest() {
    _completedOnceKeys.clear();
    _lastValues.clear();
  }

  @override
  State<CounterUp> createState() => _CounterUpState();
}

class _CounterUpState extends State<CounterUp> {
  late double _begin;

  @override
  void initState() {
    super.initState();
    final key = widget.onceKey;
    if (key != null && CounterUp._completedOnceKeys.contains(key)) {
      // قبلاً در همین نشست دیده شده؛ از آخرین مقدار شروع می‌شود تا
      // برگشت به صفحه دوباره از صفر نشمارد.
      _begin = CounterUp._lastValues[key] ?? widget.value;
    } else {
      _begin = 0;
    }
  }

  @override
  void didUpdateWidget(CounterUp oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value != widget.value) {
      _begin = oldWidget.value;
    }
  }

  @override
  Widget build(BuildContext context) {
    final key = widget.onceKey;
    if (key != null) CounterUp._lastValues[key] = widget.value;
    if (AppMotion.reduced(context) || _begin == widget.value) {
      if (key != null) CounterUp._completedOnceKeys.add(key);
      return Text(widget.format(widget.value), style: widget.style);
    }
    return TweenAnimationBuilder<double>(
      // با تغییر مقدار، Tween تازه از مقدار قبلی شروع می‌شود؛ با
      // بازسازی هم‌مقدار هیچ انیمیشن تازه‌ای ساخته نمی‌شود.
      key: ValueKey<double>(widget.value),
      tween: Tween(begin: _begin, end: widget.value),
      duration: const Duration(milliseconds: 900),
      curve: Curves.easeOutCubic,
      onEnd: () {
        if (key != null) CounterUp._completedOnceKeys.add(key);
      },
      builder: (context, v, _) => Text(widget.format(v), style: widget.style),
    );
  }
}
