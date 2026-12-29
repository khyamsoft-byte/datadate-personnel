import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/material.dart';

enum DistortionWaveType {
  vertical,
  horizontal,
  center,
}

enum DistortionWavePalette {
  colorful,
  green,
  ocean,
  sunset,
  mono,
}

class DistortionWaveStyle {
  final double anticipation;
  final double travel;
  final double returnSpeed;
  final double amplitude;
  final double lensWidth;
  final double aberration;
  final double blur;
  final double rimWidth;
  final int particleCount;

  const DistortionWaveStyle({
    this.anticipation = 0.12,
    this.travel = 0.85,
    this.returnSpeed = 0.7,
    this.amplitude = 0.035,
    this.lensWidth = 0.24,
    this.aberration = 0.012,
    this.blur = 0.0,
    this.rimWidth = 0.035,
    this.particleCount = 36,
  });
}

class DistortionWaveController {
  VoidCallback? _play;
  VoidCallback? _reverse;
  VoidCallback? _reset;
  VoidCallback? _prepare;

  void play() => _play?.call();

  void reverse() => _reverse?.call();

  void reset() => _reset?.call();

  void prepare() => _prepare?.call();
}

class DistortionWave extends StatefulWidget {
  final bool revealed;
  final Widget child;
  final Widget? revealedContent;
  final Widget? overlay;
  final GlobalKey? source;
  final DistortionWaveType type;
  final DistortionWavePalette palette;
  final Color? customColor;
  final DistortionWaveStyle waveStyle;
  final double cornerRadius;
  final ValueChanged<bool>? onFinish;
  final double? scrub;
  final bool live;
  final int resolution;
  final bool reducedMotion;
  final DistortionWaveController? controller;

  const DistortionWave({
    super.key,
    required this.revealed,
    required this.child,
    this.revealedContent,
    this.overlay,
    this.source,
    this.type = DistortionWaveType.center,
    this.palette = DistortionWavePalette.colorful,
    this.customColor,
    this.waveStyle = const DistortionWaveStyle(),
    this.cornerRadius = 28,
    this.onFinish,
    this.scrub,
    this.live = false,
    this.resolution = 1,
    this.reducedMotion = false,
    this.controller,
  });

  @override
  State<DistortionWave> createState() => _DistortionWaveState();
}

class _DistortionWaveState extends State<DistortionWave>
    with SingleTickerProviderStateMixin {
  late AnimationController _animation;
  late Animation<double> _progress;

  bool _revealed = false;
  bool _animating = false;
  Offset _origin = Offset.zero;
  Size _size = Size.zero;

  @override
  void initState() {
    super.initState();

    _revealed = widget.revealed;

    _animation = AnimationController(
      vsync: this,
      duration: Duration(
        milliseconds: (850 * widget.waveStyle.travel).round(),
      ),
    );

    _progress = CurvedAnimation(
      parent: _animation,
      curve: Curves.easeInOutCubic,
    );

    _animation.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        _revealed = true;
        _animating = false;
        widget.onFinish?.call(true);
      }

      if (status == AnimationStatus.dismissed) {
        _revealed = false;
        _animating = false;
        widget.onFinish?.call(false);
      }
    });

    widget.controller?._play = play;
    widget.controller?._reverse = reverse;
    widget.controller?._reset = reset;
    widget.controller?._prepare = prepare;

    if (widget.revealed) {
      _animation.value = 1;
    }
  }

  @override
  void didUpdateWidget(covariant DistortionWave oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.revealed != widget.revealed) {
      if (widget.revealed) {
        play();
      } else {
        reverse();
      }
    }
  }

  void prepare() {
    final sourceContext = widget.source?.currentContext;

    if (sourceContext != null) {
      final renderObject = sourceContext.findRenderObject();

      if (renderObject is RenderBox && renderObject.hasSize) {
        _size = renderObject.size;

        _origin = renderObject.localToGlobal(
          Offset(
            renderObject.size.width / 2,
            renderObject.size.height / 2,
          ),
        );
      }
    }

    if (_size.isEmpty) {
      _size = const Size(100, 60);
    }
  }

  void play() {
    prepare();

    if (widget.reducedMotion) {
      setState(() {
        _revealed = true;
        _animation.value = 1;
      });

      widget.onFinish?.call(true);
      return;
    }

    _animating = true;
    _animation.forward(from: 0);
  }

  void reverse() {
    _animating = true;

    if (widget.reducedMotion) {
      setState(() {
        _revealed = false;
        _animation.value = 0;
      });

      widget.onFinish?.call(false);
      return;
    }

    _animation.reverse();
  }

  void reset() {
    _animation.reset();
    _revealed = false;
    _animating = false;
  }

  Color get _baseColor {
    if (widget.customColor != null) {
      return widget.customColor!;
    }

    switch (widget.palette) {
      case DistortionWavePalette.green:
        return const Color(0xFFBFE35C);

      case DistortionWavePalette.ocean:
        return const Color(0xFF00C6FF);

      case DistortionWavePalette.sunset:
        return const Color(0xFFFF6B6B);

      case DistortionWavePalette.mono:
        return Colors.white;

      case DistortionWavePalette.colorful:
        return const Color(0xFF9B5DE5);
    }
  }

  List<Color> get _colors {
    switch (widget.palette) {
      case DistortionWavePalette.colorful:
        return const [
          Color(0xFF9B5DE5),
          Color(0xFF00BBF9),
          Color(0xFF00F5D4),
          Color(0xFFFEE440),
          Color(0xFFF15BB5),
        ];

      case DistortionWavePalette.green:
        return const [
          Color(0xFFBFE35C),
          Color(0xFF75D86B),
          Color(0xFF00C896),
        ];

      case DistortionWavePalette.ocean:
        return const [
          Color(0xFF00C6FF),
          Color(0xFF0072FF),
          Color(0xFF5B86E5),
        ];

      case DistortionWavePalette.sunset:
        return const [
          Color(0xFFFF6B6B),
          Color(0xFFFFA94D),
          Color(0xFFFF4E91),
        ];

      case DistortionWavePalette.mono:
        return [
          Colors.white,
          Colors.grey.shade400,
          Colors.black,
        ];
    }
  }

  @override
  Widget build(BuildContext context) {
    final content = widget.revealedContent ?? widget.child;

    return ClipRRect(
      borderRadius: BorderRadius.circular(widget.cornerRadius),
      child: LayoutBuilder(
        builder: (context, constraints) {
          return AnimatedBuilder(
            animation: _animation,
            builder: (context, _) {
              final progress = widget.scrub ?? _progress.value;

              return Stack(
                fit: StackFit.expand,
                children: [
                  RepaintBoundary(
                    child: widget.child,
                  ),

                  if (progress > 0)
                    RepaintBoundary(
                      child: Opacity(
                        opacity: progress,
                        child: content,
                      ),
                    ),

                  if (progress > 0 && progress < 1)
                    CustomPaint(
                      painter: _DistortionWavePainter(
                        progress: progress,
                        type: widget.type,
                        origin: _origin,
                        size: constraints.biggest,
                        colors: _colors,
                        baseColor: _baseColor,
                        style: widget.waveStyle,
                      ),
                    ),

                  if (widget.overlay != null)
                    widget.overlay!,
                ],
              );
            },
          );
        },
      ),
    );
  }

  @override
  void dispose() {
    _animation.dispose();
    super.dispose();
  }
}

class _DistortionWavePainter extends CustomPainter {
  final double progress;
  final DistortionWaveType type;
  final Offset origin;
  final Size size;
  final List<Color> colors;
  final Color baseColor;
  final DistortionWaveStyle style;

  _DistortionWavePainter({
    required this.progress,
    required this.type,
    required this.origin,
    required this.size,
    required this.colors,
    required this.baseColor,
    required this.style,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;

    final center = origin == Offset.zero
        ? Offset(size.width / 2, size.height / 2)
        : origin;

    final maxRadius = math.sqrt(
      size.width * size.width +
          size.height * size.height,
    );

    final radius = maxRadius * progress;

    final paint = Paint()
      ..shader = SweepGradient(
        colors: colors,
        center: Alignment.center,
        startAngle: 0,
        endAngle: math.pi * 2,
      ).createShader(rect)
      ..style = PaintingStyle.stroke
      ..strokeWidth = style.rimWidth * maxRadius
      ..maskFilter = MaskFilter.blur(
        BlurStyle.normal,
        style.blur,
      );

    canvas.save();

    canvas.clipRect(rect);

    switch (type) {
      case DistortionWaveType.center:
        canvas.drawCircle(
          center,
          radius,
          paint,
        );
        break;

      case DistortionWaveType.vertical:
        final waveY = size.height * progress;

        canvas.drawLine(
          Offset(0, waveY),
          Offset(size.width, waveY),
          paint,
        );
        break;

      case DistortionWaveType.horizontal:
        final waveX = size.width * progress;

        canvas.drawLine(
          Offset(waveX, 0),
          Offset(waveX, size.height),
          paint,
        );
        break;
    }

    final particlePaint = Paint()
      ..color = baseColor.withValues(alpha: 0.6)
      ..style = PaintingStyle.fill;

    for (int i = 0; i < style.particleCount; i++) {
      final angle = (i / style.particleCount) * math.pi * 2;

      final particleRadius =
          radius + math.sin(angle * 4) * style.amplitude * maxRadius;

      final point = Offset(
        center.dx + math.cos(angle) * particleRadius,
        center.dy + math.sin(angle) * particleRadius,
      );

      canvas.drawCircle(
        point,
        2.5 * (1 - progress),
        particlePaint,
      );
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _DistortionWavePainter oldDelegate) {
    return oldDelegate.progress != progress;
  }
}
