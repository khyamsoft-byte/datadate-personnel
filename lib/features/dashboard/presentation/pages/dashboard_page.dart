import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:provider/provider.dart';

import '../../../../app/theme/app_palette.dart';
import '../../../../core/connectivity/online_status.dart';
import '../../../../core/motion/app_motion.dart';
import '../../../../core/responsive/app_shell.dart';
import '../../../../core/widgets/app_top_bar.dart';
import '../../../../core/widgets/glass_search_bar.dart';
import '../../../../core/widgets/cube_clock.dart';
import '../../market_prices.dart';
import '../../../business/settings_models.dart';
import '../../../settings/presentation/providers/settings_provider.dart';
import '../../../../core/utils/fa_num.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/utils/jalali.dart';
import '../../../business/business_models.dart';
import '../../../business/business_provider.dart';
import '../../../business/widgets.dart' show BlackGlassContainer, GlassPanel;
import '../providers/dashboard_provider.dart';

const _black = Color(0xFF141416);
const _lime = Color(0xFFBFE35C);
const _limeDeep = Color(0xFF5C7A1E);

/// پیشخوان دیتادیت — مطابق کانسپت تأییدشده، با دادهٔ واقعی.
class DashboardPage extends StatelessWidget {
  const DashboardPage({super.key});

  @override
  Widget build(BuildContext context) {
    // فقط وضعیت بارگذاری صفحه را گوش می‌دهد؛ تغییر دادهٔ هر بخش،
    // فقط همان بخش را بازسازی می‌کند نه کل پیشخوان را.
    final loaded = context.select<DashboardProvider, bool>((d) => d.loaded);
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        bottom: false,
        child: !loaded
            ? const _LoadingOrError()
            : LayoutBuilder(
                builder: (context, constraints) {
                  final wide = constraints.maxWidth >= 860;
                  final hPad = wide ? 28.0 : 16.0;
                  // بخش‌های زیر صفحه تنبل ساخته می‌شوند؛ قبلاً همهٔ
                  // کارت‌های گلس پیشخوان از اول در درخت بودند.
                  return _DashboardBody(
                    wide: wide,
                    hPad: hPad,
                    viewportWidth: constraints.maxWidth,
                  );
                },
              ),
      ),
    );
  }
}

class _LoadingOrError extends StatelessWidget {
  const _LoadingOrError();

  @override
  Widget build(BuildContext context) {
    final error = context.select<DashboardProvider, bool>((d) => d.loadError);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Image.asset(
              'assets/icons3d/dashboard.webp',
              width: 72,
              height: 72,
              cacheWidth: 144,
              cacheHeight: 144,
            ),
            const SizedBox(height: 18),
            if (!error) ...[
              const CircularProgressIndicator(color: _limeDeep),
              const SizedBox(height: 16),
              Text(
                'در حال بارگذاری پیشخوان…',
                style: TextStyle(fontSize: 14, color: context.pal.textMuted),
              ),
            ] else ...[
              Text(
                'بارگذاری داده‌های پیشخوان ناموفق بود.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: context.pal.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'اتصال یا حافظهٔ دستگاه را بررسی کنید و دوباره تلاش کنید.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12.5, color: context.pal.textMuted),
              ),
            ],
            const SizedBox(height: 18),
            FilledButton.icon(
              onPressed: context.read<DashboardProvider>().retry,
              style: FilledButton.styleFrom(
                backgroundColor: _black,
                foregroundColor: _lime,
                padding: const EdgeInsets.symmetric(
                  horizontal: 22,
                  vertical: 12,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              icon: const HugeIcon(
                icon: HugeIcons.strokeRoundedRefresh,
                size: 18,
              ),
              label: const Text('تلاش دوباره'),
            ),
          ],
        ),
      ),
    );
  }
}

class _DashboardBody extends StatefulWidget {
  const _DashboardBody({
    required this.wide,
    required this.hPad,
    required this.viewportWidth,
  });
  final bool wide;
  final double hPad;
  final double viewportWidth;

  @override
  State<_DashboardBody> createState() => _DashboardBodyState();
}

class _DashboardBodyState extends State<_DashboardBody>
    with SingleTickerProviderStateMixin {
  // یک کنترلر برای کل ورود پیشخوان: فقط transform/opacity، حداکثر
  // ۶۰۰ میلی‌ثانیه، بدون تکرار هنگام اسکرول یا بازسازی داده‌ها.
  late final AnimationController _entrance = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 600),
  );

  @override
  void initState() {
    super.initState();
    _entrance.forward();
  }

  @override
  void dispose() {
    _entrance.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final wide = widget.wide;
    final hPad = widget.hPad;
    final viewportWidth = widget.viewportWidth;
    // هر بخش لایهٔ بازکشیدن جدا دارد تا ساعت/سرچ/اسکرول بقیه را
    // دوباره نکشد. ترتیب و جهت‌ها دقیقاً طبق خواستهٔ کاربر است.
    Widget section(Widget child, {required int order, double dy = 12}) {
      return RepaintBoundary(
        child: _DashboardEntrance(
          animation: _entrance,
          order: order,
          dy: dy,
          child: child,
        ),
      );
    }

    const overdue = _OverdueCard();
    const invoices = _OpenInvoices();
    const followUps = _FollowUps();

    final sections = <Widget>[
      // اپ‌بار از کمی بالاتر پایین می‌نشیند.
      section(_Header(wide: wide), order: 0, dy: -8),
      const _OfflineBanner(),
      const SizedBox(height: 16),
      // خود هیرو و کانتینر مشکی ثابت‌اند؛ فقط دو کانتینر لیمویی
      // داخل _Hero با جهت‌های خواسته‌شده وارد می‌شوند.
      RepaintBoundary(child: _Hero(entrance: _entrance)),
      const SizedBox(height: 6),
      // پرسنل درست زیر هیرو است تا پروفایل‌های هم‌پوشان بدون
      // اسکرول دیده شوند؛ قبلاً زیر KPI و بیرون از قاب اول بود.
      section(const DashboardMarketPrices(), order: 3),
      section(const _Presence(), order: 3),
      const SizedBox(height: 12),
      section(const _DatadateGlassSearchBar(), order: 4),
      const SizedBox(height: 12),
      section(const _PeriodChips(), order: 5),
      const SizedBox(height: 14),
      section(const _QuickActions(), order: 6),
      const SizedBox(height: 14),
      section(const _KpiCard(), order: 7),
      const SizedBox(height: 14),
      section(_BentoRow(wide: wide), order: 8),
      const SizedBox(height: 14),
      if (wide)
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(flex: 3, child: RepaintBoundary(child: invoices)),
            const SizedBox(width: 14),
            Expanded(
              flex: 2,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  RepaintBoundary(child: overdue),
                  const SizedBox(height: 14),
                  RepaintBoundary(child: followUps),
                ],
              ),
            ),
          ],
        )
      else ...[
        RepaintBoundary(child: overdue),
        RepaintBoundary(child: invoices),
        RepaintBoundary(child: followUps),
      ],
    ];

    final side = viewportWidth > 1180 + hPad * 2
        ? (viewportWidth - 1180) / 2
        : hPad;
    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: EdgeInsets.fromLTRB(side, 14, side, wide ? 36 : 124),
          sliver: SliverList.builder(
            itemCount: sections.length,
            itemBuilder: (context, i) => sections[i],
          ),
        ),
      ],
    );
  }
}

/// ورود پلکانی مخصوص پیشخوان روی همان یک کنترلر مشترک.
///
/// [dy] مثبت یعنی شروع از پایین و نشستن رو به بالا؛ منفی یعنی شروع
/// از بالا و نشستن رو به پایین. بعد از پایان، بدون Opacity/Transform
/// برمی‌گردد تا هیچ لایهٔ اضافه‌ای روی اسکرول نماند.
class _DashboardEntrance extends StatelessWidget {
  const _DashboardEntrance({
    super.key,
    required this.animation,
    required this.order,
    required this.dy,
    required this.child,
  });

  final Animation<double> animation;
  final int order;
  final double dy;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (AppMotion.reduced(context)) return child;
    // فاصلهٔ شروع هر مرحله ۴۰ میلی‌ثانیه و مدت خودش ۲۸۰ میلی‌ثانیه
    // است؛ آخرین مرحلهٔ مجاز (۸) دقیقاً در ۶۰۰ میلی‌ثانیه تمام می‌شود.
    final start = (order.clamp(0, 8) * 40) / 600;
    final end = ((order.clamp(0, 8) * 40) + 280) / 600;
    return AnimatedBuilder(
      animation: animation,
      child: child,
      builder: (context, child) {
        final raw = ((animation.value - start) / (end - start)).clamp(0.0, 1.0);
        final t = Curves.easeOutCubic.transform(raw);
        if (t >= 1) return child!;
        return Opacity(
          opacity: t.clamp(0, 1),
          child: Transform.translate(
            offset: Offset(0, dy * (1 - t)),
            child: child,
          ),
        );
      },
    );
  }
}

/// کانتینر خطای اتصال بالای پیشخوان؛ فقط وقتی اینترنت قطع است
/// دیده می‌شود و با وصل‌شدن خودش می‌رود. داده‌های محلی سر جایشان‌اند.
class _OfflineBanner extends StatelessWidget {
  const _OfflineBanner();

  @override
  Widget build(BuildContext context) {
    OnlineStatus.ensureListening();
    return ValueListenableBuilder<bool>(
      valueListenable: OnlineStatus.isOnline,
      builder: (context, online, _) {
        if (online) return const SizedBox.shrink();
        final dark = context.pal.isDark;
        return Padding(
          padding: const EdgeInsets.only(top: 14),
          child: Container(
            key: const ValueKey('dashboard-offline-banner'),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
            decoration: BoxDecoration(
              color: const Color(
                0xFFD96C5F,
              ).withValues(alpha: dark ? .18 : .14),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: const Color(0xFFD96C5F).withValues(alpha: .55),
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: const BoxDecoration(
                    color: Color(0xFFD96C5F),
                    shape: BoxShape.circle,
                  ),
                  child: const HugeIcon(
                    icon: HugeIcons.strokeRoundedWifiOff01,
                    color: Colors.white,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'اتصال اینترنت برقرار نیست',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                          color: context.pal.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'دیتادیت از کش و داده‌های همین دستگاه کار می‌کند؛ همگام‌سازی بعد از وصل‌شدن انجام می‌شود.',
                        style: TextStyle(
                          fontSize: 11.5,
                          height: 1.6,
                          color: context.pal.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

// ------------------------------------------------------------------ هدر
class _Header extends StatelessWidget {
  const _Header({required this.wide});
  final bool wide;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        if (!wide) ...[
          AppBarMenuButton(
            onTap: () => ShellMenuScope.maybeOf(context)?.openDrawer(),
          ),
          const SizedBox(width: 12),
        ],
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'دیتادیت',
                style: TextStyle(
                  fontFamily: 'Lalezar',
                  fontSize: 27,
                  height: 1.1,
                  color: context.pal.brandTitle,
                ),
              ),
              Text(
                'مدیریت پرسنل و کسب‌وکار',
                style: TextStyle(fontSize: 11.5, color: context.pal.textMuted),
              ),
            ],
          ),
        ),
        const _NotificationsButton(),
        const SizedBox(width: 10),
        const _ThemeToggleButton(),
      ],
    );
  }
}

/// زنگولهٔ اعلان‌ها به‌جای پروفایل بالای پیشخوان، با شمارندهٔ نخوانده‌ها.
class _NotificationsButton extends StatelessWidget {
  const _NotificationsButton();

  @override
  Widget build(BuildContext context) {
    final unread = context.select<DashboardProvider, int>(
      (d) => d.unreadNotificationCount,
    );
    final dark = context.pal.isDark;
    return Semantics(
      button: true,
      label: unread == 0
          ? 'اعلان‌ها'
          : 'اعلان‌ها، ${FaNum.ofInt(unread)} اعلان خوانده‌نشده',
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Material(
            color: dark ? _lime : _black,
            shape: const CircleBorder(),
            child: InkWell(
              key: const ValueKey('dashboard-notifications-button'),
              customBorder: const CircleBorder(),
              onTap: () => _showNotificationsSheet(
                context,
                context.read<DashboardProvider>(),
              ),
              child: SizedBox(
                width: 48,
                height: 48,
                child: Center(
                  child: HugeIcon(
                    icon: HugeIcons.strokeRoundedNotification01,
                    color: dark ? _black : _lime,
                    size: 23,
                  ),
                ),
              ),
            ),
          ),
          if (unread > 0)
            Positioned(
              top: -4,
              left: -4,
              child: Container(
                key: const ValueKey('dashboard-notifications-badge'),
                constraints: const BoxConstraints(minWidth: 21, minHeight: 21),
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                decoration: BoxDecoration(
                  color: const Color(0xFFD96C5F),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: context.pal.background, width: 2),
                ),
                alignment: Alignment.center,
                child: Text(
                  unread > 99 ? '۹۹+' : FaNum.ofInt(unread),
                  style: const TextStyle(
                    fontSize: 10,
                    height: 1,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

void _showNotificationsSheet(
  BuildContext context,
  DashboardProvider dashboard,
) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (sheetContext) => Directionality(
      textDirection: TextDirection.rtl,
      child: AnimatedBuilder(
        animation: dashboard,
        builder: (context, _) {
          final notifications = dashboard.notifications;
          final unread = dashboard.unreadNotificationCount;
          final pal = context.pal;
          return Container(
            key: const ValueKey('dashboard-notifications-sheet'),
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(context).height * .82,
            ),
            decoration: BoxDecoration(
              color: pal.surface,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(30),
              ),
              border: Border.all(color: pal.border),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 10),
                Center(
                  child: Container(
                    width: 44,
                    height: 5,
                    decoration: BoxDecoration(
                      color: pal.borderStrong,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 14, 18, 10),
                  child: Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: const BoxDecoration(
                          color: _black,
                          shape: BoxShape.circle,
                        ),
                        child: const HugeIcon(
                          icon: HugeIcons.strokeRoundedNotification01,
                          color: _lime,
                          size: 22,
                        ),
                      ),
                      const SizedBox(width: 11),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'اعلان‌ها',
                              style: TextStyle(
                                fontFamily: 'Lalezar',
                                fontSize: 22,
                                height: 1.1,
                                color: pal.textPrimary,
                              ),
                            ),
                            Text(
                              unread == 0
                                  ? 'همه خوانده شده‌اند'
                                  : '${FaNum.ofInt(unread)} اعلان خوانده‌نشده',
                              style: TextStyle(
                                fontSize: 11.5,
                                color: pal.textMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (unread > 0)
                        TextButton.icon(
                          key: const ValueKey(
                            'dashboard-notifications-mark-all',
                          ),
                          onPressed: dashboard.markAllNotificationsRead,
                          icon: const HugeIcon(
                            icon: HugeIcons.strokeRoundedCheckmarkCircle01,
                            size: 17,
                          ),
                          label: const Text('همه خوانده شد'),
                        ),
                      IconButton(
                        tooltip: 'بستن',
                        onPressed: () => Navigator.of(sheetContext).pop(),
                        icon: HugeIcon(
                          icon: HugeIcons.strokeRoundedCancel01,
                          color: pal.textMuted,
                          size: 20,
                        ),
                      ),
                    ],
                  ),
                ),
                Divider(height: 1, color: pal.border),
                Flexible(
                  child: notifications.isEmpty
                      ? Padding(
                          padding: const EdgeInsets.fromLTRB(28, 34, 28, 44),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 68,
                                height: 68,
                                decoration: BoxDecoration(
                                  color: _lime.withValues(alpha: .22),
                                  shape: BoxShape.circle,
                                ),
                                child: const HugeIcon(
                                  icon:
                                      HugeIcons.strokeRoundedCheckmarkCircle01,
                                  color: _limeDeep,
                                  size: 32,
                                ),
                              ),
                              const SizedBox(height: 14),
                              Text(
                                'اعلانی ندارید',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                  color: pal.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 5),
                              Text(
                                'سررسید چک و فاکتور، مرخصی، لایسنس و پیگیری‌ها اینجا نمایش داده می‌شوند.',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 12,
                                  height: 1.7,
                                  color: pal.textMuted,
                                ),
                              ),
                            ],
                          ),
                        )
                      : ListView.separated(
                          shrinkWrap: true,
                          padding: const EdgeInsets.fromLTRB(14, 12, 14, 22),
                          itemCount: notifications.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(height: 9),
                          itemBuilder: (context, i) => _NotificationTile(
                            notification: notifications[i],
                            onTap: () async {
                              final route = notifications[i].route;
                              await dashboard.markNotificationRead(
                                notifications[i].id,
                              );
                              if (!sheetContext.mounted) return;
                              Navigator.of(sheetContext).pop();
                              if (context.mounted) context.push(route);
                            },
                          ),
                        ),
                ),
              ],
            ),
          );
        },
      ),
    ),
  );
}

class _NotificationTile extends StatelessWidget {
  const _NotificationTile({required this.notification, required this.onTap});
  final DashboardNotification notification;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final (icon, color) = switch (notification.kind) {
      DashboardNotificationKind.check => (
        HugeIcons.strokeRoundedMoneyReceive01,
        pal.warning,
      ),
      DashboardNotificationKind.invoice => (
        HugeIcons.strokeRoundedInvoice01,
        pal.danger,
      ),
      DashboardNotificationKind.leave => (
        HugeIcons.strokeRoundedBeach02,
        pal.purple,
      ),
      DashboardNotificationKind.license => (
        HugeIcons.strokeRoundedDiamond,
        pal.primaryDeep,
      ),
      DashboardNotificationKind.followUp => (
        HugeIcons.strokeRoundedCustomerSupport,
        pal.info,
      ),
    };
    return Material(
      color: notification.isRead
          ? pal.surfaceAlt.withValues(alpha: .55)
          : _lime.withValues(alpha: pal.isDark ? .12 : .18),
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: notification.isUrgent && !notification.isRead
                  ? pal.danger.withValues(alpha: .45)
                  : pal.border,
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: pal.isDark ? .2 : .13),
                  shape: BoxShape.circle,
                ),
                child: HugeIcon(icon: icon, color: color, size: 21),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            notification.title,
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: notification.isRead
                                  ? FontWeight.w700
                                  : FontWeight.w900,
                              color: pal.textPrimary,
                            ),
                          ),
                        ),
                        if (!notification.isRead)
                          Container(
                            width: 8,
                            height: 8,
                            decoration: const BoxDecoration(
                              color: Color(0xFFD96C5F),
                              shape: BoxShape.circle,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      notification.message,
                      style: TextStyle(
                        fontSize: 11.5,
                        height: 1.65,
                        color: pal.textMuted,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      JalaliDate.fromDateTime(notification.date).long,
                      style: TextStyle(fontSize: 10.5, color: pal.textMuted),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              HugeIcon(
                icon: HugeIcons.strokeRoundedArrowLeft01,
                color: pal.textMuted,
                size: 17,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// دکمهٔ روز/شب روبه‌روی عنوان دیتادیت (سمت چپ هدر)؛
/// آفتاب در تم روشن و ماه در تم تاریک، با پاشش رنگ.
class _ThemeToggleButton extends StatelessWidget {
  const _ThemeToggleButton();

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsProvider>();
    final dark = context.pal.isDark;
    return Material(
      color: dark ? _lime : _black,
      shape: const CircleBorder(),
      child: InkWell(
        key: const ValueKey('dashboard-theme-toggle'),
        customBorder: const CircleBorder(),
        onTapDown: (d) => settings.setPalette(
          dark ? 'light' : 'dark',
          splashOrigin: d.globalPosition,
        ),
        child: SizedBox(
          width: 48,
          height: 48,
          child: Center(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 550),
              transitionBuilder: (child, anim) => RotationTransition(
                turns: Tween(begin: .6, end: 1.0).animate(anim),
                child: FadeTransition(opacity: anim, child: child),
              ),
              child: HugeIcon(
                key: ValueKey(dark),
                icon: dark
                    ? HugeIcons.strokeRoundedMoon01
                    : HugeIcons.strokeRoundedSun01,
                color: dark ? _black : _lime,
                size: 23,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// نوار جستجوی سراسری گلس لیکوئید زیر کانتینر اول پیشخوان؛
/// با هیرو انیمیشن به صفحهٔ جستجو می‌رود.
class _DatadateGlassSearchBar extends StatelessWidget {
  const _DatadateGlassSearchBar();

  @override
  Widget build(BuildContext context) => DatadateGlassSearchBar(
    key: const ValueKey('dashboard-glass-search'),
    onTap: () => context.push('/search'),
  );
}

// ------------------------------------------------------------------ هیرو
class _Hero extends StatelessWidget {
  const _Hero({required this.entrance});
  final Animation<double> entrance;

  @override
  Widget build(BuildContext context) {
    final jalali = JalaliDate.today();
    final data = context
        .select<DashboardProvider, (DashboardPeriod, num, int, int, int)>(
          (d) => (
            d.period,
            d.periodSales,
            d.presentCount,
            d.totalEmployees,
            d.openInvoiceCount,
          ),
        );
    final salesLabel = data.$1 == DashboardPeriod.today
        ? 'فروش امروز'
        : 'فروش ${data.$1.label}';
    final dark = context.pal.isDark;
    final dashboardSettings = context
        .select<BusinessSuiteProvider, DashboardSettings>(
          (p) => p.dashboardSettings,
        );
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned(
          left: 24,
          right: 24,
          bottom: 0,
          // کانتینر لیمویی بالا از کمی پایین‌تر رو به بالا می‌نشیند.
          child: _DashboardEntrance(
            key: const ValueKey('dashboard-lime-tab-entrance'),
            animation: entrance,
            order: 1,
            dy: 16,
            child: ClipRRect(
              borderRadius: const BorderRadius.vertical(
                bottom: Radius.circular(20),
              ),
              // بلور پشت زبانه روی پس‌زمینهٔ تقریباً ثابت دیده نمی‌شد
              // و هر فریم اسکرول هزینه داشت؛ رنگ شفاف خنثی همان است.
              child: Container(
                key: const ValueKey('dashboard-lime-tab'),
                height: 50,
                alignment: Alignment.bottomCenter,
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 7),
                decoration: BoxDecoration(
                  // زبانهٔ تاریخ در هر دو تم لیمویی است تا زیر هیرو
                  // خوانا و هم‌هویت بماند؛ متن مشکی روی آن کنتراست دارد.
                  color: _lime,
                  borderRadius: const BorderRadius.vertical(
                    bottom: Radius.circular(20),
                  ),
                  border: dark
                      ? Border.all(
                          color: _lime.withValues(alpha: .72),
                          width: .8,
                        )
                      : null,
                  boxShadow: [
                    BoxShadow(
                      color: _lime.withValues(alpha: dark ? .28 : .4),
                      blurRadius: 18,
                      offset: const Offset(0, 7),
                    ),
                  ],
                ),
                child: _LimeTabText(
                  dateLabel: '${jalali.weekdayName} ${jalali.long}',
                ),
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(bottom: 29),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final width = constraints.maxWidth;
              // تناسبات کانسپت تأییدشده: هیرو تقریباً مربعی، ستون ساعت
              // ۴۲٪ عرض و بریدگی بالا-راست ۵۷٪ ارتفاع.
              final heroHeight = (width * .74).clamp(252.0, 336.0);
              final notchY = heroHeight * .575;
              final clockSize = (width * .345).clamp(112.0, 156.0);
              // کانتینر سلام از سمت چپ بزرگ‌تر است: لبهٔ چپش از ستون
              // ساعت رد می‌شود و گوشهٔ پایینش زیر کانتینر مشکی می‌رود،
              // پس قبل از سطح مشکی کشیده می‌شود تا مشکی رویش بیفتد.
              const greetingTuck = 28.0;
              final greetingWidth = (width * .58 + 4).clamp(190.0, 620.0);
              return SizedBox(
                key: const ValueKey('dashboard-l-shaped-hero'),
                height: heroHeight,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Positioned(
                      // لبهٔ راست هم‌تراز با کانتینر لیمویی پایینی (۲۴)؛
                      // پایینش به اندازهٔ tuck زیر سطح مشکی فرو می‌رود.
                      right: 24,
                      bottom: heroHeight - notchY - greetingTuck,
                      width: greetingWidth,
                      // کانتینر لیمویی پایین از کمی بالاتر رو به پایین
                      // می‌نشیند؛ کانتینر مشکی رویش ثابت می‌ماند.
                      child: RepaintBoundary(
                        child: _DashboardEntrance(
                          key: const ValueKey('dashboard-greeting-entrance'),
                          animation: entrance,
                          order: 2,
                          dy: -14,
                          child: const _GreetingCard(),
                        ),
                      ),
                    ),
                    Positioned.fill(
                      child: CustomPaint(painter: _LHeroPainter()),
                    ),
                    // همان استایل بقیهٔ کانتینرهای مشکی (BlackGlassContainer):
                    // لایهٔ GlassPanel تیره روی گرادیان، بریده‌شده به فرم L
                    Positioned.fill(
                      child: RepaintBoundary(
                        child: ClipPath(
                          clipper: _LHeroClipper(),
                          child: const GlassPanel(
                            dark: true,
                            radius: 36,
                            padding: EdgeInsets.zero,
                            child: SizedBox.expand(),
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      left: (width * .42 - clockSize) / 2,
                      top: 25,
                      // بازکشیدن عقربه‌ها نباید کل هیرو را دوباره بکشد.
                      child: RepaintBoundary(
                        child: CubeClock(
                          size: clockSize,
                          enabled: dashboardSettings.cubeClockEnabled,
                          secondsPerTurn:
                              dashboardSettings.cubeClockSpeed.secondsPerTurn,
                        ),
                      ),
                    ),
                    Positioned(
                      left: 16,
                      right: 16,
                      bottom: 16,
                      child: Row(
                        children: [
                          _HeroStat(
                            label: salesLabel,
                            onceKey: 'dashboard-hero-sales-${data.$1.name}',
                            value: data.$2.toDouble(),
                            format: _moneyShort,
                            limeValue: true,
                          ),
                          const SizedBox(width: 10),
                          _HeroStat(
                            label: 'پرسنل حاضر',
                            onceKey: 'dashboard-hero-present',
                            value: data.$3.toDouble(),
                            format: (v) =>
                                '${FaNum.ofInt(v.round())} از ${FaNum.ofInt(data.$4)} نفر',
                          ),
                          const SizedBox(width: 10),
                          _HeroStat(
                            label: 'فاکتور باز',
                            onceKey: 'dashboard-hero-open-invoices',
                            value: data.$5.toDouble(),
                            format: (v) => '${FaNum.ofInt(v.round())} فاکتور',
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

/// مسیر L‌شکل هیرو؛ بین نقاش سطح و برش لایهٔ گلس مشترک است.
Path _lHeroPath(Size size) {
  const radius = 36.0;
  const innerRadius = 34.0;
  final innerX = size.width * .42;
  final notchY = size.height * .575;
  return Path()
    ..moveTo(radius, 0)
    ..lineTo(innerX - radius, 0)
    ..quadraticBezierTo(innerX, 0, innerX, radius)
    ..lineTo(innerX, notchY - innerRadius)
    ..quadraticBezierTo(innerX, notchY, innerX + innerRadius, notchY)
    ..lineTo(size.width - radius, notchY)
    ..quadraticBezierTo(size.width, notchY, size.width, notchY + radius)
    ..lineTo(size.width, size.height - radius)
    ..quadraticBezierTo(
      size.width,
      size.height,
      size.width - radius,
      size.height,
    )
    ..lineTo(radius, size.height)
    ..quadraticBezierTo(0, size.height, 0, size.height - radius)
    ..lineTo(0, radius)
    ..quadraticBezierTo(0, 0, radius, 0)
    ..close();
}

/// برش لایهٔ گلس هیرو به همان فرم L.
class _LHeroClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size size) => _lHeroPath(size);

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}

/// سطح مشکی L‌شکل هیرو با لبه‌های بیرونی و گوشهٔ داخلی نرم؛ گرادیان
/// #232B12 تا مشکی دقیقاً مثل BlackGlassContainer بقیهٔ کانتینرها.
class _LHeroPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final path = _lHeroPath(size);
    canvas.drawPath(
      path,
      Paint()
        ..color = Colors.black.withValues(alpha: .20)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 18),
    );
    canvas.drawPath(
      path,
      Paint()
        ..shader = ui.Gradient.linear(
          Offset(size.width, 0),
          Offset(0, size.height),
          const [Color(0xFF232B12), _black, _black],
          const [0, .45, 1],
        ),
    );
    // برق ظریف لبهٔ بالا برای حس گلس، بدون بوردر مشخص.
    canvas.save();
    canvas.clipPath(path);
    canvas.drawRect(
      Rect.fromLTWH(0, 0, size.width, 1.2),
      Paint()..color = Colors.white.withValues(alpha: .16),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// متن زبانه: فقط تاریخ جلالی؛ بدون ساعت، ثانیه و خلاصه.
class _LimeTabText extends StatelessWidget {
  const _LimeTabText({required this.dateLabel});
  final String dateLabel;

  @override
  Widget build(BuildContext context) {
    const color = _black;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        HugeIcon(
          icon: HugeIcons.strokeRoundedCalendar03,
          size: 14,
          color: color,
        ),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            dateLabel,
            key: const ValueKey('dashboard-lime-tab-date'),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w900,
              color: color,
            ),
          ),
        ),
      ],
    );
  }
}

/// کانتینر سلام که از داخل هیرو بالا می‌آید؛ نام مجموعه یا فرد.
class _GreetingCard extends StatefulWidget {
  const _GreetingCard();

  @override
  State<_GreetingCard> createState() => _GreetingCardState();
}

class _GreetingCardState extends State<_GreetingCard> {
  Timer? _timer;
  int _index = 0;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(milliseconds: 2800), (_) {
      // وقتی پیشخوان دیده نمی‌شود، چرخش متن و بازسازی انجام نمی‌شود.
      if (!mounted || !TickerMode.valuesOf(context).enabled) return;
      setState(() => _index = (_index + 1) % 3);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final profileName = context.select<BusinessSuiteProvider, String>(
      (p) => p.profile.name.trim(),
    );
    final settingsName = context.select<SettingsProvider, String>(
      (p) => p.settings?.name.trim() ?? '',
    );
    final name = profileName.isNotEmpty
        ? profileName
        : settingsName.isNotEmpty
        ? settingsName
        : 'مدیر کسب‌وکار';
    final hour = DateTime.now().hour;
    final greeting = hour < 12
        ? 'سلام، صبح بخیر'
        : hour < 18
        ? 'سلام، روز بخیر'
        : 'سلام، شب بخیر';
    final todayChecks = context.select<DashboardProvider, int>(
      (d) => d.weekCheckPressure
          .where((day) => day.isToday)
          .fold<int>(0, (sum, day) => sum + day.count),
    );
    final presentCount = context.select<DashboardProvider, int>(
      (d) => d.presentCount,
    );
    final projectCount = context.select<BusinessSuiteProvider, int>(
      (p) => p.projects.length,
    );
    final rotating = [
      'امروز ${FaNum.ofInt(todayChecks)} چک سررسید داری',
      '${FaNum.ofInt(presentCount)} پرسنل امروز سر کارن',
      '${FaNum.ofInt(projectCount)} پروژه در جریانه',
    ];
    // ورود این کارت فقط با کنترلر مشترک پیشخوان است (از بالا رو به
    // پایین)؛ انیمیشن داخلی جداگانه‌ای ندارد تا جهت‌ها تداخل نکنند.
    return Container(
      key: const ValueKey('dashboard-greeting-card'),
      // ۲۸ پیکسل پایینی زیر کانتینر مشکی هیرو پنهان است؛ ارتفاع و
      // پدینگ پایین به همان اندازه بیشتر تا متن در بخش دیده‌شده بماند.
      height: 146,
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 42),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: [Color(0xFFD8F77E), _lime],
        ),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
        boxShadow: [
          BoxShadow(
            color: _lime.withValues(alpha: .38),
            blurRadius: 22,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            greeting,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: Color(0xFF3E5212),
            ),
          ),
          const SizedBox(height: 5),
          Text(
            name,
            key: const ValueKey('dashboard-greeting-name'),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontFamily: 'Lalezar',
              fontSize: 25,
              height: 1.1,
              color: _black,
            ),
          ),
          const SizedBox(height: 3),
          AnimatedSwitcher(
            duration: AppMotion.reduced(context)
                ? Duration.zero
                : const Duration(milliseconds: 550),
            transitionBuilder: (child, animation) => FadeTransition(
              opacity: animation,
              child: SlideTransition(
                position: Tween<Offset>(
                  begin: const Offset(0, .35),
                  end: Offset.zero,
                ).animate(animation),
                child: child,
              ),
            ),
            child: Text(
              rotating[_index],
              key: ValueKey('dashboard-greeting-rotating-$_index'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: Color(0xFF3E5212),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HeroStat extends StatelessWidget {
  const _HeroStat({
    required this.label,
    required this.value,
    required this.format,
    required this.onceKey,
    this.limeValue = false,
  });

  final String label;
  final double value;
  final String Function(double) format;
  final String onceKey;
  final bool limeValue;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GlassPanel(
        dark: true,
        radius: 18,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 17),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 10.5, color: Color(0xFFC9C9CE)),
            ),
            const SizedBox(height: 4),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerRight,
              child: CounterUp(
                onceKey: onceKey,
                value: value,
                format: format,
                style: TextStyle(
                  fontSize: 16.5,
                  fontWeight: FontWeight.w800,
                  color: limeValue ? _lime : Colors.white,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ------------------------------------------------------------ فیلتر دوره
class _PeriodChips extends StatelessWidget {
  const _PeriodChips();

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final period = context.select<DashboardProvider, DashboardPeriod>(
      (d) => d.period,
    );
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
      decoration: BoxDecoration(
        color: pal.surface,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: pal.border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: .05),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        children: [
          for (var i = 0; i < DashboardPeriod.values.length; i++) ...[
            if (i > 0) const SizedBox(width: 4),
            Expanded(
              child: _PeriodChip(
                label: DashboardPeriod.values[i].label,
                selected: period == DashboardPeriod.values[i],
                onTap: () => context.read<DashboardProvider>().setPeriod(
                  DashboardPeriod.values[i],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _PeriodChip extends StatelessWidget {
  const _PeriodChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = Text(
      label,
      maxLines: 1,
      textAlign: TextAlign.center,
      style: TextStyle(
        fontSize: 12,
        fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
        color: selected
            ? (context.pal.isDark ? Colors.white : _lime)
            : context.pal.textMuted,
      ),
    );
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: onTap,
        child: AnimatedSwitcher(
          duration: AppMotion.fast,
          switchInCurve: Curves.easeOutBack,
          switchOutCurve: Curves.easeIn,
          transitionBuilder: (child, animation) => FadeTransition(
            opacity: animation,
            child: ScaleTransition(
              scale: Tween<double>(begin: .92, end: 1).animate(animation),
              child: child,
            ),
          ),
          child: selected
              ? (context.pal.isDark
                    ? Container(
                        key: const ValueKey('selected-period'),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: _lime,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Center(child: text),
                      )
                    : BlackGlassContainer(
                        key: const ValueKey('selected-period'),
                        radius: 999,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 10,
                        ),
                        child: Center(child: text),
                      ))
              : Container(
                  key: const ValueKey('unselected-period'),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: context.pal.surface,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Center(child: text),
                ),
        ),
      ),
    );
  }
}

// ------------------------------------------------------------ اقدامات سریع
class _QuickActions extends StatelessWidget {
  const _QuickActions();

  @override
  Widget build(BuildContext context) {
    const items = <(String, String, String, double)>[
      ('فاکتور جدید', 'assets/icons3d/invoice.webp', '/invoices/new', 71),
      ('ثبت حضور', 'assets/icons3d/attendance.webp', '/attendance', 76),
      ('افزودن پرسنل', 'assets/icons3d/personnel.webp', '/employees/new', 76),
      ('ثبت چک', 'assets/icons3d/cheque.webp', '/checks', 76),
    ];
    return Row(
      children: [
        for (var i = 0; i < items.length; i++) ...[
          if (i > 0) const SizedBox(width: 6),
          Expanded(
            child: PressScale(
              onTap: () => context.push(items[i].$3),
              child: _WhiteCard(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Column(
                  children: [
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Image.asset(
                        items[i].$2,
                        width: items[i].$4,
                        height: items[i].$4,
                        cacheWidth: (items[i].$4 * 2).round(),
                        cacheHeight: (items[i].$4 * 2).round(),
                      ),
                    ),
                    const SizedBox(height: 7),
                    Text(
                      items[i].$1,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: context.pal.textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

// ------------------------------------------------------------ شاخص‌های دوره
class _KpiCard extends StatelessWidget {
  const _KpiCard();

  @override
  Widget build(BuildContext context) {
    final data = context
        .select<DashboardProvider, (DashboardPeriod, int, num, num, num)>(
          (d) => (
            d.period,
            d.periodInvoiceCount,
            d.periodSales,
            d.periodCollected,
            d.periodRemaining,
          ),
        );
    final cells = <(String, double, String Function(double), Color)>[
      (
        'تعداد فاکتور',
        data.$2.toDouble(),
        (v) => FaNum.ofInt(v.round()),
        context.pal.textPrimary,
      ),
      ('فروش', data.$3.toDouble(), _moneyShort, _limeDeep),
      ('دریافتی', data.$4.toDouble(), _moneyShort, const Color(0xFF2E7D5B)),
      (
        'مانده',
        data.$5.toDouble(),
        _moneyShort,
        data.$5 > 0 ? const Color(0xFFC25E2E) : context.pal.textPrimary,
      ),
    ];
    return _WhiteCard(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'شاخص‌های ${data.$1.label}',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              color: context.pal.textPrimary,
            ),
          ),
          SizedBox(height: 10),
          Row(
            children: [
              for (var i = 0; i < cells.length; i++) ...[
                if (i > 0)
                  Container(width: 1, height: 38, color: context.pal.border),
                Expanded(
                  child: Column(
                    children: [
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: CounterUp(
                          onceKey: 'dashboard-kpi-$i-${data.$1.name}',
                          value: cells[i].$2,
                          format: cells[i].$3,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: cells[i].$4,
                          ),
                        ),
                      ),
                      SizedBox(height: 3),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          cells[i].$1,
                          maxLines: 1,
                          style: TextStyle(
                            fontSize: 10,
                            color: context.pal.textMuted,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

// ------------------------------------------------------------ حضور امروز
class _Presence extends StatelessWidget {
  const _Presence();

  @override
  Widget build(BuildContext context) {
    final data = context.select<DashboardProvider, (List<PresenceItem>, int)>(
      (d) => (d.presence, d.totalEmployees),
    );
    final presence = data.$1;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SectionHeader(
          title: 'پرسنل حاضر امروز',
          linkLabel: 'همه پرسنل',
          onLink: () => context.go('/employees'),
        ),
        _WhiteCard(
          key: const ValueKey('dashboard-presence-card'),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          child: presence.isEmpty
              ? _EmptyPresence(
                  totalEmployees: data.$2,
                  onAction: () => context.push(
                    data.$2 == 0 ? '/employees/new' : '/attendance',
                  ),
                )
              : _OverlappingPresence(presence: presence),
        ),
      ],
    );
  }
}

/// حالت خالی پرسنل: دایره‌های هم‌پوشان خالیِ طراحی‌شده تا بخش
/// پرسنل حتی بدون داده هم دیده شود؛ هیچ پرسنل نمونه‌ای نیست.
class _EmptyPresence extends StatelessWidget {
  const _EmptyPresence({required this.totalEmployees, required this.onAction});
  final int totalEmployees;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    return Row(
      key: const ValueKey('dashboard-presence-empty'),
      children: [
        SizedBox(
          width: 52 + 2 * 34,
          height: 58,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              for (var i = 2; i >= 0; i--)
                Positioned(
                  right: i * 34,
                  top: 0,
                  child: Container(
                    width: 52,
                    height: 52,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: context.pal.surfaceAlt,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: context.pal.surface,
                        width: 2.5,
                      ),
                    ),
                    child: HugeIcon(
                      icon: HugeIcons.strokeRoundedUser,
                      size: 22,
                      color: context.pal.textMuted,
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Text(
            totalEmployees == 0
                ? 'هنوز پرسنلی ثبت نشده است.'
                : 'هنوز حضور امروز ثبت نشده است.',
            style: TextStyle(fontSize: 12.5, color: context.pal.textMuted),
          ),
        ),
        TextButton(
          onPressed: onAction,
          style: TextButton.styleFrom(foregroundColor: _limeDeep),
          child: Text(
            totalEmployees == 0 ? 'افزودن پرسنل' : 'ثبت حضور',
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
          ),
        ),
      ],
    );
  }
}

/// دایره‌های پروفایل هم‌پوشان از سمت راست، مثل هیروی بخش پرسنل:
/// حداکثر پنج نفر و بقیه با «+N»؛ نقطهٔ وضعیت حاضر/مرخصی روی هر دایره.
class _OverlappingPresence extends StatelessWidget {
  const _OverlappingPresence({required this.presence});
  final List<PresenceItem> presence;

  static const _colors = [
    Color(0xFF141416),
    Color(0xFF7C4DFF),
    Color(0xFFC25E2E),
    Color(0xFF6E9E22),
    Color(0xFF2E7D5B),
  ];

  @override
  Widget build(BuildContext context) {
    final shown = presence.take(5).toList();
    final extra = presence.length - shown.length;
    const size = 52.0;
    const overlap = 18.0;
    final count = shown.length + (extra > 0 ? 1 : 0);
    return Row(
      children: [
        SizedBox(
          width: size + (count - 1) * (size - overlap),
          height: size + 6,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              for (var i = shown.length - 1; i >= 0; i--)
                Positioned(
                  right: i * (size - overlap),
                  top: 0,
                  child: _circle(
                    context,
                    label: shown[i].initial,
                    color: _colors[i % _colors.length],
                    state: shown[i].state,
                    tooltip: shown[i].name,
                  ),
                ),
              if (extra > 0)
                Positioned(
                  right: shown.length * (size - overlap),
                  top: 0,
                  child: _circle(
                    context,
                    label: '+${FaNum.ofInt(extra)}',
                    color: _black,
                    state: null,
                    tooltip: '${FaNum.ofInt(extra)} نفر دیگر',
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Text(
            presence
                .take(3)
                .map(
                  (e) => switch (e.state) {
                    PresenceState.present => e.firstName,
                    PresenceState.onLeave => '${e.firstName} · مرخصی',
                    PresenceState.absent => '${e.firstName} · غایب',
                  },
                )
                .join('، '),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12,
              height: 1.7,
              color: context.pal.textMuted,
            ),
          ),
        ),
      ],
    );
  }

  Widget _circle(
    BuildContext context, {
    required String label,
    required Color color,
    required PresenceState? state,
    required String tooltip,
  }) {
    return Tooltip(
      message: tooltip,
      child: GestureDetector(
        onTap: () => context.go('/employees'),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Container(
              width: 52,
              height: 52,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: color,
                shape: BoxShape.circle,
                border: Border.all(color: context.pal.surface, width: 2.5),
              ),
              child: Text(
                label,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                ),
              ),
            ),
            if (state != null)
              Positioned(
                bottom: 1,
                left: 1,
                child: Container(
                  width: 13,
                  height: 13,
                  decoration: BoxDecoration(
                    color: state == PresenceState.present
                        ? const Color(0xFF4CAF7D)
                        : state == PresenceState.onLeave
                        ? const Color(0xFF8076DB)
                        : const Color(0xFF9A9AA3),
                    shape: BoxShape.circle,
                    border: Border.all(color: context.pal.surface, width: 2.5),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

// ------------------------------------------------------------ بنتو: هفته + چک
class _BentoRow extends StatelessWidget {
  const _BentoRow({required this.wide});
  final bool wide;

  @override
  Widget build(BuildContext context) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(flex: wide ? 3 : 11, child: const _WeekChart()),
          const SizedBox(width: 12),
          Expanded(flex: wide ? 2 : 9, child: const _ChecksCard()),
        ],
      ),
    );
  }
}

class _WeekChart extends StatelessWidget {
  const _WeekChart();

  @override
  Widget build(BuildContext context) {
    final data = context
        .select<
          DashboardProvider,
          (
            List<WeekDaySales>,
            num,
            ({int paid, int partial, int unpaid}),
            DashboardPeriod,
          )
        >(
          (d) =>
              (d.weekSales, d.weekSalesTotal, d.paymentStatusCounts, d.period),
        );
    final days = data.$1;
    final maxTotal = days
        .fold<num>(0, (m, d) => d.total > m ? d.total : m)
        .toDouble();
    final counts = data.$3;
    final statusTotal = counts.paid + counts.partial + counts.unpaid;
    return _WhiteCard(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'فروش هفته',
            style: TextStyle(fontSize: 11.5, color: context.pal.textMuted),
          ),
          const SizedBox(height: 3),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerRight,
            child: CounterUp(
              onceKey: 'dashboard-week-sales',
              value: data.$2.toDouble(),
              format: (v) => Fmt.compactMoney(v),
              style: TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.w800,
                color: context.pal.textPrimary,
              ),
            ),
          ),
          const SizedBox(height: 14),
          SizedBox(
            height: 86,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (var i = 0; i < days.length; i++) ...[
                  if (i > 0) const SizedBox(width: 7),
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        _ChartBar(
                          fraction: maxTotal <= 0
                              ? 0
                              : (days[i].total / maxTotal).toDouble(),
                          highlighted:
                              days[i].isToday ||
                              days[i].total == maxTotal && maxTotal > 0,
                          index: i,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          days[i].dayLetter,
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: days[i].isToday
                                ? FontWeight.w800
                                : FontWeight.w500,
                            color: days[i].isToday
                                ? (context.pal.isDark ? _lime : _limeDeep)
                                : context.pal.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
          SizedBox(height: 14),
          Divider(height: 1, color: context.pal.border),
          SizedBox(height: 10),
          Text(
            'وضعیت پرداخت ${data.$4.label}',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: context.pal.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          _StatusBar(
            label: 'پرداخت‌شده',
            count: counts.paid,
            fraction: statusTotal == 0 ? 0 : counts.paid / statusTotal,
            color: const Color(0xFF4CAF7D),
          ),
          _StatusBar(
            label: 'نیمه‌پرداخت',
            count: counts.partial,
            fraction: statusTotal == 0 ? 0 : counts.partial / statusTotal,
            color: const Color(0xFFE8A33D),
          ),
          _StatusBar(
            label: 'پرداخت‌نشده',
            count: counts.unpaid,
            fraction: statusTotal == 0 ? 0 : counts.unpaid / statusTotal,
            color: const Color(0xFFD96C5F),
          ),
        ],
      ),
    );
  }
}

class _ChartBar extends StatefulWidget {
  const _ChartBar({
    required this.fraction,
    required this.highlighted,
    required this.index,
  });

  final double fraction;
  final bool highlighted;
  final int index;

  static final Set<int> _completedIndexes = <int>{};
  static final Map<int, double> _lastTargets = <int, double>{};

  @override
  State<_ChartBar> createState() => _ChartBarState();
}

class _ChartBarState extends State<_ChartBar> {
  late double _begin;

  double get _target => 7 + (62 - 7) * widget.fraction.clamp(0, 1).toDouble();

  @override
  void initState() {
    super.initState();
    _begin = _ChartBar._completedIndexes.contains(widget.index)
        ? (_ChartBar._lastTargets[widget.index] ?? _target)
        : 7;
  }

  @override
  void didUpdateWidget(_ChartBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.fraction != widget.fraction) {
      _begin = 7 + (62 - 7) * oldWidget.fraction.clamp(0, 1).toDouble();
    }
  }

  @override
  Widget build(BuildContext context) {
    final target = _target;
    _ChartBar._lastTargets[widget.index] = target;
    Widget bar(double height) => Container(
      height: height,
      decoration: BoxDecoration(
        gradient: widget.highlighted
            ? const LinearGradient(
                colors: [Color(0xFFD2F47E), Color(0xFF9DBE3F)],
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
              )
            : null,
        color: widget.highlighted ? null : const Color(0xFFE6EDCE),
        borderRadius: BorderRadius.circular(7),
      ),
    );
    if (AppMotion.reduced(context) || _begin == target) {
      _ChartBar._completedIndexes.add(widget.index);
      return bar(target);
    }
    return TweenAnimationBuilder<double>(
      key: ValueKey<double>(target),
      tween: Tween(begin: _begin, end: target),
      duration: Duration(milliseconds: 650 + widget.index * 70),
      curve: Curves.easeOutCubic,
      onEnd: () => _ChartBar._completedIndexes.add(widget.index),
      builder: (context, height, _) => bar(height),
    );
  }
}

class _StatusBar extends StatelessWidget {
  const _StatusBar({
    required this.label,
    required this.count,
    required this.fraction,
    required this.color,
  });

  final String label;
  final int count;
  final double fraction;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          SizedBox(
            width: 74,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerRight,
              child: Text(
                label,
                maxLines: 1,
                style: TextStyle(fontSize: 10.5, color: context.pal.textMuted),
              ),
            ),
          ),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: LinearProgressIndicator(
                value: fraction.clamp(0, 1),
                minHeight: 7,
                backgroundColor: context.pal.surfaceAlt,
                valueColor: AlwaysStoppedAnimation(color),
              ),
            ),
          ),
          SizedBox(width: 8),
          Text(
            FaNum.ofInt(count),
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              color: context.pal.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}

class _ChecksCard extends StatelessWidget {
  const _ChecksCard();

  @override
  Widget build(BuildContext context) {
    final data = context.select<DashboardProvider, (List<BizCheck>, num, int)>(
      (d) => (d.upcomingChecks, d.upcomingChecksTotal, d.overdueChecksCount),
    );
    final checks = data.$1;
    return PressScale(
      onTap: () => context.push('/checks'),
      child: BlackGlassContainer(
        radius: 24,
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'چک‌های نزدیک',
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: _lime,
              ),
            ),
            const SizedBox(height: 3),
            CounterUp(
              onceKey: 'dashboard-upcoming-checks',
              value: checks.length.toDouble(),
              format: (v) => '${FaNum.ofInt(v.round())} چک',
              style: const TextStyle(
                fontSize: 21,
                fontWeight: FontWeight.w800,
                color: Colors.white,
              ),
            ),
            if (checks.isNotEmpty) ...[
              const SizedBox(height: 2),
              Text(
                'جمع نزدیک و گذشته: ${Fmt.money(data.$2)}'
                '${data.$3 > 0 ? ' · ${FaNum.ofInt(data.$3)} سررسیدگذشته' : ''}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: data.$3 > 0 ? const Color(0xFFFF9D9D) : Colors.white60,
                ),
              ),
            ],
            const SizedBox(height: 12),
            if (checks.isEmpty)
              const Expanded(
                child: Align(
                  alignment: Alignment.topRight,
                  child: Text(
                    'چکی نزدیک سررسید نیست.',
                    style: TextStyle(fontSize: 11.5, color: Colors.white60),
                  ),
                ),
              )
            else
              for (final check in checks.take(3))
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          JalaliDate.fromDateTime(check.dueAt).relativeLabel(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12,
                            color: Colors.white,
                          ),
                        ),
                      ),
                      Text(
                        _shortAmount(check.amount),
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: Colors.white70,
                        ),
                      ),
                    ],
                  ),
                ),
            const Spacer(),
            const Row(
              children: [
                Text(
                  'همه چک‌ها',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: _lime,
                  ),
                ),
                SizedBox(width: 4),
                HugeIcon(
                  icon: HugeIcons.strokeRoundedArrowLeft01,
                  color: _lime,
                  size: 15,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  static String _shortAmount(num amount) {
    if (amount >= 1000000) {
      final v = amount / 1000000;
      final text = v.toStringAsFixed(v.truncateToDouble() == v ? 0 : 1);
      return '${FaNum.convert(text.replaceAll('.', '٫'))} م';
    }
    return Fmt.compactMoneyShort(amount);
  }
}

// ------------------------------------------------------------ سررسیدگذشته
class _OverdueCard extends StatelessWidget {
  const _OverdueCard();

  @override
  Widget build(BuildContext context) {
    final data = context.select<DashboardProvider, (List<Invoice>, num)>(
      (d) => (d.overdueInvoices, d.overdueRemaining),
    );
    final overdue = data.$1;
    final hasOverdue = overdue.isNotEmpty;
    return PressScale(
      onTap: () => context.push('/invoices'),
      child: _WhiteCard(
        padding: EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        // شیشهٔ قرمز ملایم و خوانا در هر دو تم؛ هشدار هست اما تند نیست.
        tint: const Color(
          0xFFD96C5F,
        ).withValues(alpha: context.pal.isDark ? 0.18 : 0.13),
        borderColor: const Color(
          0xFFD96C5F,
        ).withValues(alpha: context.pal.isDark ? 0.48 : 0.38),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: const Color(
                  0xFFD96C5F,
                ).withValues(alpha: context.pal.isDark ? 0.24 : 0.16),
                shape: BoxShape.circle,
              ),
              child: HugeIcon(
                icon: HugeIcons.strokeRoundedCalendarBlock01,
                color: context.pal.isDark
                    ? const Color(0xFFFFB4A8)
                    : const Color(0xFFB84A3F),
                size: 22,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'فاکتورهای سررسیدگذشته',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: context.pal.textPrimary,
                    ),
                  ),
                  SizedBox(height: 3),
                  Text(
                    hasOverdue
                        ? '${FaNum.ofInt(overdue.length)} فاکتور · مانده ${Fmt.compactMoney(data.$2)}'
                        : 'فاکتور سررسیدگذشته‌ای ندارید.',
                    style: TextStyle(
                      fontSize: 11.5,
                      color: context.pal.textMuted,
                    ),
                  ),
                ],
              ),
            ),
            HugeIcon(
              icon: HugeIcons.strokeRoundedArrowLeft01,
              color: context.pal.textMuted,
              size: 18,
            ),
          ],
        ),
      ),
    );
  }
}

// ------------------------------------------------------------ فاکتورهای باز
class _OpenInvoices extends StatelessWidget {
  const _OpenInvoices();

  @override
  Widget build(BuildContext context) {
    final invoices = context.select<DashboardProvider, List<Invoice>>(
      (d) => d.openInvoices,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SectionHeader(
          title: 'فاکتورهای باز',
          linkLabel: 'همه فاکتورها',
          onLink: () => context.go('/invoices'),
        ),
        _WhiteCard(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          child: invoices.isEmpty
              ? Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: _EmptyRow(
                    icon: HugeIcons.strokeRoundedInvoice01,
                    iconSize: 37,
                    text: 'فاکتور بازی وجود ندارد.',
                    actionLabel: 'فاکتور جدید',
                    onAction: () => context.push('/invoices/new'),
                  ),
                )
              : Column(
                  children: [
                    for (var i = 0; i < invoices.length && i < 5; i++) ...[
                      if (i > 0) Divider(height: 1, color: context.pal.border),
                      _InvoiceRow(invoice: invoices[i]),
                    ],
                  ],
                ),
        ),
      ],
    );
  }
}

class _InvoiceRow extends StatelessWidget {
  const _InvoiceRow({required this.invoice});
  final Invoice invoice;

  @override
  Widget build(BuildContext context) {
    final partial = invoice.effectiveStatus == InvoiceStatus.partial;
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: () => context.push('/invoices/${invoice.id}/edit'),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 11),
        child: Row(
          children: [
            Image.asset(
              'assets/icons3d/invoice.webp',
              width: 37,
              height: 37,
              cacheWidth: 74,
              cacheHeight: 74,
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    invoice.customerName.trim().isEmpty
                        ? 'مشتری بدون نام'
                        : invoice.customerName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                      color: context.pal.textPrimary,
                    ),
                  ),
                  SizedBox(height: 3),
                  Text(
                    'فاکتور ${FaNum.convert(invoice.number)} · مانده ${Fmt.compactMoney(invoice.remaining)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
                      color: context.pal.textMuted,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: partial
                    ? const Color(0xFFFBF0DC)
                    : const Color(0xFFF9E7E3),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                partial ? 'نیمه‌پرداخت' : 'پرداخت‌نشده',
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  color: partial
                      ? const Color(0xFF9A6B14)
                      : const Color(0xFFB03A2E),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ------------------------------------------------------------ پیگیری‌ها
class _FollowUps extends StatelessWidget {
  const _FollowUps();

  @override
  Widget build(BuildContext context) {
    final data = context
        .select<
          DashboardProvider,
          (List<CustomerFollowUp>, List<CustomerFollowUp>)
        >((d) => (d.upcomingFollowUps, d.latestFollowUps));
    final upcoming = data.$1;
    final latest = data.$2;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SectionHeader(
          title: 'پیگیری مشتری‌ها',
          linkLabel: 'همه پیگیری‌ها',
          onLink: () => context.push('/follow-ups'),
        ),
        _WhiteCard(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
          child: upcoming.isEmpty && latest.isEmpty
              ? Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: _EmptyRow(
                    icon: HugeIcons.strokeRoundedCustomerSupport,
                    iconSize: 37,
                    text: 'پیگیری ثبت‌شده‌ای وجود ندارد.',
                    actionLabel: 'ثبت پیگیری',
                    onAction: () => context.push('/follow-ups'),
                  ),
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (upcoming.isNotEmpty) ...[
                      const Text(
                        'پیش رو در ۱۴ روز آینده',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: _limeDeep,
                        ),
                      ),
                      SizedBox(height: 4),
                      for (final item in upcoming.take(3))
                        _FollowUpRow(item: item),
                    ],
                    if (latest.isNotEmpty) ...[
                      if (upcoming.isNotEmpty)
                        Divider(height: 18, color: context.pal.border),
                      Text(
                        'آخرین پیگیری‌ها',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: context.pal.textMuted,
                        ),
                      ),
                      const SizedBox(height: 4),
                      for (final item in latest) _FollowUpRow(item: item),
                    ],
                  ],
                ),
        ),
      ],
    );
  }
}

class _FollowUpRow extends StatelessWidget {
  const _FollowUpRow({required this.item});
  final CustomerFollowUp item;

  @override
  Widget build(BuildContext context) {
    final jalali = JalaliDate.fromDateTime(item.scheduledAt);
    final initial = item.customerName.trim().isEmpty
        ? '؟'
        : String.fromCharCode(item.customerName.trim().runes.first);
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () => context.push('/follow-ups'),
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            CircleAvatar(
              radius: 16.5,
              backgroundColor: context.pal.purpleSoft,
              child: Text(
                initial,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: _limeDeep,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.customerName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: context.pal.textPrimary,
                    ),
                  ),
                  SizedBox(height: 2),
                  Text(
                    '${jalali.relativeLabel()} ${jalali.short} · ${Fmt.clock(item.scheduledAt)}',
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: 10.5,
                      color: context.pal.textMuted,
                    ),
                  ),
                ],
              ),
            ),
            _FollowUpChip(status: item.status),
          ],
        ),
      ),
    );
  }
}

class _FollowUpChip extends StatelessWidget {
  const _FollowUpChip({required this.status});
  final FollowUpStatus status;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (status) {
      FollowUpStatus.pending => (
        const Color(0xFFFBF0DC),
        const Color(0xFF9A6B14),
      ),
      FollowUpStatus.successful => (
        const Color(0xFFE2F2E6),
        const Color(0xFF2E7D5B),
      ),
      FollowUpStatus.unsuccessful => (
        const Color(0xFFF9E7E3),
        const Color(0xFFB03A2E),
      ),
      FollowUpStatus.followUp => (const Color(0xFFEFF6DC), _limeDeep),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        status.label,
        style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: fg),
      ),
    );
  }
}

// ------------------------------------------------------------ اجزای مشترک
class _WhiteCard extends StatelessWidget {
  const _WhiteCard({
    super.key,
    required this.child,
    this.padding,
    this.borderColor,
    this.tint,
  });

  final Widget child;
  final EdgeInsets? padding;
  final Color? borderColor;
  final Color? tint;

  @override
  Widget build(BuildContext context) {
    // کارت‌های پیشخوان (KPI، اقدام سریع، بنتو، لیست‌ها) لیکوئید گلس‌اند؛
    // رنگ شیری نیمه‌شفاف خوانایی متن تیره را حفظ می‌کند.
    final panel = GlassPanel(
      radius: 24,
      padding: padding ?? const EdgeInsets.all(16),
      tint:
          tint ??
          (borderColor == null
              ? (context.pal.isDark
                    ? context.pal.surface.withValues(alpha: 0.88)
                    : Colors.white.withValues(alpha: 0.66))
              : borderColor!.withValues(alpha: 0.35)),
      child: child,
    );
    if (tint == null || borderColor == null) return panel;
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: borderColor!, width: 1.2),
      ),
      child: panel,
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    required this.title,
    required this.linkLabel,
    required this.onLink,
  });

  final String title;
  final String linkLabel;
  final VoidCallback onLink;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 14, 2, 9),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: context.pal.textPrimary,
              ),
            ),
          ),
          InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: onLink,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
              child: Text(
                linkLabel,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: _limeDeep,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyRow extends StatelessWidget {
  const _EmptyRow({
    required this.icon,
    required this.text,
    required this.actionLabel,
    required this.onAction,
    this.iconSize = 42,
  });

  final List<List<dynamic>> icon;
  final double iconSize;
  final String text;
  final String actionLabel;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: iconSize,
          height: iconSize,
          decoration: BoxDecoration(
            color: context.pal.surfaceAlt,
            shape: BoxShape.circle,
          ),
          child: HugeIcon(
            icon: icon,
            color: context.pal.textMuted,
            size: iconSize - 22,
          ),
        ),
        SizedBox(width: 11),
        Expanded(
          child: Text(
            text,
            style: TextStyle(fontSize: 12.5, color: context.pal.textMuted),
          ),
        ),
        TextButton(
          onPressed: onAction,
          style: TextButton.styleFrom(foregroundColor: _limeDeep),
          child: Text(
            actionLabel,
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
          ),
        ),
      ],
    );
  }
}

/// مبلغ خلاصه؛ صفر با واحد نمایش داده می‌شود تا خوانا باشد.
String _moneyShort(double value) =>
    value == 0 ? '۰ تومان' : Fmt.compactMoneyShort(value);
