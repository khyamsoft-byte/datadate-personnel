import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

enum RadialVoiceRingState { idle, listening, processing, complete }

/// حلقهٔ شعاعی اصیل دیتادیت: خط‌های کوتاه زیر سؤال مرحله جمع می‌شوند،
/// هنگام گوش‌دادن با سطح صدا پالس می‌زنند و رنگشان از فیروزه‌ای به
/// لایم می‌رسد؛ در پایان مرحله آرام می‌نشینند و محو می‌شوند.
///
/// انیمیشن فقط هنگام ضبط/پردازش/گذار وضعیت اجرا می‌شود و در حالت idle
/// هیچ بازنقاشی پیوسته‌ای ندارد. نقاشی داخل RepaintBoundary جداست.
class RadialVoiceRing extends StatefulWidget {
  const RadialVoiceRing({
    super.key,
    required this.state,
    required this.level,
    this.size = 96,
    this.dark = false,
  });

  final RadialVoiceRingState state;
  final ValueListenable<double> level;
  final double size;
  final bool dark;

  @override
  State<RadialVoiceRing> createState() => _RadialVoiceRingState();
}

class _RadialVoiceRingState extends State<RadialVoiceRing>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  );

  @override
  void initState() {
    super.initState();
    _syncAnimation();
  }

  @override
  void didUpdateWidget(RadialVoiceRing oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.state != widget.state) _syncAnimation();
  }

  void _syncAnimation() {
    switch (widget.state) {
      case RadialVoiceRingState.listening:
        _controller.repeat();
      case RadialVoiceRingState.processing:
        _controller.animateTo(
          1,
          duration: const Duration(milliseconds: 520),
          curve: Curves.easeOutCubic,
        );
      case RadialVoiceRingState.complete:
        _controller.animateTo(
          1,
          duration: const Duration(milliseconds: 420),
          curve: Curves.easeOutCubic,
        );
      case RadialVoiceRingState.idle:
        _controller.stop();
        _controller.value = 0;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    return RepaintBoundary(
      child: SizedBox(
        width: widget.size,
        height: widget.size,
        child: AnimatedBuilder(
          animation: Listenable.merge([_controller, widget.level]),
          builder: (context, _) => CustomPaint(
            painter: _RadialVoiceRingPainter(
              state: widget.state,
              level: widget.level.value.clamp(0.0, 1.0),
              phase: reduceMotion ? 0.35 : _controller.value,
              dark: widget.dark,
            ),
          ),
        ),
      ),
    );
  }
}

class _RadialVoiceRingPainter extends CustomPainter {
  const _RadialVoiceRingPainter({
    required this.state,
    required this.level,
    required this.phase,
    required this.dark,
  });

  final RadialVoiceRingState state;
  final double level;
  final double phase;
  final bool dark;

  static const _teal = Color(0xFF18B7A6);
  static const _lime = Color(0xFFBFE35C);
  static const _limeDeep = Color(0xFF9DBE3F);

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final listening = state == RadialVoiceRingState.listening;
    final processing = state == RadialVoiceRingState.processing;
    final complete = state == RadialVoiceRingState.complete;
    final assemble = listening
        ? Curves.easeOutCubic.transform((phase * 2.2).clamp(0.0, 1.0))
        : 1.0;
    final pulse = listening
        ? 0.5 + 0.5 * math.sin(phase * math.pi * 2)
        : processing
        ? 0.35
        : 0.0;
    final energy = listening ? (0.25 + level * 0.75) : 0.18;
    final baseRadius = size.width * (0.30 + 0.045 * pulse * energy);
    final opacity = complete
        ? 0.28
        : listening || processing
        ? 1.0
        : 0.42;
    final colorMix = listening
        ? (0.25 + level * 0.75).clamp(0.0, 1.0)
        : processing || complete
        ? 1.0
        : 0.15;
    final ringColor = Color.lerp(_teal, dark ? _lime : _limeDeep, colorMix)!;

    const strokes = 36;
    for (var i = 0; i < strokes; i++) {
      final t = i / strokes;
      final angle = t * math.pi * 2 - math.pi / 2;
      final wave = listening
          ? 0.5 + 0.5 * math.sin(phase * math.pi * 2 - t * math.pi * 4)
          : 0.35;
      final length =
          size.width *
          (0.055 + 0.085 * wave * energy) *
          (0.35 + 0.65 * assemble);
      final radius =
          baseRadius * (0.72 + 0.28 * assemble) +
          (listening ? math.sin(angle * 3 + phase * math.pi * 2) * 1.6 : 0);
      final direction = Offset(math.cos(angle), math.sin(angle));
      final start = center + direction * radius;
      final end = center + direction * (radius + length);
      final paint = Paint()
        ..color = ringColor.withValues(alpha: opacity * (0.45 + 0.55 * wave))
        ..strokeWidth = listening ? 3.4 : 3.0
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(start, end, paint);
    }

    canvas.drawCircle(
      center,
      listening ? 3.2 + level * 1.8 : 2.6,
      Paint()..color = ringColor.withValues(alpha: opacity * 0.85),
    );
  }

  @override
  bool shouldRepaint(_RadialVoiceRingPainter oldDelegate) =>
      oldDelegate.state != state ||
      oldDelegate.level != level ||
      oldDelegate.phase != phase ||
      oldDelegate.dark != dark;
}
