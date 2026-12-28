import 'dart:math' as math;

import 'package:flutter/material.dart';

/// اسپلش شروع دیتادیت: «DateTime» با پاپ فنری می‌آید و به
/// «دیتادیت / DataDate» تبدیل می‌شود، بعد محو می‌شود.
/// در هیچ جای دیگر رابط کاربری برند DateTime دیده نمی‌شود.
///
/// حداکثر حدود ۱٫۱ ثانیه طول می‌کشد و با یک ضربه (تپ) هم رد می‌شود؛
/// فازهای انیمیشن درصدی از کل مدت‌اند، پس با کوتاه‌شدن مدت،
/// نسبت فازها به‌صورت متناسب حفظ می‌شود.
class DataDateSplash extends StatefulWidget {
  const DataDateSplash({super.key, required this.onDone});

  final VoidCallback onDone;

  @override
  State<DataDateSplash> createState() => _DataDateSplashState();
}

class _DataDateSplashState extends State<DataDateSplash>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  );

  bool _finished = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final reduceMotion =
          MediaQuery.maybeOf(context)?.disableAnimations ?? false;
      if (reduceMotion) {
        _controller.duration = const Duration(milliseconds: 450);
      }
      _controller.forward().whenComplete(_finish);
    });
  }

  void _finish() {
    if (_finished || !mounted) return;
    _finished = true;
    _controller.stop();
    widget.onDone();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final t = _controller.value;
        // فاز ۱: پاپ DateTime (۰ تا ۰٫۳۵)
        final popT = (t / .35).clamp(0.0, 1.0);
        final popScale = Curves.elasticOut.transform(popT);
        // فاز ۲: تبدیل به دیتادیت (۰٫۴ تا ۰٫7)
        final morphT = Curves.easeInOutCubic.transform(
          ((t - .4) / .3).clamp(0.0, 1.0),
        );
        // فاز ۳: محو شدن کل اسپلش (۰٫82 تا ۱)
        final fadeT = ((t - .82) / .18).clamp(0.0, 1.0);
        final glow = .35 + .65 * math.sin(t * math.pi).clamp(0.0, 1.0);

        return Material(
          type: MaterialType.transparency,
          child: DefaultTextStyle(
            style: const TextStyle(decoration: TextDecoration.none),
            child: Opacity(
              opacity: 1 - fadeT,
              child: Container(
                color: const Color(0xFF0B0B0D),
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    // هالهٔ لیمویی پشت لوگو
                    Container(
                      width: 300,
                      height: 300,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: RadialGradient(
                          colors: [
                            const Color(
                              0xFFBFE35C,
                            ).withValues(alpha: .28 * glow),
                            Colors.transparent,
                          ],
                        ),
                      ),
                    ),
                    // DateTime در حال پاپ و کوچک‌شدن
                    Opacity(
                      opacity: (1 - morphT).clamp(0.0, 1.0),
                      child: Transform.scale(
                        scale: popScale * (1 - morphT * .35),
                        child: Transform.rotate(
                          angle: (1 - popT) * -.06,
                          child: const Text(
                            'DateTime',
                            key: ValueKey('splash-datetime'),
                            textDirection: TextDirection.ltr,
                            style: TextStyle(
                              fontFamily: 'Vazirmatn',
                              fontSize: 44,
                              fontWeight: FontWeight.w900,
                              letterSpacing: .5,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                    ),
                    // دیتادیت / DataDate با پاپ فنری
                    Opacity(
                      opacity: morphT,
                      child: Transform.scale(
                        scale: .6 + Curves.elasticOut.transform(morphT) * .4,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Text(
                              'دیتادیت',
                              key: ValueKey('splash-datadate-fa'),
                              style: TextStyle(
                                fontFamily: 'Lalezar',
                                fontSize: 64,
                                height: 1.1,
                                color: Color(0xFFBFE35C),
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'DataDate',
                              key: const ValueKey('splash-datadate-en'),
                              textDirection: TextDirection.ltr,
                              style: TextStyle(
                                fontFamily: 'Vazirmatn',
                                fontSize: 20,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 6,
                                color: Colors.white.withValues(alpha: .92),
                              ),
                            ),
                            const SizedBox(height: 14),
                            Container(
                              width: 54,
                              height: 4,
                              decoration: BoxDecoration(
                                color: const Color(0xFFBFE35C),
                                borderRadius: BorderRadius.circular(99),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    // ضربه روی هر جای اسپلش، آن را رد می‌کند.
                    Positioned.fill(
                      child: Semantics(
                        button: true,
                        label: 'رد کردن اسپلش',
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: _finish,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
