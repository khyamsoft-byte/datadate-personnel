import 'dart:math' as math;
import 'package:flutter/material.dart';

/// پاشش رنگ هنگام تغییر تم: دایره‌ای از نقطه‌ی لمس گسترش می‌یابد و محو می‌شود.
class ThemeSplash extends StatefulWidget {
  const ThemeSplash({
    super.key,
    required this.changeCount,
    required this.origin,
    required this.color,
  });
  final int changeCount;
  final Offset? origin;
  final Color color;
  @override
  State<ThemeSplash> createState() => _ThemeSplashState();
}

class _ThemeSplashState extends State<ThemeSplash>
    with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1150),
  );
  @override
  void didUpdateWidget(ThemeSplash old) {
    super.didUpdateWidget(old);
    if (widget.changeCount != old.changeCount &&
        !MediaQuery.disableAnimationsOf(context)) {
      _c.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) {
          if (!_c.isAnimating && _c.value == 0) return const SizedBox.shrink();
          final size = MediaQuery.sizeOf(context);
          final origin =
              widget.origin ?? Offset(size.width / 2, size.height / 2);
          final maxR = math.sqrt(
            math.pow(math.max(origin.dx, size.width - origin.dx), 2) +
                math.pow(math.max(origin.dy, size.height - origin.dy), 2),
          );
          // گسترش آرام و حرفه‌ای؛ محو شدن از میانهٔ مسیر شروع می‌شود
          // تا لبهٔ پاشش ناگهان قطع نشود.
          final t = Curves.easeInOutCubic.transform(_c.value);
          final fade = Curves.easeInOut.transform(
            ((_c.value - .38) / .62).clamp(0.0, 1.0),
          );
          return CustomPaint(
            size: size,
            painter: _SplashPainter(
              origin,
              maxR * t,
              widget.color.withValues(alpha: .58 * (1 - fade)),
            ),
          );
        },
      ),
    );
  }
}

class _SplashPainter extends CustomPainter {
  const _SplashPainter(this.origin, this.radius, this.color);
  final Offset origin;
  final double radius;
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    if (radius <= 0 || color.a == 0) return;
    // لبهٔ نرم و محو به‌جای دایرهٔ سخت.
    final paint = Paint()
      ..shader = RadialGradient(
        colors: [
          color,
          color.withValues(alpha: color.a * .72),
          color.withValues(alpha: 0),
        ],
        stops: const [0, .78, 1],
      ).createShader(Rect.fromCircle(center: origin, radius: radius));
    canvas.drawCircle(origin, radius, paint);
  }

  @override
  bool shouldRepaint(_SplashPainter old) =>
      radius != old.radius || color != old.color || origin != old.origin;
}
