import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'lens_clock.dart';

/// ساعت پیشخوان داخل قاب مکعبی سه‌بعدی.
///
/// خود صفحهٔ ساعت فقط تاب ملایم پرسپکتیو دارد تا خوانا بماند؛ لبه‌ها و
/// وجه‌های شیشه‌ای مکعب دور آن پیوسته می‌چرخند. فقط transform و یک
/// نقاش سبک، بدون شیدر/بلور و با RepaintBoundary جدا.
class CubeClock extends StatefulWidget {
  const CubeClock({
    super.key,
    required this.size,
    this.enabled = true,
    this.secondsPerTurn = 12,
  });

  final double size;
  final bool enabled;
  final int secondsPerTurn;

  @override
  State<CubeClock> createState() => _CubeClockState();
}

class _CubeClockState extends State<CubeClock>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _turn = AnimationController(
    vsync: this,
    duration: Duration(seconds: widget.secondsPerTurn),
  );
  bool _appActive = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncMotion();
  }

  @override
  void didUpdateWidget(CubeClock oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.secondsPerTurn != widget.secondsPerTurn) {
      _turn.duration = Duration(seconds: widget.secondsPerTurn);
    }
    _syncMotion();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _appActive = state == AppLifecycleState.resumed;
    _syncMotion();
  }

  void _syncMotion() {
    final reduced = MediaQuery.disableAnimationsOf(context);
    if (widget.enabled && _appActive && !reduced) {
      if (!_turn.isAnimating) _turn.repeat();
    } else {
      _turn.stop();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _turn.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      key: const ValueKey('dashboard-cube-clock'),
      width: widget.size,
      height: widget.size,
      child: AnimatedBuilder(
        animation: _turn,
        builder: (context, child) {
          final angle = _turn.value * math.pi * 2;
          final tiltY = widget.enabled ? math.sin(angle) * .16 : 0.0;
          final tiltX = widget.enabled ? math.cos(angle) * .07 : 0.0;
          return Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: [
              Positioned.fill(
                child: RepaintBoundary(
                  child: CustomPaint(
                    painter: _CubeFramePainter(
                      angle: widget.enabled ? angle : .65,
                    ),
                  ),
                ),
              ),
              Transform(
                alignment: Alignment.center,
                transform: Matrix4.identity()
                  ..setEntry(3, 2, .0016)
                  ..rotateY(tiltY)
                  ..rotateX(tiltX),
                child: child,
              ),
            ],
          );
        },
        child: RepaintBoundary(
          child: LensClock(
            key: const ValueKey('dashboard-lens-clock'),
            size: widget.size * .88,
          ),
        ),
      ),
    );
  }
}

class _CubeFramePainter extends CustomPainter {
  const _CubeFramePainter({required this.angle});
  final double angle;

  Offset _project(Offset center, double half, double x, double y, double z) {
    final cy = math.cos(angle);
    final sy = math.sin(angle);
    final rx = x * cy + z * sy;
    final rz = -x * sy + z * cy;
    final scale = 1 + rz * .16;
    return center + Offset(rx * half * scale, y * half * scale);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final half = size.shortestSide * .40;
    // هشت رأس مکعب؛ وجه‌ها نیمه‌شفاف و لبه‌ها لایم/کرمی‌اند.
    final v = <Offset>[
      for (final z in [-1.0, 1.0])
        for (final y in [-1.0, 1.0])
          for (final x in [-1.0, 1.0]) _project(center, half, x, y, z),
    ];
    const faces = [
      [0, 1, 3, 2],
      [4, 5, 7, 6],
      [0, 1, 5, 4],
      [2, 3, 7, 6],
      [0, 2, 6, 4],
      [1, 3, 7, 5],
    ];
    final facePaint = Paint()..style = PaintingStyle.fill;
    for (var i = 0; i < faces.length; i++) {
      final path = Path()..moveTo(v[faces[i][0]].dx, v[faces[i][0]].dy);
      for (final index in faces[i].skip(1)) {
        path.lineTo(v[index].dx, v[index].dy);
      }
      path.close();
      facePaint.color =
          (i.isEven ? const Color(0xFFBFE35C) : const Color(0xFFFBF7EB))
              .withValues(alpha: .055);
      canvas.drawPath(path, facePaint);
    }
    const edges = [
      [0, 1],
      [1, 3],
      [3, 2],
      [2, 0],
      [4, 5],
      [5, 7],
      [7, 6],
      [6, 4],
      [0, 4],
      [1, 5],
      [2, 6],
      [3, 7],
    ];
    final edgePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xFFBFE35C).withValues(alpha: .78);
    for (final edge in edges) {
      canvas.drawLine(v[edge[0]], v[edge[1]], edgePaint);
    }
    final dotPaint = Paint()..color = const Color(0xFFFBF7EB);
    for (final point in v) {
      canvas.drawCircle(point, 2.6, dotPaint);
    }
  }

  @override
  bool shouldRepaint(_CubeFramePainter oldDelegate) =>
      oldDelegate.angle != angle;
}
