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
class CounterUp extends StatelessWidget {
  const CounterUp({
    super.key,
    required this.value,
    required this.format,
    this.style,
  });
  final double value;
  final String Function(double) format;
  final TextStyle? style;
  @override
  Widget build(BuildContext context) {
    if (AppMotion.reduced(context)) return Text(format(value), style: style);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: value),
      duration: const Duration(milliseconds: 900),
      curve: Curves.easeOutCubic,
      builder: (context, v, _) => Text(format(v), style: style),
    );
  }
}
