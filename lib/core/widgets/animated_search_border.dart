import 'package:flutter/material.dart';

const _lime = Color(0xFFBFE35C);

/// فقط بوردر پایین سرچ: خط لیمویی هنگام ورود دو بار رفت‌وبرگشت
/// می‌کند (راست به چپ و برگشت) و بعد می‌ایستد و محو می‌شود؛
/// انیمیشن پیوسته نیست تا پیشخوان همیشه درگیر بازکشیدن نباشد.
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
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    // رفت یا برگشت هرکدام حدود ۲٫۶ ثانیه: سرعت متوسط و آرام.
    duration: const Duration(milliseconds: 2600),
  );

  ScrollPosition? _scrollPosition;
  bool _appActive = true;

  /// دو چرخهٔ کامل رفت‌وبرگشت = چهار عبور؛ بعد از آن تمام.
  static const _maxPasses = 4;
  int _passesDone = 0;
  bool _forward = true;
  bool _finished = false;
  bool _removed = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _controller.addStatusListener(_onStatus);
  }

  void _onStatus(AnimationStatus status) {
    if (status != AnimationStatus.completed &&
        status != AnimationStatus.dismissed) {
      return;
    }
    _passesDone++;
    if (_passesDone >= _maxPasses) {
      _finished = true;
      if (mounted) setState(() {});
      return;
    }
    _forward = !_forward;
    _syncAnimation();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _appActive = state == AppLifecycleState.resumed;
    _syncAnimation();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final position = Scrollable.maybeOf(context)?.position;
    if (position != _scrollPosition) {
      _scrollPosition?.removeListener(_syncAnimation);
      _scrollPosition = position;
      _scrollPosition?.addListener(_syncAnimation);
    }
    _syncAnimation();
  }

  /// خط لیمویی افکت تزئینی پیوسته است؛ وقتی سرچ بیرون از دید
  /// اسکرول شده یا اپ در پس‌زمینه است، انیمیشن کاملاً می‌ایستد تا
  /// هیچ فریمی برای چیزی که دیده نمی‌شود کشیده نشود.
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

  void _syncAnimation() {
    if (!mounted || _finished) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.stop();
      _controller.value = .5;
    } else if (_appActive && _onScreen) {
      if (!_controller.isAnimating) {
        // ادامه از همان‌جا که ایستاده؛ با اسکرول دوباره از اول شروع نمی‌شود.
        if (_forward) {
          _controller.forward();
        } else {
          _controller.reverse();
        }
      }
    } else {
      _controller.stop();
    }
  }

  @override
  void dispose() {
    _scrollPosition?.removeListener(_syncAnimation);
    WidgetsBinding.instance.removeObserver(this);
    _controller.removeStatusListener(_onStatus);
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
        if (!_removed)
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
                  // بازکشیدن خط و سایه‌اش از نوار گلس جدا است.
                  return RepaintBoundary(
                    child: AnimatedOpacity(
                      opacity: _finished ? 0 : 1,
                      duration: const Duration(milliseconds: 450),
                      curve: Curves.easeOut,
                      onEnd: () {
                        if (_finished && mounted) {
                          setState(() => _removed = true);
                        }
                      },
                      child: AnimatedBuilder(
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
                                  key: const ValueKey(
                                    'animated-search-lime-line',
                                  ),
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
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
      ],
    );
  }
}
