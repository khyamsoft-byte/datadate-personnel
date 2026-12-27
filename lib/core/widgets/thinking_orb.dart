import 'dart:math' as math;

import 'package:flutter/material.dart';

/// حالت‌های اورب «در حال فکر کردن» هوش مصنوعی.
enum ThinkingOrbState { working, searching, listening, composing, breathing }

/// اورب نقطه‌ای متحرک به‌جای اسپینر در حالت‌های فکر/پردازش هوش مصنوعی.
///
/// اقتباس از ایدهٔ thinking-orbs با نقاش سفارشی فلاتر: کره‌ای از نقطه‌ها که
/// می‌چرخد و بسته به حالت، موج اسکن، تنفس یا لرزش صدا دارد.
/// [size] ‏۶۴ مقیاس آواتار چت و ۲۰ مقیاس داخل متن است؛ [speed] ضریب سرعت،
/// [dark] تنظیم رنگ برای پس‌زمینهٔ تیره و [paused] فریز انیمیشن است.
/// در حالت listening سطح صدا با [level] ‏(۰ تا ۱) شعاع کره را تغییر می‌دهد.
class ThinkingOrb extends StatefulWidget {
  const ThinkingOrb({
    super.key,
    this.state = ThinkingOrbState.working,
    this.size = 64,
    this.speed = 1,
    this.dark = false,
    this.paused = false,
    this.level = 0,
  });

  final ThinkingOrbState state;
  final double size;
  final double speed;
  final bool dark;
  final bool paused;
  final double level;

  @override
  State<ThinkingOrb> createState() => _ThinkingOrbState();
}

class _ThinkingOrbState extends State<ThinkingOrb>
    with SingleTickerProviderStateMixin {
  late final AnimationController _clock = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 12),
  );

  @override
  void initState() {
    super.initState();
    _syncRunning();
  }

  @override
  void didUpdateWidget(ThinkingOrb oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncRunning();
  }

  void _syncRunning() {
    final reduceMotion =
        WidgetsBinding
            .instance
            .platformDispatcher
            .accessibilityFeatures
            .disableAnimations;
    if (widget.paused || reduceMotion) {
      _clock.stop();
    } else if (!_clock.isAnimating) {
      _clock.repeat();
    }
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'در حال پردازش',
      child: SizedBox(
        width: widget.size,
        height: widget.size,
        child: AnimatedBuilder(
          animation: _clock,
          builder: (context, _) => CustomPaint(
            painter: _OrbPainter(
              t: _clock.value * 12 * widget.speed,
              state: widget.state,
              dark: widget.dark,
              level: widget.level.clamp(0, 1),
              dense: widget.size > 28,
            ),
          ),
        ),
      ),
    );
  }
}

class _OrbPainter extends CustomPainter {
  _OrbPainter({
    required this.t,
    required this.state,
    required this.dark,
    required this.level,
    required this.dense,
  });

  final double t;
  final ThinkingOrbState state;
  final bool dark;
  final double level;
  final bool dense;

  static const _lime = Color(0xFFBFE35C);
  static const _limeDeep = Color(0xFF8FB83A);
  static const _ink = Color(0xFF141416);

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final baseRadius = size.shortestSide / 2 * 0.86;

    // شعاع کلی بر اساس حالت
    var radiusScale = 1.0;
    switch (state) {
      case ThinkingOrbState.breathing:
        radiusScale = 0.9 + 0.1 * (0.5 + 0.5 * math.sin(t * 1.6));
      case ThinkingOrbState.listening:
        radiusScale = 0.92 + 0.16 * level;
      case ThinkingOrbState.working:
        radiusScale = 0.97 + 0.03 * math.sin(t * 3.2);
      case ThinkingOrbState.searching:
      case ThinkingOrbState.composing:
        radiusScale = 1;
    }
    final radius = baseRadius * radiusScale;

    final rotSpeed = switch (state) {
      ThinkingOrbState.searching => 0.9,
      ThinkingOrbState.composing => 0.55,
      ThinkingOrbState.breathing => 0.25,
      ThinkingOrbState.listening => 0.4,
      ThinkingOrbState.working => 0.7,
    };
    final rotY = t * rotSpeed;
    final rotX = 0.42 + 0.12 * math.sin(t * 0.5);

    final count = dense ? 260 : 110;
    final golden = math.pi * (3 - math.sqrt(5));
    final paint = Paint()..style = PaintingStyle.fill;

    // هالهٔ نرم لیمویی پشت کره
    paint.color = _lime.withValues(alpha: dark ? 0.16 : 0.22);
    canvas.drawCircle(center, radius * 1.08, paint);

    final dots = <(double, Offset, double, Color)>[];
    for (var i = 0; i < count; i++) {
      final y = 1 - (i / (count - 1)) * 2;
      final ring = math.sqrt(math.max(0, 1 - y * y));
      final theta = golden * i;
      var x = math.cos(theta) * ring;
      var z = math.sin(theta) * ring;
      var yy = y;

      // موج حالت composing روی سطح کره
      if (state == ThinkingOrbState.composing) {
        final wave = 1 + 0.07 * math.sin(4 * yy + t * 4);
        x *= wave;
        yy *= wave;
        z *= wave;
      }

      // چرخش حول Y و سپس X
      final x1 = x * math.cos(rotY) + z * math.sin(rotY);
      final z1 = -x * math.sin(rotY) + z * math.cos(rotY);
      final y2 = yy * math.cos(rotX) - z1 * math.sin(rotX);
      final z2 = yy * math.sin(rotX) + z1 * math.cos(rotX);

      final depth = (z2 + 1) / 2; // ۰ پشت، ۱ جلو
      final pos = center + Offset(x1 * radius, y2 * radius);

      // روشنایی نقطه بر اساس حالت
      var glow = depth;
      if (state == ThinkingOrbState.searching) {
        // نوار اسکن عمودی که روی کره حرکت می‌کند
        final scanX = math.sin(t * 1.8);
        final dist = (x1 - scanX).abs();
        glow = (depth * 0.45 + math.max(0, 1 - dist * 2.4)).clamp(0, 1);
      } else if (state == ThinkingOrbState.listening) {
        glow = (depth * (0.55 + 0.65 * level)).clamp(0, 1);
      } else if (state == ThinkingOrbState.working) {
        glow = (depth * (0.75 + 0.25 * math.sin(t * 5 + i * 0.35))).clamp(
          0,
          1,
        );
      }

      final isAccent = i % 7 == 0;
      final base = dark
          ? (isAccent ? _lime : Colors.white)
          : (isAccent ? _limeDeep : _ink);
      final alpha = (0.14 + 0.86 * glow).clamp(0, 1).toDouble();
      final dotRadius =
          (dense ? 1.9 : 1.5) * (0.45 + 0.75 * depth) * (0.8 + 0.5 * glow);
      dots.add((z2, pos, dotRadius, base.withValues(alpha: alpha)));
    }

    dots.sort((a, b) => a.$1.compareTo(b.$1));
    for (final (_, pos, dotRadius, color) in dots) {
      paint.color = color;
      canvas.drawCircle(pos, dotRadius, paint);
    }
  }

  @override
  bool shouldRepaint(_OrbPainter old) =>
      old.t != t ||
      old.state != state ||
      old.dark != dark ||
      old.level != level ||
      old.dense != dense;
}
