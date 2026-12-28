import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';

import '../../app/theme/app_palette.dart';
import 'animated_search_border.dart';

const _black = Color(0xFF141416);
const _lime = Color(0xFFBFE35C);
const _limeDeep = Color(0xFF5C7A1E);

/// نوار جستجوی گلس لیکوئید مشترک پیشخوان و صفحهٔ جستجو؛
/// یک ظاهر دقیق در هر دو جا (هیرو بینشان جابه‌جا می‌شود).
class DatadateGlassSearchBar extends StatelessWidget {
  const DatadateGlassSearchBar({
    super.key,
    this.onTap,
    this.child,
    this.trailing,
    this.heroTag = 'global-search-bar',
  });

  final VoidCallback? onTap;

  /// محتوای وسط نوار؛ اگر null باشد متن راهنمای پیش‌فرض می‌آید.
  final Widget? child;
  final Widget? trailing;
  final String? heroTag;

  @override
  Widget build(BuildContext context) {
    final dark = context.pal.isDark;
    final surface = dark ? const Color(0xFF1B1B1F) : Colors.white;
    final bar = Material(
      color: Colors.transparent,
      child: GestureDetector(
        onTap: onTap,
        child: RepaintBoundary(
          // ظاهر گلس با گرادیان/بوردر/برق ساخته می‌شود، بدون شیدر و
          // خواندن پس‌زمینه؛ نوار داخل اسکرول است و شیشهٔ واقعی
          // هر فریم اسکرول را سنگین می‌کرد. حباب ناوبری همچنان
          // شیشهٔ واقعی پکیج است.
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(999),
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color.alphaBlend(
                    Colors.white.withValues(alpha: dark ? .07 : .35),
                    surface.withValues(alpha: .92),
                  ),
                  surface.withValues(alpha: .88),
                ],
              ),
              border: Border.all(
                color: Colors.white.withValues(alpha: dark ? .14 : .65),
                width: .8,
              ),
            ),
            child: AnimatedSearchBottomBorder(
              borderRadius: 999,
              inset: 30,
              clipChild: false,
              child: Container(
                height: 56,
                padding: const EdgeInsets.symmetric(horizontal: 18),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(999),
                  boxShadow: [
                    BoxShadow(
                      color: _black.withValues(alpha: .08),
                      blurRadius: 18,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: const BoxDecoration(
                        color: _black,
                        shape: BoxShape.circle,
                      ),
                      child: const Center(
                        child: HugeIcon(
                          icon: HugeIcons.strokeRoundedSearch01,
                          color: _lime,
                          size: 19,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child:
                          child ??
                          Text(
                            'جستجو در فاکتور، مشتری، کالا، پیگیری…',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13.5,
                              color: context.pal.textMuted,
                            ),
                          ),
                    ),
                    trailing ??
                        const HugeIcon(
                          icon: HugeIcons.strokeRoundedSparkles,
                          color: _limeDeep,
                          size: 18,
                        ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
    return heroTag == null ? bar : Hero(tag: heroTag!, child: bar);
  }
}

/// جستجوی درون‌صفحه‌ای با همان نوار گلس مشترک؛ نتیجه‌ها همان‌جا
/// در همان بخش فیلتر می‌شوند و به صفحهٔ جستجوی سراسری نمی‌رود.
class DatadateInlineGlassSearch extends StatelessWidget {
  const DatadateInlineGlassSearch({
    super.key,
    required this.controller,
    required this.hint,
    required this.onChanged,
  });

  final TextEditingController controller;
  final String hint;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    return DatadateGlassSearchBar(
      heroTag: null,
      trailing: controller.text.isEmpty
          ? null
          : IconButton(
              tooltip: 'پاک کردن',
              onPressed: () {
                controller.clear();
                onChanged('');
              },
              icon: HugeIcon(
                icon: HugeIcons.strokeRoundedCancel01,
                color: pal.textSecondary,
                size: 19,
              ),
            ),
      child: TextField(
        controller: controller,
        textInputAction: TextInputAction.search,
        onChanged: onChanged,
        style: TextStyle(fontSize: 13.5, color: pal.textPrimary),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: TextStyle(fontSize: 13.5, color: pal.textMuted),
          hintMaxLines: 1,
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
          filled: false,
          isDense: true,
        ),
      ),
    );
  }
}
