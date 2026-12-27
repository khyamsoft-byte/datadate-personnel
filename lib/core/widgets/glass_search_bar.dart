import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import '../../app/theme/app_palette.dart';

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
          child: GlassContainer(
            useOwnLayer: true,
            quality: GlassQuality.premium,
            shape: const LiquidRoundedSuperellipse(borderRadius: 999),
            color: surface.withValues(alpha: .55),
            settings: LiquidGlassSettings(
              glassColor: surface.withValues(alpha: .45),
              blur: 9,
              saturation: 1.3,
              backerColor: surface.withValues(alpha: .55),
            ),
            child: Container(
              height: 56,
              padding: const EdgeInsets.symmetric(horizontal: 18),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                  color: Colors.white.withValues(alpha: dark ? .18 : .65),
                  width: .9,
                ),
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
                    child: child ??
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
    );
    return heroTag == null ? bar : Hero(tag: heroTag!, child: bar);
  }
}
