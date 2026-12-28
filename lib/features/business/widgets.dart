import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart'
    show TextInputFormatter, TextEditingValue;
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import '../../app/theme/app_palette.dart';
import '../../core/responsive/app_shell.dart';
import '../../core/widgets/app_top_bar.dart';
import '../../core/utils/fa_num.dart';
import '../../core/utils/formatters.dart';

/// رنگ‌های ثابت برند ماژول کسب‌وکار.
class BizColors {
  const BizColors._();
  static const black = Color(0xFF141416);

  /// مشکی نیمه‌شفاف هم‌خانوادهٔ کانتینر مرخصی برای سطوح مشکی کوچک.
  static const blackGlass = Color(0xD1141416);
  static const lime = Color(0xFFBFE35C);
  static const limeDeep = Color(0xFF8FB83A);
  static const onLime = Color(0xFF1A2405);
}

TextStyle lalezar(double size, Color color, {double height = 1.2}) => TextStyle(
  fontFamily: 'Lalezar',
  fontSize: size,
  color: color,
  height: height,
);

TextStyle vazir(
  double size,
  Color color, {
  FontWeight weight = FontWeight.w400,
  double height = 1.5,
}) => TextStyle(
  fontFamily: 'Vazirmatn',
  fontSize: size,
  color: color,
  fontWeight: weight,
  height: height,
);

/// تجزیه عدد از ورودی فارسی/لاتین (جداکننده هزارگان و ٫ هم پذیرفته می‌شود).
num parseAmount(String raw) {
  final cleaned = FaNum.toLatin(
    raw,
  ).replaceAll(RegExp(r'[,٬\s]'), '').replaceAll('٫', '.');
  return num.tryParse(cleaned) ?? 0;
}

String amountText(num value) =>
    value == value.roundToDouble() ? '${value.round()}' : '$value';

/// متن مبلغ با جداکنندهٔ هزارگان: ۱۲۵۰۰۰۰ ← 1,250,000
String groupedAmountText(String raw) {
  var cleaned = FaNum.toLatin(raw).replaceAll(RegExp(r'[,٬\s]'), '');
  final negative = cleaned.startsWith('-');
  if (negative) cleaned = cleaned.substring(1);
  cleaned = cleaned.replaceAll('٫', '.');
  final dot = cleaned.indexOf('.');
  var intPart = dot < 0 ? cleaned : cleaned.substring(0, dot);
  final fracPart = dot < 0
      ? ''
      : cleaned.substring(dot + 1).replaceAll('.', '');
  intPart = intPart.replaceAll(RegExp(r'[^0-9]'), '');
  if (intPart.isEmpty && fracPart.isEmpty) return negative ? '-' : '';
  if (intPart.isEmpty) intPart = '0';
  final buffer = StringBuffer(negative ? '-' : '');
  for (var i = 0; i < intPart.length; i++) {
    if (i > 0 && (intPart.length - i) % 3 == 0) buffer.write(',');
    buffer.write(intPart[i]);
  }
  if (dot >= 0) buffer.write('.$fracPart');
  return buffer.toString();
}

/// هنگام تایپ مبلغ، هر سه رقم یک «,» می‌گذارد: 1000000 ← 1,000,000
class ThousandSeparatorFormatter extends TextInputFormatter {
  const ThousandSeparatorFormatter();

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final text = groupedAmountText(newValue.text);
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }
}

void showBizSnack(BuildContext context, String message, {bool error = false}) {
  final pal = context.pal;
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(message, style: vazir(13, Colors.white)),
      backgroundColor: error ? pal.danger : BizColors.blackGlass,
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
  );
}

/// پنل لیکوئید گلس با کش رندر برای هیروها، باکس‌های KPI، خلاصه‌ها،
/// نوار فیلتر/تب و حالت خالی.
///
/// ظاهر شیشه (گرادیان، برق لبه، نوار شکست نور و ریم) یک‌بار با
/// CustomPainter کشیده و داخل RepaintBoundary به‌صورت لایهٔ آماده کش
/// می‌شود؛ هنگام اسکرول همان لایه جابه‌جا می‌شود و هیچ شیدر یا
/// خواندن پس‌زمینه‌ای در هر فریم اتفاق نمی‌افتد. ساخت پنل‌ها هم به
/// لطف لیست‌های تنبل (SliverList.builder) فقط هنگام نزدیک‌شدن به
/// دید انجام می‌شود. شیشهٔ واقعی پکیج فقط روی کروم ثابت/شناور
/// (حباب ناوبری، دکمهٔ +، چرخ تاریخ) می‌ماند تا سرعت حفظ شود.
class GlassPanel extends StatelessWidget {
  const GlassPanel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.radius = 22,
    this.margin,
    this.dark = false,
    this.tint,
  });

  final Widget child;
  final EdgeInsets padding;
  final double radius;
  final EdgeInsets? margin;

  /// گونهٔ تیره برای روی هیروهای مشکی.
  final bool dark;
  final Color? tint;

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final color =
        tint ??
        (dark
            ? BizColors.black.withValues(alpha: .55)
            : (pal.isDark
                  ? Colors.white.withValues(alpha: .08)
                  : Colors.white.withValues(alpha: .62)));
    final backer = dark
        ? BizColors.black.withValues(alpha: .78)
        : (pal.isDark
              ? BizColors.black.withValues(alpha: .82)
              : Colors.white.withValues(alpha: .58));
    final border = BorderRadius.circular(radius);
    return Container(
      margin: margin,
      decoration: BoxDecoration(
        borderRadius: border,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: dark ? .16 : .05),
            blurRadius: 14,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: RepaintBoundary(
        child: CustomPaint(
          painter: _CachedGlassPainter(
            base: Color.alphaBlend(color, backer),
            dark: dark,
            radius: radius,
          ),
          child: ClipRRect(
            borderRadius: border,
            child: Padding(padding: padding, child: child),
          ),
        ),
      ),
    );
  }
}

/// نقاش ایستای سطح گلس؛ خروجی‌اش داخل RepaintBoundary کش می‌شود و
/// فقط با تغییر رنگ/شعاع/تم دوباره کشیده می‌شود، نه در هر فریم.
class _CachedGlassPainter extends CustomPainter {
  const _CachedGlassPainter({
    required this.base,
    required this.dark,
    required this.radius,
  });

  final Color base;
  final bool dark;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final rrect = RRect.fromRectAndRadius(rect, Radius.circular(radius));
    canvas.save();
    canvas.clipRRect(rrect);
    // بدنهٔ شیشه: گرادیان عمودی با روشنایی لبهٔ بالا.
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color.alphaBlend(
              Colors.white.withValues(alpha: dark ? .10 : .22),
              base,
            ),
            base,
            Color.alphaBlend(
              Colors.black.withValues(alpha: dark ? .22 : .05),
              base,
            ),
          ],
          stops: const [0, .45, 1],
        ).createShader(rect),
    );
    // نوار شکست نور مورب، مثل برق لنز لیکوئید گلس.
    final streak = Path()
      ..moveTo(size.width * .08, 0)
      ..lineTo(size.width * .52, 0)
      ..lineTo(size.width * .30, size.height)
      ..lineTo(-size.width * .08, size.height)
      ..close();
    canvas.drawPath(
      streak,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [
            Colors.white.withValues(alpha: 0),
            Colors.white.withValues(alpha: dark ? .035 : .07),
            Colors.white.withValues(alpha: 0),
          ],
        ).createShader(rect),
    );
    // برق نرم بالای سطح.
    canvas.drawRect(
      Rect.fromLTWH(0, 0, size.width, size.height * .38),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.white.withValues(alpha: dark ? .08 : .16),
            Colors.white.withValues(alpha: 0),
          ],
        ).createShader(rect),
    );
    canvas.restore();
    // ریم: بوردر ظریف + خط برق لبهٔ بالا.
    canvas.drawRRect(
      rrect.deflate(.4),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = .8
        ..color = Colors.white.withValues(alpha: dark ? .16 : .42),
    );
    final rim = RRect.fromRectAndRadius(
      Rect.fromLTWH(radius * .6, .8, size.width - radius * 1.2, 1.2),
      const Radius.circular(999),
    );
    canvas.drawRRect(
      rim,
      Paint()
        ..shader = LinearGradient(
          colors: [
            Colors.white.withValues(alpha: 0),
            Colors.white.withValues(alpha: dark ? .38 : .65),
            Colors.white.withValues(alpha: 0),
          ],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(_CachedGlassPainter old) =>
      old.base != base || old.dark != dark || old.radius != radius;
}

/// کانتینر مشکی هم‌سبک کانتینر بخش مرخصی: گرادیان تیرهٔ سبز‌مشکی
/// (#232B12 تا مشکی) با لایهٔ شیشه‌ای تیرهٔ لیکوئید گلس روی آن؛
/// مبنای همهٔ کانتینرهای مشکی اپ (هیروها، پیشخوان، خلاصه‌ها).
class BlackGlassContainer extends StatelessWidget {
  const BlackGlassContainer({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(18),
    this.radius = 26,
  });

  final Widget child;
  final EdgeInsets padding;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: [Color(0xFF232B12), BizColors.black, BizColors.black],
        ),
        borderRadius: BorderRadius.circular(radius),
      ),
      child: GlassPanel(
        dark: true,
        radius: radius,
        padding: padding,
        child: child,
      ),
    );
  }
}

/// دایرهٔ شیشه‌ای شفاف کنار کانتینر مشکی؛ از حباب ناوبری هم شفاف‌تر
/// (ته‌رنگ سفید بسیار کم) با بوردر و برق لبهٔ ظریف.
class ClearGlassCircle extends StatelessWidget {
  const ClearGlassCircle({super.key, required this.child, this.size = 96});

  final Widget child;
  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: GlassContainer(
        useOwnLayer: true,
        quality: GlassQuality.standard,
        shape: LiquidRoundedSuperellipse(borderRadius: size / 2),
        color: Colors.white.withValues(alpha: .05),
        settings: LiquidGlassSettings.ios27Clear,
        child: Container(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: Colors.white.withValues(alpha: .03),
            border: Border.all(
              color: Colors.white.withValues(alpha: .30),
              width: .8,
            ),
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              Positioned(
                top: 5,
                child: IgnorePointer(
                  child: Container(
                    height: 7,
                    width: size * .42,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(999),
                      gradient: LinearGradient(
                        colors: [
                          Colors.white.withValues(alpha: 0),
                          Colors.white.withValues(alpha: .45),
                          Colors.white.withValues(alpha: 0),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              child,
            ],
          ),
        ),
      ),
    );
  }
}

/// کارت ساده هماهنگ با پالت (برای لیست‌های بلند، سبک‌تر از شیشه).
class BizCard extends StatelessWidget {
  const BizCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.onTap,
    this.radius = 20,
    this.glass = false,
  });

  final Widget child;
  final EdgeInsets padding;
  final VoidCallback? onTap;
  final double radius;

  /// سطح لیکوئید گلس؛ برای باکس‌های خلاصه/KPI (نه ردیف‌های لیست بلند).
  final bool glass;

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    if (glass) {
      final panel = GlassPanel(padding: padding, radius: radius, child: child);
      if (onTap == null) return panel;
      return InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(radius),
        child: panel,
      );
    }
    final card = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: pal.surface,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: pal.border),
      ),
      child: child,
    );
    if (onTap == null) return card;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(radius),
      child: card,
    );
  }
}

/// هدر مشکی لیکوئید گلس هم‌سبک قرص ناوبری، با تأکید لایم.
class BizHero extends StatelessWidget {
  const BizHero({
    super.key,
    required this.title,
    this.subtitle,
    this.trailing,
    this.child,
  });

  final String title;
  final String? subtitle;
  final Widget? trailing;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    return BlackGlassContainer(
      radius: 28,
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 5,
                height: 38,
                decoration: BoxDecoration(
                  color: BizColors.lime,
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: lalezar(24, Colors.white)),
                    if (subtitle != null)
                      Text(
                        subtitle!,
                        style: vazir(12.5, Colors.white.withValues(alpha: .65)),
                      ),
                  ],
                ),
              ),
              ?trailing,
            ],
          ),
          if (child != null) ...[const SizedBox(height: 16), child!],
        ],
      ),
    );
  }
}

/// اسکلت صفحه: پس‌زمینه پالت، هدر با دکمه بازگشت و عنوان لاله‌زار.
class BizScaffold extends StatelessWidget {
  const BizScaffold({
    super.key,
    required this.title,
    required this.body,
    this.actions = const [],
    this.floatingActionButton,
    this.floatingActionButtonLocation,
    this.showBackButton = true,
    this.hideAppBar = false,
  });

  final String title;
  final Widget body;
  final List<Widget> actions;
  final Widget? floatingActionButton;
  final FloatingActionButtonLocation? floatingActionButtonLocation;
  final bool showBackButton;

  /// پنهان‌شدن اپ‌بار با اسکرول رو به پایین (بخش فاکتورها).
  final bool hideAppBar;

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    return Scaffold(
      // شفاف: پس‌زمینه را پوسته می‌دهد تا پشت ناوبری هیچ کانتینر/
      // اسکفولد سفیدی نباشد و فقط بلوری گرادیانی دیده شود.
      backgroundColor: Colors.transparent,
      floatingActionButton: floatingActionButton,
      floatingActionButtonLocation: floatingActionButtonLocation,
      body: Column(
        children: [
          // ترتیب ثابت اپ‌بار در RTL: منو، عنوان، آیکون‌ها گوشهٔ چپ.
          // با اسکرول رو به پایین اپ‌بار بالا می‌رود و غیب می‌شود.
          AnimatedSize(
            duration: const Duration(milliseconds: 320),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: hideAppBar
                ? const SizedBox(width: double.infinity, height: 0)
                : AppBarGlassSurface(
                    child: SafeArea(
                      bottom: false,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                        child: Row(
                          children: [
                            if (ShellMenuScope.maybeOf(context)?.isMobile ??
                                false) ...[
                              AppBarMenuButton(
                                onTap: () => ShellMenuScope.maybeOf(
                                  context,
                                )?.openDrawer(),
                              ),
                              const SizedBox(width: 12),
                            ],
                            Expanded(
                              child: Text(
                                title,
                                style: lalezar(22, pal.textPrimary),
                              ),
                            ),
                            ...actions,
                            if (showBackButton && context.canPop())
                              IconButton(
                                tooltip: 'بازگشت',
                                onPressed: () => context.pop(),
                                icon: HugeIcon(
                                  icon: HugeIcons.strokeRoundedArrowRight01,
                                  color: pal.textPrimary,
                                  size: 22,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
          ),
          Expanded(child: body),
        ],
      ),
    );
  }
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key, this.action});
  final String text;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 18, bottom: 10),
      child: GlassPanel(
        radius: 16,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Row(
          children: [
            Container(
              width: 4,
              height: 20,
              decoration: BoxDecoration(
                color: BizColors.lime,
                borderRadius: BorderRadius.circular(99),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(text, style: lalezar(17, context.pal.textPrimary)),
            ),
            ?action,
          ],
        ),
      ),
    );
  }
}

/// شمارنده متحرک با ارقام فارسی.
class CounterText extends StatelessWidget {
  const CounterText({
    super.key,
    required this.value,
    this.money = false,
    this.style,
  });

  final num value;
  final bool money;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: value.toDouble()),
      duration: const Duration(milliseconds: 800),
      curve: Curves.easeOutCubic,
      builder: (_, v, _) => Text(
        money ? Fmt.money(v) : FaNum.ofInt(v.round()),
        style: style ?? lalezar(20, context.pal.textPrimary),
      ),
    );
  }
}

class BizChip extends StatelessWidget {
  const BizChip({
    super.key,
    required this.label,
    required this.color,
    this.selected = false,
    this.onTap,
    this.icon,
  });

  final String label;
  final Color color;
  final bool selected;
  final VoidCallback? onTap;

  /// آیکون اختصاصی چیپ (HugeIcons).
  final List<List<dynamic>>? icon;

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final chip = Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: selected ? BizColors.lime : color.withValues(alpha: .14),
        borderRadius: BorderRadius.circular(99),
        border: Border.all(
          color: selected ? BizColors.lime : color.withValues(alpha: .4),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            HugeIcon(
              icon: icon!,
              size: 15,
              color: selected
                  ? BizColors.onLime
                  : (pal.isDark ? color : pal.textPrimary),
            ),
            const SizedBox(width: 5),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: vazir(
                12,
                selected
                    ? BizColors.onLime
                    : (pal.isDark ? color : pal.textPrimary),
                weight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
    if (onTap == null) return chip;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(99),
      child: chip,
    );
  }
}

class BizButton extends StatelessWidget {
  const BizButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.dark = false,
    this.expand = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final List<List<dynamic>>? icon;
  final bool dark;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final fg = dark ? BizColors.lime : BizColors.onLime;
    final button = FilledButton.icon(
      onPressed: onPressed,
      style: FilledButton.styleFrom(
        backgroundColor: dark ? BizColors.blackGlass : BizColors.lime,
        foregroundColor: fg,
        disabledBackgroundColor: context.pal.border,
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      icon: icon == null
          ? const SizedBox.shrink()
          : HugeIcon(icon: icon!, color: fg, size: 19),
      label: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: vazir(14, fg, weight: FontWeight.w800),
      ),
    );
    return expand ? SizedBox(width: double.infinity, child: button) : button;
  }
}

class BizTextField extends StatefulWidget {
  const BizTextField({
    super.key,
    required this.controller,
    required this.label,
    this.hint,
    this.keyboardType,
    this.maxLines = 1,
    this.onChanged,
    this.suffix,
    this.suffixIcon,
    this.obscure = false,
    this.focusNode,
    this.textInputAction,
    this.onSubmitted,
    this.autofocus = false,
  });

  final TextEditingController controller;
  final String label;
  final String? hint;
  final TextInputType? keyboardType;
  final int maxLines;
  final ValueChanged<String>? onChanged;
  final String? suffix;
  final Widget? suffixIcon;
  final bool obscure;
  final FocusNode? focusNode;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onSubmitted;
  final bool autofocus;

  @override
  State<BizTextField> createState() => _BizTextFieldState();
}

class _BizTextFieldState extends State<BizTextField> {
  /// فیلدهای مبلغی (پسوند تومان) جداکنندهٔ هزارگان می‌گیرند.
  bool get _grouped => widget.suffix == 'تومان';

  @override
  void initState() {
    super.initState();
    if (_grouped && widget.controller.text.isNotEmpty) {
      final grouped = groupedAmountText(widget.controller.text);
      if (grouped != widget.controller.text) {
        widget.controller.value = TextEditingValue(
          text: grouped,
          selection: TextSelection.collapsed(offset: grouped.length),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final label = widget.label;
    final controller = widget.controller;
    final focusNode = widget.focusNode;
    final autofocus = widget.autofocus;
    final textInputAction = widget.textInputAction;
    final onSubmitted = widget.onSubmitted;
    final keyboardType = widget.keyboardType;
    final maxLines = widget.maxLines;
    final obscure = widget.obscure;
    final onChanged = widget.onChanged;
    final hint = widget.hint;
    final suffix = widget.suffix;
    final suffixIcon = widget.suffixIcon;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 6, right: 4),
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: vazir(13, pal.textSecondary, weight: FontWeight.w700),
            ),
          ),
          TextField(
            controller: controller,
            focusNode: focusNode,
            autofocus: autofocus,
            textInputAction: textInputAction,
            onSubmitted: onSubmitted,
            keyboardType: keyboardType,
            maxLines: maxLines,
            obscureText: obscure,
            onChanged: onChanged,
            inputFormatters: _grouped
                ? const [ThousandSeparatorFormatter()]
                : null,
            style: vazir(14, pal.textPrimary),
            decoration: InputDecoration(
              hintText: hint,
              hintMaxLines: 1,
              suffixText: suffix,
              suffixIcon: suffixIcon,
              labelStyle: vazir(13, pal.textSecondary),
              hintStyle: vazir(13, pal.textMuted),
              suffixStyle: vazir(12, pal.textMuted),
              filled: true,
              fillColor: pal.surface,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide(color: pal.border),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide(color: pal.border),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: const BorderSide(
                  color: BizColors.limeDeep,
                  width: 1.6,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// وضعیت خالی با تصویر SVG درون‌خطی (مشکی/لایم).
class EmptyStateSvg extends StatelessWidget {
  const EmptyStateSvg({
    super.key,
    required this.title,
    this.message,
    this.actionLabel,
    this.onAction,
  });

  final String title;
  final String? message;
  final String? actionLabel;
  final VoidCallback? onAction;

  static const _svg = '''
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 220 160">
  <rect x="45" y="18" width="130" height="124" rx="18" fill="#141416"/>
  <rect x="45" y="18" width="130" height="30" rx="15" fill="#BFE35C"/>
  <circle cx="70" cy="33" r="7" fill="#141416"/>
  <rect x="86" y="28" width="58" height="10" rx="5" fill="#141416" opacity="0.55"/>
  <rect x="65" y="66" width="90" height="9" rx="4.5" fill="#FFFFFF" opacity="0.85"/>
  <rect x="65" y="86" width="66" height="9" rx="4.5" fill="#FFFFFF" opacity="0.45"/>
  <rect x="65" y="106" width="78" height="9" rx="4.5" fill="#BFE35C" opacity="0.9"/>
  <circle cx="168" cy="122" r="24" fill="#BFE35C"/>
  <path d="M168 110v24M156 122h24" stroke="#141416" stroke-width="6" stroke-linecap="round"/>
</svg>''';

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    return Center(
      child: GlassPanel(
        margin: const EdgeInsets.all(16),
        padding: const EdgeInsets.all(28),
        radius: 26,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SvgPicture.string(_svg, width: 190, height: 138),
              const SizedBox(height: 14),
              Text(
                title,
                style: lalezar(19, pal.textPrimary),
                textAlign: TextAlign.center,
              ),
              if (message != null) ...[
                const SizedBox(height: 6),
                Text(
                  message!,
                  style: vazir(13, pal.textSecondary),
                  textAlign: TextAlign.center,
                ),
              ],
              if (actionLabel != null && onAction != null) ...[
                const SizedBox(height: 16),
                BizButton(
                  label: actionLabel!,
                  icon: HugeIcons.strokeRoundedAdd01,
                  onPressed: onAction,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// تصویر از data URL/base64 یا لینک http؛ در صورت نامعتبر بودن null.
ImageProvider? bizImageProvider(String? source) {
  if (source == null || source.trim().isEmpty) return null;
  final s = source.trim();
  if (s.startsWith('http://') || s.startsWith('https://'))
    return NetworkImage(s);
  final bytes = bizImageBytes(s);
  return bytes == null ? null : MemoryImage(bytes);
}

Uint8List? bizImageBytes(String? source) {
  if (source == null || source.trim().isEmpty) return null;
  var s = source.trim();
  final comma = s.indexOf(',');
  if (s.startsWith('data:') && comma >= 0) s = s.substring(comma + 1);
  try {
    return base64Decode(s);
  } catch (_) {
    return null;
  }
}

/// محو شیشه‌ای ساده برای روی هدرهای تیره.
class FrostedBox extends StatelessWidget {
  const FrostedBox({super.key, required this.child, this.radius = 18});
  final Widget child;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: .1),
            borderRadius: BorderRadius.circular(radius),
            border: Border.all(color: Colors.white.withValues(alpha: .18)),
          ),
          child: child,
        ),
      ),
    );
  }
}

/// آیکون سه‌بعدی برند (assets/icons3d) برای هدرها و حالت‌های خالی.
class Biz3dIcon extends StatelessWidget {
  const Biz3dIcon(this.name, {super.key, this.size = 84});
  final String name;
  final double size;

  @override
  Widget build(BuildContext context) => Image.asset(
    'assets/icons3d/$name.webp',
    width: size,
    height: size,
    cacheWidth: size.isFinite && size > 0 ? (size * 2).round() : null,
    cacheHeight: size.isFinite && size > 0 ? (size * 2).round() : null,
    fit: BoxFit.contain,
    errorBuilder: (_, _, _) => const SizedBox.shrink(),
  );
}

/// حالت خالی طراحی‌شده با آیکون سه‌بعدی + عنوان/توضیح فارسی + اقدام.
class BizEmptyState extends StatelessWidget {
  const BizEmptyState({
    super.key,
    required this.icon3d,
    required this.title,
    this.message,
    this.actionLabel,
    this.onAction,
  });

  final String icon3d, title;
  final String? message, actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    return Center(
      child: GlassPanel(
        margin: const EdgeInsets.all(16),
        padding: const EdgeInsets.all(28),
        radius: 26,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Biz3dIcon(icon3d, size: 96),
              const SizedBox(height: 12),
              Text(
                title,
                style: lalezar(19, pal.textPrimary),
                textAlign: TextAlign.center,
              ),
              if (message != null) ...[
                const SizedBox(height: 6),
                Text(
                  message!,
                  style: vazir(13, pal.textSecondary),
                  textAlign: TextAlign.center,
                ),
              ],
              if (actionLabel != null && onAction != null) ...[
                const SizedBox(height: 16),
                BizButton(
                  label: actionLabel!,
                  icon: HugeIcons.strokeRoundedAdd01,
                  onPressed: onAction,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// اسکلتون بارگذاری لیست‌ها.
class BizSkeletonList extends StatelessWidget {
  const BizSkeletonList({super.key, this.count = 4});
  final int count;

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: count,
      separatorBuilder: (_, _) => const SizedBox(height: 12),
      itemBuilder: (_, _) => Container(
        height: 92,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: pal.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: pal.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _bar(pal, 140, 16),
            const SizedBox(height: 10),
            _bar(pal, 220, 12),
            const SizedBox(height: 8),
            _bar(pal, 90, 12),
          ],
        ),
      ),
    );
  }

  Widget _bar(AppPalette pal, double width, double height) => Container(
    width: width,
    height: height,
    decoration: BoxDecoration(
      color: pal.border.withValues(alpha: .55),
      borderRadius: BorderRadius.circular(99),
    ),
  );
}

/// خطای فارسی دوستانه با دکمه تلاش مجدد.
class BizErrorRetry extends StatelessWidget {
  const BizErrorRetry({
    super.key,
    required this.message,
    required this.onRetry,
    this.title = 'مشکلی پیش آمد',
  });

  final String title, message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    return BizCard(
      child: Row(
        children: [
          HugeIcon(
            icon: HugeIcons.strokeRoundedAlert02,
            color: pal.danger,
            size: 26,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: vazir(14, pal.textPrimary, weight: FontWeight.w800),
                ),
                Text(message, style: vazir(12.5, pal.textSecondary)),
              ],
            ),
          ),
          BizButton(
            label: 'تلاش مجدد',
            icon: HugeIcons.strokeRoundedRefresh,
            onPressed: onRetry,
          ),
        ],
      ),
    );
  }
}

/// بنر اطلاع‌رسانی آفلاین/محلی بودن داده‌ها.
class BizOfflineBanner extends StatelessWidget {
  const BizOfflineBanner({super.key, this.message});
  final String? message;

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    return GlassPanel(
      dark: true,
      radius: 16,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(
        children: [
          const HugeIcon(
            icon: HugeIcons.strokeRoundedWifiOff01,
            color: BizColors.lime,
            size: 19,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message ??
                  'داده‌های این بخش روی همین دستگاه ذخیره می‌شود و بدون اینترنت هم در دسترس است.',
              style: vazir(12, Colors.white.withValues(alpha: .85)),
            ),
          ),
          Text(
            'آفلاین',
            style: vazir(11, BizColors.lime, weight: FontWeight.w800),
          ),
          const SizedBox(width: 2),
          Text('', style: vazir(1, pal.textMuted)),
        ],
      ),
    );
  }
}

/// ورود پلکانی کارت‌ها/ردیف‌ها؛ فقط transform و opacity، با احترام به
/// تنظیم کاهش حرکت سیستم (MediaQuery.disableAnimations).
class StaggeredEntrance extends StatelessWidget {
  const StaggeredEntrance({
    super.key,
    required this.index,
    required this.child,
  });

  final int index;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    final delay = (index.clamp(0, 12)) * 45;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: 420 + delay),
      curve: Curves.easeOutCubic,
      builder: (_, t, child) {
        final local = ((t * (420 + delay) - delay) / 420).clamp(0.0, 1.0);
        return Opacity(
          opacity: local,
          child: Transform.translate(
            offset: Offset(0, 18 * (1 - local)),
            child: child,
          ),
        );
      },
      child: child,
    );
  }
}

/// بازخورد فشردن با مقیاس ملایم (transform only).
class PressableScale extends StatefulWidget {
  const PressableScale({super.key, required this.child, this.onTap});

  final Widget child;
  final VoidCallback? onTap;

  @override
  State<PressableScale> createState() => _PressableScaleState();
}

class _PressableScaleState extends State<PressableScale> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    return GestureDetector(
      onTap: widget.onTap,
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) => setState(() => _pressed = false),
      onTapCancel: () => setState(() => _pressed = false),
      child: AnimatedScale(
        scale: _pressed && !reduced ? 0.97 : 1,
        duration: const Duration(milliseconds: 130),
        curve: Curves.easeOut,
        child: widget.child,
      ),
    );
  }
}

/// متن چپ‌به‌راست (شبا، ایمیل، کد، شماره) داخل چیدمان راست‌به‌چپ.
class LtrText extends StatelessWidget {
  const LtrText(this.text, {super.key, this.style});
  final String text;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.ltr,
    child: Text(text, style: style, textAlign: TextAlign.left),
  );
}

/// چیپ تگ رنگی (مشتری/فاکتور): نقطهٔ رنگی + برچسب؛ انتخاب‌شده مشکی.
class TagChip extends StatelessWidget {
  const TagChip({
    super.key,
    required this.label,
    required this.colorValue,
    this.selected = false,
    this.onTap,
    this.showDot = true,
  });

  final String label;
  final int colorValue;
  final bool selected;
  final VoidCallback? onTap;
  final bool showDot;

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final color = Color(colorValue);
    final chip = Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: selected ? BizColors.blackGlass : color.withValues(alpha: .13),
        borderRadius: BorderRadius.circular(99),
        border: Border.all(
          color: selected
              ? Colors.white.withValues(alpha: .14)
              : color.withValues(alpha: .45),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (showDot) ...[
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            const SizedBox(width: 6),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: vazir(
                12,
                selected ? BizColors.lime : pal.textPrimary,
                weight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
    if (onTap == null) return chip;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(99),
      child: chip,
    );
  }
}

/// فیلتر چیپی افقی قابل اسکرول (مثل کانسپت مرحلهٔ ۲).
class ChipFilterRow extends StatelessWidget {
  const ChipFilterRow({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => GlassPanel(
    radius: 99,
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
    child: SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) const SizedBox(width: 8),
            children[i],
          ],
        ],
      ),
    ),
  );
}

/// دراپ‌داون هم‌سبک با فیلدهای کسب‌وکار (گلس/گرد، راست‌چین).
class BizDropdown<T> extends StatelessWidget {
  const BizDropdown({
    super.key,
    required this.label,
    required this.value,
    required this.items,
    required this.onChanged,
  });

  final String label;
  final T value;
  final List<DropdownMenuItem<T>> items;
  final ValueChanged<T?> onChanged;

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: DropdownButtonFormField<T>(
        initialValue: value,
        isExpanded: true,
        decoration: InputDecoration(
          labelText: label,
          labelStyle: vazir(13, pal.textSecondary),
          filled: true,
          fillColor: pal.surface,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: BorderSide(color: pal.border),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: BorderSide(color: pal.border),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: const BorderSide(color: BizColors.limeDeep, width: 1.6),
          ),
        ),
        style: vazir(13.5, pal.textPrimary),
        items: items,
        onChanged: onChanged,
      ),
    );
  }
}

/// انتخاب واحد شمارش از فهرست واحدها (پیش‌فرض + سفارشی).
/// اگر مقدار فعلی در فهرست نباشد (داده قدیمی) به فهرست اضافه می‌شود.
class UnitDropdown extends StatelessWidget {
  const UnitDropdown({
    super.key,
    required this.value,
    required this.units,
    required this.onChanged,
    this.label = 'واحد شمارش',
  });

  final String value;
  final List<String> units;
  final ValueChanged<String> onChanged;
  final String label;

  @override
  Widget build(BuildContext context) {
    final all = units.contains(value) ? units : [value, ...units];
    return BizDropdown<String>(
      label: label,
      value: value,
      items: [
        for (final unit in all)
          DropdownMenuItem<String>(value: unit, child: Text(unit)),
      ],
      onChanged: (v) {
        if (v != null) onChanged(v);
      },
    );
  }
}
