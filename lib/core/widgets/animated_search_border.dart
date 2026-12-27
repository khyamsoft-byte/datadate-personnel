import 'package:flutter/material.dart';

const _lime = Color(0xFFBFE35C);

/// فقط بوردر پایین سرچ: خط لیمویی با سرعت متوسط از راست به چپ و
/// برگشت از چپ به راست حرکت می‌کند و پیوسته تکرار می‌شود.
class AnimatedSearchBottomBorder extends StatefulWidget {
  const AnimatedSearchBottomBorder({
    super.key,
    required this.child,
    this.borderRadius = 18,
    this.inset = 18,
    this.clipChild = true,
  });

  final Widget child;
  final double borderRadius;
  final double inset;
  final bool clipChild;

  @override
  State<AnimatedSearchBottomBorder> createState() =>
      _AnimatedSearchBottomBorderState();
}

class _AnimatedSearchBottomBorderState extends State<AnimatedSearchBottomBorder>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    // رفت یا برگشت هرکدام حدود ۲٫۶ ثانیه: سرعت متوسط و آرام.
    duration: const Duration(milliseconds: 2600),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.stop();
      _controller.value = .5;
    } else if (!_controller.isAnimating) {
      _controller.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        if (widget.clipChild)
          ClipRRect(
            borderRadius: BorderRadius.circular(widget.borderRadius),
            child: widget.child,
          )
        else
          widget.child,
        Positioned(
          left: widget.inset,
          right: widget.inset,
          bottom: 0,
          height: 3,
          child: IgnorePointer(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final width = constraints.maxWidth;
                final segment = width * .42;
                return AnimatedBuilder(
                  animation: _controller,
                  builder: (context, _) {
                    // شروع از راست، پایان در چپ؛ reverse مسیر برگشت است.
                    final t = Curves.easeInOutCubic.transform(
                      _controller.value,
                    );
                    final right = (width - segment) * t;
                    return Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Positioned(
                          right: right,
                          top: 0,
                          width: segment,
                          height: 3,
                          child: DecoratedBox(
                            key: const ValueKey('animated-search-lime-line'),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(999),
                              gradient: LinearGradient(
                                colors: [
                                  _lime.withValues(alpha: 0),
                                  _lime,
                                  _lime.withValues(alpha: 0),
                                ],
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: _lime.withValues(alpha: .55),
                                  blurRadius: 7,
                                  offset: const Offset(0, -1),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}
