import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

enum VoiceRingState { idle, listening, processing }

/// بازسازی سبک و بومی Voice Ring برای Flutter.
///
/// فقط چند کمان رنگی با CustomPainter کشیده می‌شود؛ Blur، Shader سنگین
/// و تصویر پس‌زمینه ندارد. سطح صدا از ValueListenable خوانده می‌شود تا
/// تیک‌های میکروفون فقط همین حلقه را بازسازی کنند، نه کل صفحه را.
class VoiceRing extends StatefulWidget {
  const VoiceRing({
    super.key,
    required this.state,
    required this.level,
    this.size = 84,
    this.dark = false,
    this.sensitivity = 1.15,
    this.speed = 1,
    this.child,
  });

  final VoiceRingState state;
  final ValueListenable<double> level;
  final double size;
  final bool dark;
  final double sensitivity;
  final double speed;
  final Widget? child;

  @override
  State<VoiceRing> createState() => _VoiceRingState();
}

class _VoiceRingState extends State<VoiceRing>
    with SingleTickerProviderStateMixin {
  late final AnimationController _phase = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: (2400 / widget.speed).round()),
  );

  bool get _reduceMotion =>
      MediaQuery.maybeOf(context)?.disableAnimations ?? false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncAnimation();
  }

  @override
  void didUpdateWidget(covariant VoiceRing oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.state != widget.state) _syncAnimation();
  }

  void _syncAnimation() {
    final shouldAnimate = widget.state != VoiceRingState.idle && !_reduceMotion;
    if (shouldAnimate && !_phase.isAnimating) {
      _phase.repeat();
    } else if (!shouldAnimate && _phase.isAnimating) {
      _phase.stop();
    }
  }

  @override
  void dispose() {
    _phase.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: SizedBox.square(
        dimension: widget.size,
        child: Stack(
          alignment: Alignment.center,
          children: [
            AnimatedBuilder(
              animation: Listenable.merge([_phase, widget.level]),
              builder: (context, _) {
                return CustomPaint(
                  key: const ValueKey('voice-ring-painter'),
                  size: Size.square(widget.size),
                  painter: _VoiceRingPainter(
                    state: widget.state,
                    level: widget.level.value.clamp(0.0, 1.0),
                    phase: _phase.value,
                    dark: widget.dark,
                    sensitivity: widget.sensitivity,
                  ),
                );
              },
            ),
            if (widget.child != null) widget.child!,
          ],
        ),
      ),
    );
  }
}

class _VoiceRingPainter extends CustomPainter {
  const _VoiceRingPainter({
    required this.state,
    required this.level,
    required this.phase,
    required this.dark,
    required this.sensitivity,
  });

  final VoiceRingState state;
  final double level;
  final double phase;
  final bool dark;
  final double sensitivity;

  static const _colors = <Color>[
    Color(0xFFBFE35C),
    Color(0xFF59D8C9),
    Color(0xFF59A2E7),
    Color(0xFF8F5BFF),
    Color(0xFFF04BC8),
    Color(0xFFFF8A2A),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final baseRadius = size.shortestSide * .40;
    final active = state != VoiceRingState.idle;
    final energy = active ? (level * sensitivity).clamp(0.0, 1.0) : 0.0;
    final rotation = phase * math.pi * 2;

    // هالهٔ بسیار سبک؛ فقط یک دایرهٔ شفاف، بدون ImageFilter/Blur.
    final haloPaint = Paint()
      ..color = const Color(
        0xFFBFE35C,
      ).withValues(alpha: dark ? .10 + energy * .10 : .16 + energy * .12)
      ..style = PaintingStyle.fill;
    canvas.drawCircle(center, baseRadius * (1.08 + energy * .10), haloPaint);

    const segments = 36;
    for (var i = 0; i < segments; i++) {
      final t = i / segments;
      final angle = -math.pi / 2 + t * math.pi * 2;
      final wave = active
          ? (math.sin(angle * 3 + rotation * 2) * .5 + .5) * energy
          : 0.0;
      final radius = baseRadius * (1 + wave * .13);
      final sweep = (math.pi * 2 / segments) * .78;
      final color = _colors[(i * _colors.length ~/ segments) % _colors.length];
      final alpha = active ? .55 + wave * .45 : .52;
      final paint = Paint()
        ..color = color.withValues(alpha: alpha.clamp(0.0, 1.0))
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = active ? 2.8 + wave * 3.4 : 2.6;
      final startAngle =
          angle + (state == VoiceRingState.processing ? rotation * .35 : 0);
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        startAngle,
        sweep,
        false,
        paint,
      );
      // لایهٔ دوم روبان شیشه‌ای با شعاع و فاز کمی متفاوت؛ بدون بلور.
      final ribbonPaint = Paint()
        ..color = color.withValues(alpha: (alpha * .42).clamp(0.0, 1.0))
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = active ? 1.6 + wave * 2.2 : 1.5;
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius * (1.07 + wave * .05)),
        startAngle + .035,
        sweep * .82,
        false,
        ribbonPaint,
      );
    }

    // برق شیشه‌ای ثابت روی بخش بالای حلقه.
    final glassPaint = Paint()
      ..color = Colors.white.withValues(alpha: dark ? .34 : .55)
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 1.4;
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: baseRadius * 1.02),
      -math.pi * .82,
      math.pi * .42,
      false,
      glassPaint,
    );

    // لبهٔ شیشه‌ای داخلی ثابت برای خوانایی دکمهٔ میکروفون.
    final innerPaint = Paint()
      ..color = (dark ? Colors.white : const Color(0xFF141416)).withValues(
        alpha: dark ? .18 : .10,
      )
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    canvas.drawCircle(center, baseRadius * .72, innerPaint);
  }

  @override
  bool shouldRepaint(covariant _VoiceRingPainter oldDelegate) =>
      oldDelegate.state != state ||
      oldDelegate.level != level ||
      oldDelegate.phase != phase ||
      oldDelegate.dark != dark ||
      oldDelegate.sensitivity != sensitivity;
}
