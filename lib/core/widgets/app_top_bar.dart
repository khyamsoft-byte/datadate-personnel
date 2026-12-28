import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import '../../app/theme/app_palette.dart';
import '../responsive/app_shell.dart';
import 'app_buttons.dart';
import 'badges.dart';

/// سطح اپ‌بار: لبه‌های بالا صاف و چسبیده به بالای صفحه، گوشه‌های پایین
/// گرد، شیشهٔ شفاف لیکوئید گلس؛ مبنای اپ‌بار همهٔ بخش‌ها
/// (تنظیمات، فاکتورها، پرسنل، فاکتور جدید، پروفایل کسب‌وکار).
class AppBarGlassSurface extends StatelessWidget {
  const AppBarGlassSurface({super.key, required this.child});

  final Widget child;

  static const double bottomRadius = 28;

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final tint = pal.isDark
        ? Colors.white.withValues(alpha: 0.06)
        : Colors.white.withValues(alpha: 0.22);
    return RepaintBoundary(
      child: GlassContainer(
        useOwnLayer: true,
        quality: GlassQuality.standard,
        width: double.infinity,
        color: tint,
        settings: LiquidGlassSettings(
          glassColor: tint,
          blur: 10,
          saturation: 1.2,
          backerColor: pal.isDark
              ? const Color(0xFF141416).withValues(alpha: 0.42)
              : Colors.white.withValues(alpha: 0.16),
        ),
        shape: const LiquidVerticalRoundedSuperellipse(
          topRadius: 0,
          bottomRadius: bottomRadius,
        ),
        child: Container(
          decoration: BoxDecoration(
            color: tint,
            border: Border(
              bottom: BorderSide(
                color: Colors.white.withValues(alpha: 0.35),
                width: 0.8,
              ),
            ),
            borderRadius: const BorderRadius.vertical(
              bottom: Radius.circular(bottomRadius),
            ),
          ),
          child: child,
        ),
      ),
    );
  }
}

/// دکمهٔ منوی اپ‌بار: کانتینر مشکی لیکوئید گلس با آیکون لیمویی،
/// یکدست در همهٔ بخش‌ها (از جمله تنظیمات).
class AppBarMenuButton extends StatelessWidget {
  const AppBarMenuButton({super.key, required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'منو',
      child: GestureDetector(
        onTap: onTap,
        child: SizedBox(
          width: 44,
          height: 44,
          child: GlassContainer(
            useOwnLayer: true,
            quality: GlassQuality.standard,
            shape: const LiquidRoundedSuperellipse(borderRadius: 22),
            color: const Color(0xFF141416).withValues(alpha: 0.88),
            settings: LiquidGlassSettings(
              glassColor: const Color(0xFF141416).withValues(alpha: 0.88),
              blur: 6,
              saturation: 1.15,
              backerColor: const Color(0xFF141416).withValues(alpha: 0.92),
            ),
            child: Container(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: const LinearGradient(
                  begin: Alignment.topRight,
                  end: Alignment.bottomLeft,
                  colors: [
                    Color(0xFF232B12),
                    Color(0xFF141416),
                    Color(0xFF141416),
                  ],
                ),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.22),
                  width: 0.8,
                ),
              ),
              child: const Center(
                child: HugeIcon(
                  icon: HugeIcons.strokeRoundedMenu01,
                  color: Color(0xFFBFE35C),
                  size: 22,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// نوار بالای صفحه؛ دو حالت: لوگوی دیتادیت و عنوان ساده.
class AppTopBar extends StatelessWidget {
  const AppTopBar({
    super.key,
    this.title,
    this.subtitle,
    this.showLogo = false,
    this.onClose,
    this.onBell,
    this.onSearch,
    this.onProfile,
    this.hasNotification = true,
    this.leading,
    this.actions = const [],
    this.onMenu,
    this.centerTitle = false,
    this.bottom,
  });

  final String? title;
  final String? subtitle;
  final bool showLogo;
  final VoidCallback? onClose;
  final VoidCallback? onBell;
  final VoidCallback? onSearch;
  final VoidCallback? onProfile;
  final bool hasNotification;
  final Widget? leading;
  final List<Widget> actions;
  final VoidCallback? onMenu;
  final bool centerTitle;
  final Widget? bottom;

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final compactLogoHeader = MediaQuery.sizeOf(context).width < 400;
    final narrowHeader = MediaQuery.sizeOf(context).width < 360;
    return AppBarGlassSurface(
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            narrowHeader ? 12 : 14,
            8,
            narrowHeader ? 12 : 14,
            10,
          ),
          child: Column(
            children: [
              if (showLogo)
                Row(
                  children: [
                    if (onMenu != null ||
                        (ShellMenuScope.maybeOf(context)?.isMobile ??
                            false)) ...[
                      AppBarMenuButton(
                        onTap:
                            onMenu ??
                            () => ShellMenuScope.maybeOf(context)?.openDrawer(),
                      ),
                      const SizedBox(width: 10),
                    ],
                    const _DataDateLogo(),
                    const Spacer(),
                    if (onSearch != null && !narrowHeader) ...[
                      HugeIconCircleButton(
                        icon: HugeIcons.strokeRoundedSearch01,
                        size: 30,
                        tooltip: 'جست‌وجوی سراسری',
                        onTap: onSearch,
                      ),
                    ],
                    if (!compactLogoHeader) ...actions,
                    if (!compactLogoHeader && actions.isNotEmpty)
                      const SizedBox(width: 8),
                    if (onBell != null) ...[
                      CircleIconButton(
                        icon: HugeIcons.strokeRoundedNotification01,
                        size: 40,
                        badge: hasNotification,
                        onTap: onBell,
                      ),
                      const SizedBox(width: 8),
                    ],
                    if (onProfile != null)
                      GestureDetector(
                        onTap: onProfile,
                        child: Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: pal.surfaceAlt,
                            border: Border.all(color: pal.borderStrong),
                          ),
                          child: HugeIcon(
                            icon: HugeIcons.strokeRoundedUser,
                            size: 20,
                            color: pal.textSecondary,
                          ),
                        ),
                      ),
                  ],
                )
              else
                Row(
                  children: [
                    // ترتیب ثابت RTL: منو، عنوان، آیکون‌ها گوشهٔ چپ.
                    if (onMenu != null ||
                        (ShellMenuScope.maybeOf(context)?.isMobile ??
                            false)) ...[
                      AppBarMenuButton(
                        onTap:
                            onMenu ??
                            () => ShellMenuScope.maybeOf(context)?.openDrawer(),
                      ),
                      const SizedBox(width: 10),
                    ],
                    if (title != null)
                      Expanded(
                        child: Column(
                          crossAxisAlignment: centerTitle
                              ? CrossAxisAlignment.center
                              : CrossAxisAlignment.start,
                          children: [
                            Text(
                              title!,
                              style: TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                                color: pal.textPrimary,
                              ),
                            ),
                            if (subtitle != null)
                              Padding(
                                padding: const EdgeInsets.only(top: 2),
                                child: Text(
                                  subtitle!,
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w500,
                                    color: pal.textMuted,
                                    letterSpacing: 0.4,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      )
                    else
                      const Spacer(),
                    if (leading != null) leading!,
                    ...actions,
                    if (actions.isNotEmpty) const SizedBox(width: 8),
                    if (onSearch != null) ...[
                      HugeIconCircleButton(
                        icon: HugeIcons.strokeRoundedSearch01,
                        size: 30,
                        tooltip: 'جست‌وجوی سراسری',
                        onTap: onSearch,
                      ),
                    ],
                    if (onBell != null) ...[
                      CircleIconButton(
                        icon: HugeIcons.strokeRoundedNotification01,
                        size: 40,
                        badge: hasNotification,
                        onTap: onBell,
                      ),
                      const SizedBox(width: 8),
                    ],
                    if (onProfile != null)
                      GestureDetector(
                        onTap: onProfile,
                        child: Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: pal.surfaceAlt,
                            border: Border.all(color: pal.borderStrong),
                          ),
                          child: HugeIcon(
                            icon: HugeIcons.strokeRoundedUser,
                            size: 20,
                            color: pal.textSecondary,
                          ),
                        ),
                      ),
                  ],
                ),
              if (bottom != null) ...[const SizedBox(height: 10), bottom!],
            ],
          ),
        ),
      ),
    );
  }
}

/// لوگوی متنی برند دیتادیت در نوار بالای برنامه.
class _DataDateLogo extends StatelessWidget {
  const _DataDateLogo();

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    return Semantics(
      label: 'دیتادیت DataDate',
      header: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 34,
            height: 34,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: const Color(0xFFBFE35C),
              borderRadius: BorderRadius.circular(11),
            ),
            child: const Text(
              'د',
              style: TextStyle(
                fontFamily: 'Lalezar',
                fontSize: 19,
                height: 1,
                color: Color(0xFF141416),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'دیتادیت',
                style: TextStyle(
                  fontFamily: 'Lalezar',
                  fontSize: 17,
                  height: 1.05,
                  color: pal.brandTitle,
                ),
              ),
              Text(
                'DataDate',
                textDirection: TextDirection.ltr,
                style: TextStyle(
                  fontSize: 9,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 2.2,
                  color: pal.textMuted,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// سربرگ صفحه در حالت دسکتاپ/تبلت (عنوان بزرگ + توضیح + اقدامات).
class DesktopPageHeader extends StatelessWidget {
  const DesktopPageHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.actions = const [],
    this.icon,
  });

  final String title;
  final String? subtitle;
  final List<Widget> actions;
  final List<List<dynamic>>? icon;

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final heading = Row(
      children: [
        if (icon != null) ...[
          IconTile(icon: icon!, color: pal.primaryBright, size: 42),
          const SizedBox(width: 12),
        ],
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: pal.textPrimary,
                ),
              ),
              if (subtitle != null)
                Padding(
                  padding: const EdgeInsets.only(top: 3),
                  child: Text(
                    subtitle!,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12, color: pal.textMuted),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
    final actionRow = Wrap(
      spacing: 8,
      runSpacing: 8,
      alignment: WrapAlignment.end,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: actions,
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 620) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              heading,
              if (actions.isNotEmpty) ...[
                const SizedBox(height: 12),
                actionRow,
              ],
            ],
          );
        }
        return Row(
          children: [
            Expanded(child: heading),
            if (actions.isNotEmpty) ...[const SizedBox(width: 12), actionRow],
          ],
        );
      },
    );
  }
}
