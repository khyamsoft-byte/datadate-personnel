import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../../app/theme/app_palette.dart';
import '../../../../app/theme/app_tokens.dart';
import '../../../../core/utils/fa_num.dart';
import '../../../../core/widgets/app_buttons.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_page.dart';
import '../../../../core/widgets/badges.dart';
import '../../../../core/widgets/feedback.dart';
import '../../../business/business_provider.dart';
import '../../../business/widgets.dart';
import '../providers/settings_provider.dart';

/// مرکز تنظیمات؛ دسترسی به همه پیکربندی‌ها و ماژول‌های مدیریتی.
class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsProvider>();
    final pal = context.pal;
    final business = settings.settings;

    final items = <_SettingEntry>[
      _SettingEntry(
        'تعویض تم',
        'انتخاب تم کلی برنامه و تم مستقل فرم‌ها',
        HugeIcons.strokeRoundedPaintBoard,
        pal.primaryBright,
        '/settings/appearance',
      ),
      _SettingEntry(
        'اطلاعات مجموعه',
        'نام، تماس، آدرس و شبکه‌های اجتماعی',
        HugeIcons.strokeRoundedStore01,
        pal.primaryBright,
        '/settings/business',
      ),
      _SettingEntry(
        'ساعات کاری و تعطیلات',
        'مدیریت شیفت‌ها و روزهای تعطیل',
        HugeIcons.strokeRoundedClock01,
        pal.accentGlow,
        '/settings/hours',
      ),
      _SettingEntry(
        'قواعد رزرو و لغو',
        'محدودیت لغو، جابه‌جایی و تداخل',
        HugeIcons.strokeRoundedCheckList,
        pal.success,
        '/settings/rules',
      ),
      _SettingEntry(
        'تنظیمات پیامک',
        'پنل پیامک، قالب‌ها و یادآوری',
        HugeIcons.strokeRoundedMessage01,
        pal.purple,
        '/sms/settings',
      ),
      _SettingEntry(
        'اطلاع‌رسانی',
        'پیامک‌های خودکار و زمان‌بندی',
        HugeIcons.strokeRoundedNotification01,
        pal.warning,
        '/settings/notifications',
      ),
      _SettingEntry(
        'موقعیت مکانی',
        'نقشه، مختصات و آدرس',
        HugeIcons.strokeRoundedLocation01,
        pal.danger,
        '/settings/location',
      ),
      _SettingEntry(
        'دسترسی‌ها و نقش‌ها',
        'مجوزهای پرسنل و نقش‌ها',
        HugeIcons.strokeRoundedShield01,
        pal.info,
        '/settings/permissions',
      ),
      _SettingEntry(
        'مدیریت خدمات',
        'خدمات، قیمت و زمان‌بندی',
        HugeIcons.strokeRoundedScissor,
        pal.primaryBright,
        '/services',
      ),
      _SettingEntry(
        'مدیریت پرسنل',
        'پرسنل، برنامه کاری و مجوزها',
        HugeIcons.strokeRoundedIdentification,
        pal.purple,
        '/employees',
      ),
      _SettingEntry(
        'لینک رزرو عمومی',
        'آدرس صفحه رزرو مشتریان',
        HugeIcons.strokeRoundedGlobe02,
        pal.success,
        '/settings/link',
      ),
      _SettingEntry(
        'گزارش فعالیت‌ها',
        'ردگیری رویدادهای سیستم',
        HugeIcons.strokeRoundedClock01,
        pal.textSecondary,
        '/activity',
      ),
    ];

    return PageScaffold(
      title: 'تنظیمات',
      subtitle: 'پیکربندی کامل مجموعه',
      icon: HugeIcons.strokeRoundedSettings01,
      actions: [
        SoftButton(
          label: 'صفحه رزرو',
          icon: HugeIcons.strokeRoundedGlobe02,
          onTap: () => context.push('/book'),
        ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppCard(
            gradient: LinearGradient(
              colors: [pal.primary.withValues(alpha: 0.22), pal.surface],
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
            ),
            child: Row(
              children: [
                AvatarBadge(
                  name: settings.ownerName,
                  size: 52,
                  color: pal.primaryBright,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        business?.name ?? 'مجموعه',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: pal.textPrimary,
                        ),
                      ),
                      Text(
                        '${settings.ownerName} • ${settings.ownerRole}',
                        style: TextStyle(fontSize: 11, color: pal.textMuted),
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          HugeIcon(
                            icon: HugeIcons.strokeRoundedCheckmarkBadge01,
                            size: 12,
                            color: pal.success,
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              'پنل پیامک: ${settings.smsProvider.status.label}',
                              style: TextStyle(
                                fontSize: 10,
                                color: pal.success,
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    CountPill(
                      value: settings.totalUnread,
                      icon: HugeIcons.strokeRoundedNotification01,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'نسخه ۱٫۰٫۰',
                      style: TextStyle(fontSize: 9.5, color: pal.textMuted),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          const _AttendanceSettingsCard(),
          const SizedBox(height: 12),
          LayoutBuilder(
            builder: (context, constraints) {
              final width = constraints.maxWidth;
              final columns = width >= 1100 ? 3 : (width >= 700 ? 2 : 1);
              final itemWidth = (width - 10 * (columns - 1)) / columns;
              return Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  for (final item in items)
                    SizedBox(
                      width: itemWidth,
                      child: AppCard(
                        onTap: () => context.push(item.route),
                        padding: const EdgeInsets.all(12),
                        child: Row(
                          children: [
                            IconTile(
                              icon: item.icon,
                              color: item.color,
                              size: 38,
                              radius: 12,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    item.title,
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                      color: pal.textPrimary,
                                    ),
                                  ),
                                  Text(
                                    item.subtitle,
                                    style: TextStyle(
                                      fontSize: 10,
                                      color: pal.textMuted,
                                      height: 1.6,
                                    ),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              ),
                            ),
                            HugeIcon(
                              icon: HugeIcons.strokeRoundedArrowLeft01,
                              size: 18,
                              color: pal.textMuted,
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
          const SizedBox(height: 12),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SectionHeader(
                  title: 'لینک رزرو عمومی',
                  subtitle: business?.publicUrl ?? '',
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 12,
                        ),
                        decoration: BoxDecoration(
                          color: pal.surfaceAlt,
                          borderRadius: BorderRadius.circular(AppRadius.sm),
                          border: Border.all(color: pal.border),
                        ),
                        child: Text(
                          business?.fullUrl ?? '',
                          textDirection: TextDirection.ltr,
                          style: TextStyle(
                            fontSize: 11,
                            color: pal.textSecondary,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    SoftButton(
                      label: 'کپی',
                      icon: HugeIcons.strokeRoundedCopy01,
                      onTap: () => AppToast.show(
                        context,
                        'لینک کپی شد (${FaNum.ofInt(1)} مورد)',
                      ),
                    ),
                    const SizedBox(width: 8),
                    SolidButton(
                      label: 'مشاهده',
                      height: 44,
                      onPressed: () => context.push('/book'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SettingEntry {
  const _SettingEntry(
    this.title,
    this.subtitle,
    this.icon,
    this.color,
    this.route,
  );

  final String title;
  final String subtitle;
  final List<List<dynamic>> icon;
  final Color color;
  final String route;
}

/// تنظیمات حضور و غیاب؛ فعال/غیرفعال‌کردن ثبت حضور با QR اینجاست و
/// صفحهٔ حضور فقط نتیجهٔ آن را نشان می‌دهد. مقدار در BusinessSuiteProvider
/// ذخیرهٔ ماندگار می‌شود.
class _AttendanceSettingsCard extends StatelessWidget {
  const _AttendanceSettingsCard();

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final provider = context.watch<BusinessSuiteProvider>();
    final enabled = provider.qrAttendanceEnabled;
    return GlassPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 5,
                height: 30,
                decoration: BoxDecoration(
                  color: BizColors.lime,
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('حضور و غیاب', style: lalezar(19, pal.textPrimary)),
                    Text(
                      'روش ثبت ورود و خروج پرسنل',
                      style: vazir(12, pal.textSecondary),
                    ),
                  ],
                ),
              ),
              const Biz3dIcon('attendance', size: 44),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: enabled ? BizColors.lime : BizColors.black,
                  borderRadius: BorderRadius.circular(15),
                ),
                alignment: Alignment.center,
                child: HugeIcon(
                  icon: HugeIcons.strokeRoundedQrCode,
                  color: enabled ? BizColors.onLime : BizColors.lime,
                  size: 24,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'ثبت حضور با QR',
                      style: vazir(
                        15,
                        pal.textPrimary,
                        weight: FontWeight.w900,
                      ),
                    ),
                    Text(
                      enabled
                          ? 'فعال است؛ در صفحهٔ حضور، QR و کد دستی امروز نمایش داده می‌شود.'
                          : 'غیرفعال است؛ در صفحهٔ حضور فقط دکمهٔ ثبت دستی نمایش داده می‌شود.',
                      style: vazir(12.5, pal.textSecondary),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                children: [
                  Switch(
                    value: enabled,
                    activeThumbColor: BizColors.onLime,
                    activeTrackColor: BizColors.lime,
                    inactiveThumbColor: pal.textMuted,
                    inactiveTrackColor: pal.surfaceAlt,
                    onChanged: (value) async {
                      await provider.setQrAttendanceEnabled(value);
                      if (context.mounted) {
                        showBizSnack(
                          context,
                          value
                              ? 'ثبت حضور با QR فعال شد.'
                              : 'ثبت حضور با QR غیرفعال شد؛ از این پس فقط دکمهٔ دستی نمایش داده می‌شود.',
                        );
                      }
                    },
                  ),
                  Text(
                    enabled ? 'فعال' : 'غیرفعال',
                    style: vazir(
                      11.5,
                      enabled ? BizColors.limeDeep : pal.textMuted,
                      weight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}
