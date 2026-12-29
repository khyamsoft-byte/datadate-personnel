import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

/// موج اعوجاجی رنگی (بر اساس کد ارسالی کاربر و پرامپت Distortion Waves):
/// از عنصری که شروعش کرده (دکمهٔ صدور فاکتور) باز می‌شود و یک نما را
/// به نمای دیگر می‌برد؛ لبهٔ موج با سینوس خم می‌شود، ریم رنگی و ذرات
/// دارد و یک لنز لیکوئید گلس واقعی (پکیج liquid_glass_widgets) روی
/// مبدأ موج هنگام عبور می‌نشیند.
///
/// اصلاح‌های نسبت به کد اولیه:
/// - مبدأ دکمه از مختصات سراسری به مختصات محلی کانتینر تبدیل می‌شود
///   (کد اولیه origin سراسری را مستقیم در نقاش محلی می‌کشید).
/// - نمای مقصد با برش موج‌دار آشکار می‌شود، نه فقط Opacity.
/// - blur صفر دیگر MaskFilter نمی‌سازد.
enum DistortionWaveType { vertical, horizontal, center }

enum DistortionWavePalette { colorful, green, ocean, sunset, mono }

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

  /// محتوایی که بالای موج، خم‌نشده و زنده می‌ماند (دکمهٔ شروع‌کننده).
  final Widget? overlay;

  /// کلید عنصری که موج از آن باز می‌شود (دکمهٔ صدور).
  final GlobalKey? source;

  /// مرکز دکمهٔ مبدأ در مختصات سراسری؛ قبل از بازشدن دیالوگ گرفته می‌شود
  /// تا جابه‌جایی فرم/کیبورد جای موج را خراب نکند.
  final Offset? sourceOffset;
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
    this.sourceOffset,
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
  late final AnimationController _animation;
  late final Animation<double> _progress;
  final _selfKey = GlobalKey();
  bool _revealed = false;
  bool _animating = false;

  /// مرکز دکمهٔ مبدأ در مختصات محلی همین کانتینر.
  Offset? _origin;

  bool get _reduced =>
      widget.reducedMotion || MediaQuery.disableAnimationsOf(context);

  @override
  void initState() {
    super.initState();
    _revealed = widget.revealed;
    _animation = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: (850 * widget.waveStyle.travel).round()),
      reverseDuration: Duration(
        milliseconds: (850 * widget.waveStyle.returnSpeed).round(),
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
    _bindController(widget.controller);
    if (widget.revealed) _animation.value = 1;
  }

  void _bindController(DistortionWaveController? c) {
    c?._play = play;
    c?._reverse = reverse;
    c?._reset = reset;
    c?._prepare = prepare;
  }

  @override
  void didUpdateWidget(covariant DistortionWave oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      _bindController(widget.controller);
    }
    if (oldWidget.revealed != widget.revealed) {
      if (widget.revealed) {
        play();
      } else {
        reverse();
      }
    }
  }

  /// جای دکمهٔ مبدأ را نسبت به خود کانتینر پیدا می‌کند.
  void prepare() {
    final selfContext = _selfKey.currentContext;
    if (selfContext == null) return;
    final selfBox = selfContext.findRenderObject();
    if (selfBox is! RenderBox || !selfBox.hasSize) return;
    Offset? globalCenter = widget.sourceOffset;
    if (globalCenter == null) {
      final sourceBox = widget.source?.currentContext?.findRenderObject();
      if (sourceBox is RenderBox && sourceBox.hasSize) {
        globalCenter = sourceBox.localToGlobal(
          Offset(sourceBox.size.width / 2, sourceBox.size.height / 2),
        );
      }
    }
    if (globalCenter != null) {
      _origin = selfBox.globalToLocal(globalCenter);
    }
  }

  void play() {
    prepare();
    if (_reduced) {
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
    prepare();
    if (_reduced) {
      setState(() {
        _revealed = false;
        _animation.value = 0;
      });
      widget.onFinish?.call(false);
      return;
    }
    _animating = true;
    _animation.reverse();
  }

  void reset() {
    _animation.reset();
    _revealed = false;
    _animating = false;
  }

  Color get _baseColor {
    if (widget.customColor != null) return widget.customColor!;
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
          Color(0xFFBFE35C),
          Color(0xFFFF8A2A),
          Color(0xFFF04BC8),
          Color(0xFF8F5BFF),
          Color(0xFF59A2E7),
        ];
      case DistortionWavePalette.green:
        return const [Color(0xFFBFE35C), Color(0xFF75D86B), Color(0xFF00C896)];
      case DistortionWavePalette.ocean:
        return const [Color(0xFF00C6FF), Color(0xFF0072FF), Color(0xFF5B86E5)];
      case DistortionWavePalette.sunset:
        return const [Color(0xFFFF6B6B), Color(0xFFFFA94D), Color(0xFFFF4E91)];
      case DistortionWavePalette.mono:
        return [Colors.white, Colors.grey.shade400, Colors.black];
    }
  }

  @override
  Widget build(BuildContext context) {
    final content = widget.revealedContent ?? widget.child;
    return ClipRRect(
      key: _selfKey,
      borderRadius: BorderRadius.circular(widget.cornerRadius),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final size = constraints.biggest;
          return AnimatedBuilder(
            animation: _animation,
            builder: (context, _) {
              final progress = widget.scrub ?? _progress.value;
              final origin = _origin ?? Offset(size.width / 2, size.height);
              final animating = _animating && progress > 0 && progress < 1;
              // anticipation: کانتینر اول کمی جمع می‌شود، بعد موج می‌رود.
              final lean =
                  1 -
                  widget.waveStyle.anticipation *
                      0.12 *
                      math.sin(math.pi * math.min(progress * 2, 1));
              return Transform.scale(
                scale: lean,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (!_revealed || progress < 1)
                      RepaintBoundary(child: widget.child),
                    if (progress > 0)
                      RepaintBoundary(
                        child: ClipPath(
                          clipper: _WaveRevealClipper(
                            progress: progress,
                            type: widget.type,
                            origin: origin,
                            amplitude: widget.waveStyle.amplitude,
                          ),
                          child: content,
                        ),
                      ),
                    if (animating) ...[
                      // لنز لیکوئید گلس واقعی روی مبدأ موج؛ فقط یک سطح
                      // و فقط هنگام عبور موج، تا سرعت اپ پایین نیاید.
                      _GlassLens(
                        origin: origin,
                        size: size,
                        progress: progress,
                        lensWidth: widget.waveStyle.lensWidth,
                        tint: _baseColor,
                      ),
                      IgnorePointer(
                        child: CustomPaint(
                          painter: _DistortionWavePainter(
                            progress: progress,
                            type: widget.type,
                            origin: origin,
                            colors: _colors,
                            baseColor: _baseColor,
                            style: widget.waveStyle,
                          ),
                        ),
                      ),
                    ],
                    if (widget.overlay != null) widget.overlay!,
                  ],
                ),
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

/// لنز گلس پکیج liquid_glass_widgets که از مبدأ موج بزرگ می‌شود.
class _GlassLens extends StatelessWidget {
  const _GlassLens({
    required this.origin,
    required this.size,
    required this.progress,
    required this.lensWidth,
    required this.tint,
  });

  final Offset origin;
  final Size size;
  final double progress;
  final double lensWidth;
  final Color tint;

  @override
  Widget build(BuildContext context) {
    final diameter = (size.shortestSide * lensWidth * (0.4 + progress)).clamp(
      48.0,
      150.0,
    );
    final fade = math.sin(math.pi * progress).clamp(0.0, 1.0);
    return Positioned(
      left: origin.dx - diameter / 2,
      top: origin.dy - diameter / 2,
      width: diameter,
      height: diameter,
      child: IgnorePointer(
        child: Opacity(
          opacity: fade,
          child: GlassContainer(
            useOwnLayer: false,
            quality: GlassQuality.standard,
            shape: LiquidRoundedSuperellipse(borderRadius: diameter / 2),
            color: tint.withValues(alpha: .08),
            settings: LiquidGlassSettings(
              glassColor: tint.withValues(alpha: .06),
              thickness: 26,
              refractiveIndex: 1.24,
              lensModel: GlassLensModel.paraxial,
              blur: 1.2,
              chromaticAberration: .35,
              rimShade: 1,
              rimLight: 1.1,
              shadowElevation: 0,
              sizeAdaptive: true,
            ),
            child: const SizedBox.expand(),
          ),
        ),
      ),
    );
  }
}

/// مسیر برش نمای مقصد: لبهٔ موج‌دار سینوسی.
Path waveRevealPath(
  Size size,
  double progress,
  DistortionWaveType type,
  Offset origin,
  double amplitude,
) {
  if (progress >= 0.999) return Path()..addRect(Offset.zero & size);
  final amp = amplitude * size.shortestSide * (1 - progress);
  final path = Path();
  switch (type) {
    case DistortionWaveType.center:
      final maxRadius = math.sqrt(
        math.pow(math.max(origin.dx, size.width - origin.dx), 2) +
            math.pow(math.max(origin.dy, size.height - origin.dy), 2),
      );
      final r = maxRadius * progress;
      for (var i = 0; i <= 72; i++) {
        final a = i / 72 * math.pi * 2;
        final rr = r + math.sin(a * 5 + progress * 6) * amp * (1 - progress);
        final p = Offset(
          origin.dx + math.cos(a) * rr,
          origin.dy + math.sin(a) * rr,
        );
        i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
      }
      path.close();
    case DistortionWaveType.vertical:
      // موج از پایین (دکمهٔ صدور) بالا می‌رود.
      final y = size.height * (1 - progress);
      path.moveTo(0, size.height);
      for (var x = 0.0; x <= size.width; x += 8) {
        path.lineTo(
          x,
          y + math.sin(x / size.width * math.pi * 4 + progress * 7) * amp,
        );
      }
      path
        ..lineTo(size.width, size.height)
        ..close();
    case DistortionWaveType.horizontal:
      final x = size.width * progress;
      path.moveTo(0, 0);
      for (var y = 0.0; y <= size.height; y += 8) {
        path.lineTo(
          x + math.sin(y / size.height * math.pi * 4 + progress * 7) * amp,
          y,
        );
      }
      path
        ..lineTo(0, size.height)
        ..close();
  }
  return path;
}

class _WaveRevealClipper extends CustomClipper<Path> {
  const _WaveRevealClipper({
    required this.progress,
    required this.type,
    required this.origin,
    required this.amplitude,
  });

  final double progress;
  final DistortionWaveType type;
  final Offset origin;
  final double amplitude;

  @override
  Path getClip(Size size) =>
      waveRevealPath(size, progress, type, origin, amplitude);

  @override
  bool shouldReclip(_WaveRevealClipper old) =>
      old.progress != progress || old.origin != origin;
}

class _DistortionWavePainter extends CustomPainter {
  final double progress;
  final DistortionWaveType type;
  final Offset origin;
  final List<Color> colors;
  final Color baseColor;
  final DistortionWaveStyle style;

  _DistortionWavePainter({
    required this.progress,
    required this.type,
    required this.origin,
    required this.colors,
    required this.baseColor,
    required this.style,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final maxRadius = math.sqrt(
      size.width * size.width + size.height * size.height,
    );
    final edge = waveRevealPath(size, progress, type, origin, style.amplitude);
    final fade = math.sin(math.pi * progress).clamp(0.0, 1.0);

    Paint rim(double width, double alpha, [Offset shift = Offset.zero]) {
      return Paint()
        ..shader = LinearGradient(
          colors: colors,
          // گرادیان در راستای خود لبهٔ موج تا همهٔ رنگ‌ها دیده شوند.
          begin: type == DistortionWaveType.horizontal
              ? Alignment.topCenter
              : Alignment.centerLeft,
          end: type == DistortionWaveType.horizontal
              ? Alignment.bottomCenter
              : Alignment.centerRight,
        ).createShader(rect.shift(shift))
        ..style = PaintingStyle.stroke
        ..strokeWidth = width
        ..color = Colors.white.withValues(alpha: alpha)
        ..maskFilter = style.blur > 0
            ? MaskFilter.blur(BlurStyle.normal, style.blur)
            : null;
    }

    canvas.save();
    canvas.clipRect(rect);
    // انحراف رنگی: دو ریم جابه‌جا با شفافیت کم.
    final ab = style.aberration * maxRadius;
    canvas.save();
    canvas.translate(ab, 0);
    canvas.drawPath(edge, rim(style.rimWidth * maxRadius, .35 * fade));
    canvas.restore();
    canvas.save();
    canvas.translate(-ab, 0);
    canvas.drawPath(edge, rim(style.rimWidth * maxRadius, .35 * fade));
    canvas.restore();
    // ریم اصلی رنگی روی لبهٔ موج.
    canvas.drawPath(edge, rim(style.rimWidth * maxRadius * .7, .9 * fade));

    // ذرات روی لبهٔ موج.
    final particlePaint = Paint()
      ..color = baseColor.withValues(alpha: 0.6 * fade)
      ..style = PaintingStyle.fill;
    final metrics = edge.computeMetrics().toList();
    if (metrics.isNotEmpty) {
      final metric = metrics.first;
      for (var i = 0; i < style.particleCount; i++) {
        final t = i / style.particleCount;
        final tangent = metric.getTangentForOffset(metric.length * t);
        if (tangent == null) continue;
        canvas.drawCircle(
          tangent.position,
          2.5 * (1 - progress) + .6,
          particlePaint,
        );
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _DistortionWavePainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.origin != origin;
}
