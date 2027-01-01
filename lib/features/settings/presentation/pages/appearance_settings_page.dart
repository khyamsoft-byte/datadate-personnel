import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:provider/provider.dart';

import '../../../../app/theme/app_palette.dart';
import '../../../../app/theme/app_tokens.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_page.dart';
import '../../../../core/widgets/badges.dart';
import '../../../../core/widgets/feedback.dart';
import '../providers/settings_provider.dart';

/// انتخاب مستقل تم کلی برنامه و تم فرم‌ها.
class AppearanceSettingsPage extends StatelessWidget {
  const AppearanceSettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsProvider>();
    final pal = context.pal;
    return PageScaffold(
      title: 'ظاهر برنامه',
      subtitle: 'فقط دو تم: روشن و تاریک',
      icon: HugeIcons.strokeRoundedPaintBoard,
      showBackButton: false,
      showGlobalSearch: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SectionHeader(title: 'تم برنامه'),
                const SizedBox(height: 5),
                Text(
                  'این انتخاب رنگ پس‌زمینه، کارت‌ها، متن‌ها و اجزای اصلی تمام صفحات را تغییر می‌دهد.',
                  style: TextStyle(
                    fontSize: 11,
                    color: pal.textMuted,
                    height: 1.8,
                  ),
                ),
                const SizedBox(height: 14),
                for (final palette in AppPalette.all)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(AppRadius.lg),
                      onTapDown: (d) => settings.setPalette(
                        palette.id,
                        splashOrigin: d.globalPosition,
                      ),
                      onTap: () async {
                        if (context.mounted) {
                          AppToast.show(
                            context,
                            'تم «${palette.label}» ذخیره شد',
                          );
                        }
                      },
                      child: AnimatedContainer(
                        duration: AppDurations.normal,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: palette.surface,
                          borderRadius: BorderRadius.circular(AppRadius.lg),
                          border: Border.all(
                            color: settings.paletteId == palette.id
                                ? palette.primary
                                : palette.border,
                            width: settings.paletteId == palette.id ? 2 : 1,
                          ),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 46,
                              height: 46,
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  colors: [
                                    palette.primary,
                                    palette.primaryBright,
                                  ],
                                ),
                                borderRadius: BorderRadius.circular(13),
                              ),
                              child: HugeIcon(
                                icon: settings.paletteId == palette.id
                                    ? HugeIcons.strokeRoundedCheckmarkCircle01
                                    : (palette.isDark
                                          ? HugeIcons.strokeRoundedMoon01
                                          : HugeIcons.strokeRoundedSun01),
                                color: const Color(0xFF141416),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    palette.label,
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w800,
                                      color: palette.textPrimary,
                                    ),
                                  ),
                                  const SizedBox(height: 7),
                                  Row(
                                    children: [
                                      for (final color in [
                                        palette.primary,
                                        palette.primaryBright,
                                        palette.accentGlow,
                                        palette.surfaceAlt,
                                        palette.background,
                                      ])
                                        Container(
                                          width: 22,
                                          height: 17,
                                          margin: const EdgeInsets.only(
                                            left: 5,
                                          ),
                                          decoration: BoxDecoration(
                                            color: color,
                                            borderRadius: BorderRadius.circular(
                                              5,
                                            ),
                                            border: Border.all(
                                              color: palette.borderStrong,
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            if (settings.paletteId == palette.id)
                              StatusBadge(
                                label: 'فعال',
                                color: palette.primary,
                                dense: true,
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          const SizedBox(height: 12),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SectionHeader(title: 'پیش‌نمایش زنده'),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: pal.surfaceAlt,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: pal.border),
                  ),
                  child: Row(
                    children: [
                      HugeIcon(
                        icon: HugeIcons.strokeRoundedCalendarCheckIn01,
                        color: settings.formAccentColor,
                        size: 26,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'نمونه کارت و فرم',
                          style: TextStyle(
                            color: pal.textPrimary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      Container(
                        width: 12,
                        height: 12,
                        decoration: BoxDecoration(
                          color: settings.formAccentColor,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
