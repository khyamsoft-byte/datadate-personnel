import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

const _cream = Color(0xFFFBF7EB);
const _lime = Color(0xFFBFE35C);
const _dial = Color(0xFF17171A);

/// ساعت آنالوگ زنده به سبک Lens Clock: اعداد کرمی بزرگ که به سمت لبه
/// باد می‌کنند و از قاب بیرون می‌زنند (اثر لنز چشم‌ماهی)، عقربه‌های کرمی
/// با سایه و عقربهٔ ثانیهٔ لیمویی. بدون هاور موس؛ فقط زمان واقعی.
///
/// صفحهٔ ثابت (هاله، صفحه، اعداد و تیک‌ها) و لایهٔ ثابت گلس و قاب در
/// نقاش‌های جدا با [RepaintBoundary] کش می‌شوند و هرگز دوباره کشیده
/// نمی‌شوند؛ فقط عقربه‌ها بازکشیده می‌شوند. تایمر هم فقط در ~۱۷۰
/// میلی‌ثانیهٔ فنر ثانیه تیک می‌زند و بعد تا ثانیهٔ بعدی می‌خوابد.
/// در حالت کاهش حرکت، عقربه‌ها هر ثانیه یک بار و بدون فنر جابه‌جا می‌شوند.
class LensClock extends StatefulWidget {
  const LensClock({super.key, this.size = 96});

  final double size;

  @override
  State<LensClock> createState() => _LensClockState();
}

class _LensClockState extends State<LensClock> with WidgetsBindingObserver {
  /// طول فنر ثانیه و فاصلهٔ تیک‌هایش؛ همان مقادیر قبلی.
  static const _springMicros = 170000;
  static const _springTickMicros = 50000;

  Timer? _timer;
  bool _reduced = false;
  bool _appActive = true;

  /// فقط عقربهٔ ثانیه با این ناتیفایر بازکشیده می‌شود؛ عقربه‌های
  /// ساعت/دقیقه و سایهٔ بلوردارشان فقط سر هر ثانیه (عملاً هر دقیقه
  /// محسوس) به‌روز می‌شوند و در لایهٔ کش‌شدهٔ خودشان می‌مانند.
  final _secondTime = ValueNotifier<DateTime>(DateTime.now());
  final _minuteTime = ValueNotifier<DateTime>(DateTime.now());

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _appActive = state == AppLifecycleState.resumed;
    if (_appActive) {
      _sync(DateTime.now());
      _schedule();
    } else {
      _timer?.cancel();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduced = MediaQuery.disableAnimationsOf(context);
    if (_timer != null && reduced == _reduced) return;
    _reduced = reduced;
    _sync(DateTime.now());
    _schedule();
  }

  void _sync(DateTime now) {
    _secondTime.value = now;
    if (_minuteTime.value.second != now.second ||
        _minuteTime.value.minute != now.minute) {
      _minuteTime.value = now;
    }
  }

  /// ساعت بیرون از دید (اسکرول‌شده) است؟ در این حالت هیچ بازکشیدنی
  /// انجام نمی‌شود و فقط نیم‌ثانیه یک بار دیده‌شدن چک می‌شود.
  bool get _onScreen {
    final render = context.findRenderObject();
    if (render is! RenderBox || !render.hasSize || !render.attached) {
      return true;
    }
    final topLeft = render.localToGlobal(Offset.zero);
    final size = MediaQuery.sizeOf(context);
    return topLeft.dy + render.size.height > 0 &&
        topLeft.dy < size.height &&
        topLeft.dx + render.size.width > 0 &&
        topLeft.dx < size.width;
  }

  void _schedule() {
    _timer?.cancel();
    if (!_appActive) return;
    if (!_onScreen) {
      _timer = Timer(const Duration(milliseconds: 500), _tick);
      return;
    }
    final now = DateTime.now();
    final elapsedMicros = now.millisecond * 1000 + now.microsecond;
    final Duration delay;
    if (!_reduced && elapsedMicros < _springMicros) {
      final remaining = _springMicros - elapsedMicros;
      delay = Duration(
        microseconds: remaining < _springTickMicros
            ? remaining
            : _springTickMicros,
      );
    } else {
      delay = Duration(microseconds: 1000000 - elapsedMicros);
    }
    _timer = Timer(delay, _tick);
  }

  void _tick() {
    if (!mounted || !_appActive) return;
    if (_onScreen) _sync(DateTime.now());
    _schedule();
  }

  @override
  void dispose() {
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    _secondTime.dispose();
    _minuteTime.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<DateTime>(
      valueListenable: _minuteTime,
      builder: (context, now, _) => Semantics(
        label:
            'ساعت ${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}',
        child: SizedBox(
          width: widget.size,
          height: widget.size,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              const Positioned.fill(
                child: RepaintBoundary(
                  child: CustomPaint(painter: _LensClockDialPainter()),
                ),
              ),
              Positioned.fill(
                child: RepaintBoundary(
                  child: CustomPaint(
                    painter: _LensClockHourMinutePainter(now: now),
                  ),
                ),
              ),
              Positioned.fill(
                child: RepaintBoundary(
                  child: ValueListenableBuilder<DateTime>(
                    valueListenable: _secondTime,
                    builder: (context, secondNow, _) => CustomPaint(
                      painter: _LensClockSecondPainter(
                        now: secondNow,
                        reduced: _reduced,
                      ),
                    ),
                  ),
                ),
              ),
              const Positioned.fill(
                child: RepaintBoundary(
                  child: CustomPaint(painter: _LensClockGlassPainter()),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// لایهٔ ثابت زیر عقربه‌ها: هاله، صفحه، اعداد و تیک‌ها.
class _LensClockDialPainter extends CustomPainter {
  const _LensClockDialPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final r = size.shortestSide / 2 * 0.94;

    // هالهٔ نرم دور قاب
    canvas.drawCircle(
      center,
      r,
      Paint()
        ..color = _lime.withValues(alpha: .18)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10),
    );

    canvas.save();
    canvas.clipPath(
      Path()..addOval(Rect.fromCircle(center: center, radius: r)),
    );

    // صفحهٔ تیره با نور ملایم پایین وسط و وینیت
    canvas.drawCircle(center, r, Paint()..color = _dial);
    canvas.drawCircle(
      center + Offset(0, r * .45),
      r * .55,
      Paint()
        ..shader =
            RadialGradient(
              colors: [
                Colors.white.withValues(alpha: .16),
                Colors.white.withValues(alpha: 0),
              ],
            ).createShader(
              Rect.fromCircle(
                center: center + Offset(0, r * .45),
                radius: r * .55,
              ),
            ),
    );

    _paintNumerals(canvas, center, r);
    _paintTicks(canvas, center, r);

    canvas.restore();
  }

  void _paintNumerals(Canvas canvas, Offset center, double r) {
    // اعداد اصلی بزرگ و کشیده به سمت لبه؛ بخشی از قاب بیرون می‌زند.
    // شعاع هر عدد جدا تنظیم شده تا ۱۲ خیلی بالا نرود و زیر ۶ خالی
    // نماند و هر چهار عدد متعادل دور صفحه بنشینند.
    const items = <(String, double, double)>[
      ('12', -math.pi / 2, .66),
      ('3', 0, .74),
      ('6', math.pi / 2, .72),
      ('9', math.pi, .74),
    ];
    for (final (text, angle, radiusFactor) in items) {
      final fontSize = r * .44;
      final tp = TextPainter(
        text: TextSpan(
          text: text,
          style: TextStyle(
            fontFamily: 'Vazirmatn',
            fontSize: fontSize,
            fontWeight: FontWeight.w800,
            color: _cream,
            height: 1,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      canvas.save();
      canvas.translate(
        center.dx + math.cos(angle) * r * radiusFactor,
        center.dy + math.sin(angle) * r * radiusFactor,
      );
      // کشش شعاعی = بادکردن لنزی به سمت لبه
      canvas.rotate(angle + math.pi / 2);
      canvas.scale(1.12, 1.38);
      canvas.rotate(-(angle + math.pi / 2));
      // مرکز بصری رقم روی نقطهٔ شعاعی بنشیند، نه مرکز باکس متن:
      // زیر رقم‌ها در فونت فضای خالی هست و همین ۱۲ را بالا و زیر
      // ۶ را خالی نشان می‌داد.
      final baseline = tp.computeDistanceToActualBaseline(
        TextBaseline.alphabetic,
      );
      final capHeight = fontSize * .72;
      tp.paint(canvas, Offset(-tp.width / 2, capHeight / 2 - baseline));
      canvas.restore();
    }
  }

  void _paintTicks(Canvas canvas, Offset center, double r) {
    final p = Paint()
      ..color = _cream.withValues(alpha: .75)
      ..strokeWidth = r * .018
      ..strokeCap = StrokeCap.round;
    for (final deg in const [43.7, 136.5, 229.3, 310.6]) {
      final a = (deg - 90) * math.pi / 180;
      canvas.drawLine(
        center + Offset(math.cos(a), math.sin(a)) * r * .82,
        center + Offset(math.cos(a), math.sin(a)) * r * .99,
        p,
      );
    }
  }

  @override
  bool shouldRepaint(_LensClockDialPainter oldDelegate) => false;
}

/// عقربه‌های ساعت/دقیقه و سایهٔ بلوردارشان؛ لایهٔ کش‌شده که فقط
/// سر ثانیه به‌روز می‌شود، نه در هر تیک فنر ثانیه.
class _LensClockHourMinutePainter extends CustomPainter {
  _LensClockHourMinutePainter({required this.now});

  final DateTime now;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final r = size.shortestSide / 2 * 0.94;

    canvas.save();
    canvas.clipPath(
      Path()..addOval(Rect.fromCircle(center: center, radius: r)),
    );

    final minutes = now.minute + now.second / 60;
    final hourAngle = ((now.hour % 12) + minutes / 60) * 30 * math.pi / 180;
    final minuteAngle = minutes * 6 * math.pi / 180;

    // سایهٔ عقربه‌ها روی صفحه
    _hand(
      canvas,
      center,
      minuteAngle,
      r * .92,
      r * .085,
      Colors.black.withValues(alpha: .45),
      offset: Offset(r * .035, r * .02),
      blur: 4,
    );
    _hand(
      canvas,
      center,
      hourAngle,
      r * .55,
      r * .095,
      Colors.black.withValues(alpha: .5),
      offset: Offset(r * .05, r * .03),
      blur: 4,
    );

    // عقربهٔ دقیقه: کپسول کرمی بلند با شیار مشکی
    _hand(canvas, center, minuteAngle, r * .92, r * .085, _cream);
    _hand(
      canvas,
      center,
      minuteAngle,
      r * .9,
      r * .045,
      const Color(0xFF020101),
      from: r * .45,
    );

    // عقربهٔ ساعت: کپسول کرمی کوتاه با مغزی لیمویی
    _hand(canvas, center, hourAngle, r * .55, r * .095, _cream);
    _hand(canvas, center, hourAngle, r * .53, r * .042, _lime, from: r * .28);

    canvas.restore();
  }

  void _hand(
    Canvas canvas,
    Offset center,
    double angle,
    double length,
    double width,
    Color color, {
    double from = 0,
    Offset offset = Offset.zero,
    double blur = 0,
  }) {
    canvas.save();
    canvas.translate(center.dx + offset.dx, center.dy + offset.dy);
    canvas.rotate(angle);
    final paint = Paint()..color = color;
    if (blur > 0) {
      paint.maskFilter = MaskFilter.blur(BlurStyle.normal, blur);
    }
    final rect = RRect.fromRectAndRadius(
      Rect.fromLTRB(-width / 2, -length, width / 2, -from),
      Radius.circular(width / 2),
    );
    canvas.drawRRect(rect, paint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_LensClockHourMinutePainter old) =>
      old.now.hour != now.hour ||
      old.now.minute != now.minute ||
      old.now.second != now.second;
}

/// فقط عقربهٔ ثانیه؛ تنها چیزی که در تیک‌های فنر بازکشیده می‌شود.
class _LensClockSecondPainter extends CustomPainter {
  _LensClockSecondPainter({required this.now, required this.reduced});

  final DateTime now;
  final bool reduced;

  double _easeOutBack(double t) {
    const c1 = 1.9;
    const c3 = c1 + 1;
    final u = t - 1;
    return 1 + c3 * u * u * u + c1 * u * u;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final r = size.shortestSide / 2 * 0.94;
    canvas.save();
    canvas.clipPath(
      Path()..addOval(Rect.fromCircle(center: center, radius: r)),
    );
    final ms = now.millisecond / 1000;
    final double sec;
    if (reduced) {
      sec = now.second.toDouble();
    } else {
      final e = (ms * 1000 / 170).clamp(0.0, 1.0);
      sec = now.second - 1 + _easeOutBack(e);
    }
    final secondAngle = sec * 6 * math.pi / 180;
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(secondAngle);
    final sp = Paint()
      ..color = _lime
      ..strokeWidth = r * .022
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(0, r * .1), Offset(0, -r * .98), sp);
    canvas.drawCircle(Offset(0, r * .1), r * .028, Paint()..color = _lime);
    canvas.restore();
    canvas.drawCircle(center, r * .045, Paint()..color = _lime);
    canvas.drawCircle(
      center,
      r * .026,
      Paint()..color = const Color(0xFF070505),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_LensClockSecondPainter old) =>
      old.now != now || old.reduced != reduced;
}

/// لایهٔ ثابت روی عقربه‌ها: شکست نور گلس و حلقهٔ قاب، تا برق شیشه
/// مثل قبل روی عقربه‌ها بیفتد.
class _LensClockGlassPainter extends CustomPainter {
  const _LensClockGlassPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final r = size.shortestSide / 2 * 0.94;

    canvas.save();
    canvas.clipPath(
      Path()..addOval(Rect.fromCircle(center: center, radius: r)),
    );

    // شکست نور گلس لیکوئید: برق پهن بالا چپ، لبهٔ لیمویی پایین راست
    // و سایهٔ داخلی دور قاب تا عدسی برجسته و ذره‌بینی دیده شود.
    canvas.save();
    canvas.translate(center.dx - r * .34, center.dy - r * .52);
    canvas.rotate(-.65);
    canvas.drawOval(
      Rect.fromCenter(center: Offset.zero, width: r * 1.15, height: r * .42),
      Paint()
        ..shader =
            RadialGradient(
              colors: [
                Colors.white.withValues(alpha: .34),
                Colors.white.withValues(alpha: 0),
              ],
            ).createShader(
              Rect.fromCenter(
                center: Offset.zero,
                width: r * 1.15,
                height: r * .42,
              ),
            ),
    );
    canvas.restore();
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: r * .965),
      math.pi * .9,
      math.pi * .62,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = r * .075
        ..strokeCap = StrokeCap.round
        ..color = Colors.white.withValues(alpha: .30)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
    );
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: r * .955),
      math.pi * .08,
      math.pi * .5,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = r * .06
        ..strokeCap = StrokeCap.round
        ..color = _lime.withValues(alpha: .38)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
    );
    canvas.drawCircle(
      center,
      r * .99,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = r * .09
        ..color = Colors.black.withValues(alpha: .35)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
    );

    canvas.restore();

    // حلقهٔ قاب
    canvas.drawCircle(
      center,
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = Colors.white.withValues(alpha: .16),
    );
  }

  @override
  bool shouldRepaint(_LensClockGlassPainter oldDelegate) => false;
}
