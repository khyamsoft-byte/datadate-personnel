import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:go_router/go_router.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:provider/provider.dart';

import '../../app/theme/app_palette.dart';
import '../../app/theme/app_tokens.dart';
import '../../core/audio/nav_sound_service.dart';
import '../../core/motion/app_motion.dart';
import '../../core/utils/fa_num.dart';
import '../../data/local/app_database.dart';
import '../../features/business/business_provider.dart';
import '../../features/cloud/update_service.dart';
import '../../features/settings/presentation/providers/settings_provider.dart';
import 'nav_destinations.dart';

const _black = Color(0xFF141416);
const _lime = Color(0xFFBFE35C);

/// دسترسی صفحه‌ها به منوی کشویی پوسته (مثلاً همبرگر هدر پیشخوان).
class ShellMenuScope extends InheritedWidget {
  const ShellMenuScope({
    super.key,
    required this.openDrawer,
    required this.isMobile,
    required super.child,
  });

  final VoidCallback openDrawer;
  final bool isMobile;

  static ShellMenuScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ShellMenuScope>();

  @override
  bool updateShouldNotify(ShellMenuScope oldWidget) =>
      isMobile != oldWidget.isMobile;
}

BusinessSuiteProvider? _maybeBusiness(BuildContext context) {
  try {
    return context.watch<BusinessSuiteProvider>();
  } catch (_) {
    return null;
  }
}

void _showAccountPicker(BuildContext context, AppDatabase database) {
  showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (sheetContext) => SafeArea(
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'نقش و دسترسی',
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          for (final account in database.accessAccounts)
            ListTile(
              leading: HugeIcon(
                icon: account.id == database.currentAccessAccount.id
                    ? HugeIcons.strokeRoundedCheckmarkCircle01
                    : HugeIcons.strokeRoundedCircle,
              ),
              title: Text(account.name),
              subtitle: Text(
                database.accessRoleById(account.roleId)?.name ?? 'نقش نامشخص',
              ),
              onTap: () {
                database.switchLocalAccount(account.id);
                Navigator.pop(sheetContext);
              },
            ),
        ],
      ),
    ),
  );
}

/// اقدام دکمهٔ + وسط بر اساس بخش جاری.
class ContextAddAction {
  const ContextAddAction(this.label, this.route);
  final String label;
  final String? route; // null = شیت افزودن سریع
}

ContextAddAction contextAddAction(String location) {
  bool at(String r) => location == r || location.startsWith('$r/');
  if (at('/business-customers')) {
    return const ContextAddAction('مشتری جدید', '/business-customers?add=1');
  }
  if (at('/products')) {
    return const ContextAddAction('کالای جدید', '/products?add=product');
  }
  if (at('/inventory')) {
    return const ContextAddAction(
      'ثبت گردش',
      '/inventory?tab=movements&add=movement',
    );
  }
  if (at('/employees')) {
    return const ContextAddAction('افزودن پرسنل', '/employees/new');
  }
  if (at('/attendance') || at('/leave') || at('/shifts')) {
    return const ContextAddAction('ثبت حضور / مرخصی', null);
  }
  if (at('/payroll')) {
    return const ContextAddAction('محاسبه / فیش حقوقی', '/payroll');
  }
  if (at('/follow-ups/calendar')) {
    return const ContextAddAction('پیگیری جدید', '/follow-ups/calendar?add=1');
  }
  if (at('/follow-ups')) {
    return const ContextAddAction('پیگیری جدید', '/follow-ups?add=1');
  }
  if (at('/projects')) {
    return const ContextAddAction('پروژه جدید', '/projects?add=1');
  }
  if (at('/checks')) {
    return const ContextAddAction('ثبت چک', '/checks?add=1');
  }
  if (at('/quotations')) {
    return const ContextAddAction('پیش‌فاکتور جدید', '/quotations?add=1');
  }
  if (at('/settings') || at('/reports') || at('/business-reports')) {
    return const ContextAddAction('افزودن سریع', null);
  }
  return const ContextAddAction('فاکتور جدید', '/invoices/new');
}

/// انتخاب مقصد ناوبری: طولانی‌ترین مسیر منطبق برنده است تا مثلاً
/// «تقویم پیگیری روزانه» و «پیگیری مشتری‌ها» هم‌زمان فعال نشوند.
bool navDestinationSelected(String location, NavDestination destination) {
  bool matches(NavDestination d) =>
      location == d.route || location.startsWith('${d.route}/');
  if (!matches(destination)) return false;
  return !appDestinations.any(
    (d) => d.route.length > destination.route.length && matches(d),
  );
}

void runContextAdd(BuildContext context, String location) {
  final a = contextAddAction(location);
  if (a.route == null) {
    showQuickAddSheet(context);
  } else {
    context.push(a.route!);
  }
}

/// شیت «افزودن سریع» دکمهٔ + میانی ناوبری و سایدبار.
void showQuickAddSheet(BuildContext context) {
  final items = <(String, String, String)>[
    ('فاکتور جدید', 'assets/icons3d/invoice.png', '/invoices/new'),
    ('ثبت حضور', 'assets/icons3d/attendance.png', '/attendance'),
    ('افزودن پرسنل', 'assets/icons3d/personnel.png', '/employees/new'),
    ('ثبت چک', 'assets/icons3d/payroll.png', '/checks?add=1'),
    ('پیگیری جدید', 'assets/icons3d/reports.png', '/follow-ups?add=1'),
    ('مشتری جدید', 'assets/icons3d/personnel.png', '/business-customers?add=1'),
    ('درخواست مرخصی', 'assets/icons3d/attendance.png', '/leave'),
  ];
  showModalBottomSheet<void>(
    context: context,
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black.withValues(alpha: 0.35),
    isScrollControlled: true,
    useSafeArea: true,
    builder: (sheetContext) => Padding(
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 14),
      child: GlassContainer(
        useOwnLayer: true,
        shape: const LiquidRoundedSuperellipse(borderRadius: 28),
        child: Container(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
          decoration: BoxDecoration(
            color: _black.withValues(alpha: 0.92),
            borderRadius: BorderRadius.circular(28),
            border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'افزودن سریع',
                      style: TextStyle(
                        fontFamily: 'Lalezar',
                        fontSize: 19,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'بستن',
                    onPressed: () => Navigator.pop(sheetContext),
                    icon: const HugeIcon(
                      icon: HugeIcons.strokeRoundedCancel01,
                      color: Colors.white70,
                      size: 20,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              for (final (label, asset, route) in items)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Material(
                    color: Colors.white.withValues(alpha: 0.07),
                    borderRadius: BorderRadius.circular(18),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(18),
                      onTap: () {
                        Navigator.pop(sheetContext);
                        context.push(route);
                      },
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        child: Row(
                          children: [
                            Image.asset(
                              asset,
                              width: 38,
                              height: 38,
                              cacheWidth: 76,
                              cacheHeight: 76,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                label,
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                            const HugeIcon(
                              icon: HugeIcons.strokeRoundedArrowLeft01,
                              size: 18,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// پوستهٔ اصلی: سایدبار گلس دسکتاپ + منوی کشویی سه‌بعدی و ناوبری شناور موبایل.
/// مخفی‌کردن ناوبری پایین هنگام اسکرول فرم‌ها (مثلاً فاکتور جدید).
class ShellNavVisibility {
  static final ValueNotifier<bool> hidden = ValueNotifier<bool>(false);
}

class AppShell extends StatefulWidget {
  const AppShell({super.key, required this.child, required this.location});
  final Widget child;
  final String location;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  bool _drawerOpen = false;

  void _navigate(String route) {
    setState(() => _drawerOpen = false);
    if (widget.location == route) return;
    context.go(route);
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final database = context.watch<AppDatabase>();
    final aiEnabled = _maybeBusiness(context)?.aiSettings.enabled ?? false;
    final destinations = appDestinations
        .where((item) => database.canOpenNavigation(item.route))
        .where((item) => aiEnabled || item.route != '/ai')
        .toList();
    final useSidebar = width >= Breakpoints.tablet;
    final pal = context.pal;

    if (useSidebar) {
      return ShellMenuScope(
        isMobile: false,
        openDrawer: () {},
        child: Scaffold(
          backgroundColor: pal.background,
          body: Row(
            children: [
              AppSidebar(
                destinations: destinations,
                location: widget.location,
                expanded: width >= Breakpoints.desktop,
                onSelect: _navigate,
                onAdd: () => runContextAdd(context, widget.location),
              ),
              Expanded(child: widget.child),
            ],
          ),
        ),
      );
    }

    final reduceMotion = AppMotion.reduced(context);
    final drawerWidth = (width * 0.74).clamp(260.0, 330.0);

    return ShellMenuScope(
      isMobile: true,
      openDrawer: () => setState(() => _drawerOpen = true),
      child: Scaffold(
        backgroundColor: _black,
        extendBody: true,
        body: Stack(
          children: [
            // منوی کشویی پشت صفحه (سمت راست در RTL)
            Positioned.fill(
              child: Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    colors: [_black, Color(0xFF1E2A12)],
                    begin: Alignment.topRight,
                    end: Alignment.bottomLeft,
                  ),
                ),
                child: SafeArea(
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: SizedBox(
                      width: drawerWidth,
                      child: _DrawerContent(
                        destinations: destinations,
                        location: widget.location,
                        onSelect: _navigate,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            // صفحه با چرخش سه‌بعدی هنگام باز شدن منو
            AnimatedContainer(
              duration: reduceMotion
                  ? Duration.zero
                  : const Duration(milliseconds: 420),
              curve: Curves.easeOutCubic,
              transform: _drawerOpen
                  ? (Matrix4.identity()
                      ..setEntry(3, 2, 0.0012)
                      ..translateByDouble(-drawerWidth * 0.92, 0, 0, 1)
                      ..rotateY(0.30)
                      ..scaleByDouble(0.86, 0.86, 1, 1))
                  : Matrix4.identity(),
              transformAlignment: Alignment.centerRight,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(_drawerOpen ? 28 : 0),
                child: Stack(
                  children: [
                    Scaffold(
                      backgroundColor: pal.background,
                      extendBody: true,
                      // هر صفحه هدر خودش را دارد با ترتیب ثابت RTL:
                      // منو، عنوان، آیکون‌ها در گوشهٔ چپ.
                      body: widget.child,
                      bottomNavigationBar:
                          _drawerOpen ||
                              MediaQuery.viewInsetsOf(context).bottom > 0
                          ? null
                          : ValueListenableBuilder<bool>(
                              valueListenable: ShellNavVisibility.hidden,
                              builder: (context, navHidden, _) => AnimatedSlide(
                                offset: navHidden
                                    ? const Offset(0, 1.4)
                                    : Offset.zero,
                                duration: const Duration(milliseconds: 320),
                                curve: Curves.easeOutCubic,
                                child: AnimatedOpacity(
                                  opacity: navHidden ? 0 : 1,
                                  duration: const Duration(milliseconds: 240),
                                  child: IgnorePointer(
                                    ignoring: navHidden,
                                    // حرکت حباب و بلور ناوبری نباید صفحهٔ
                                    // زیرش را دوباره بکشد.
                                    child: RepaintBoundary(
                                      child: MobileBottomNav(
                                        location: widget.location,
                                        onSelect: _navigate,
                                        onAdd: () => runContextAdd(
                                          context,
                                          widget.location,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                    ),
                    if (_drawerOpen)
                      Positioned.fill(
                        child: GestureDetector(
                          onTap: () => setState(() => _drawerOpen = false),
                          child: Container(
                            color: Colors.black.withValues(alpha: 0.18),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// محتوای منوی کشویی: برند، کارت اشتراک، منو، پاصفحه.
class _DrawerContent extends StatelessWidget {
  const _DrawerContent({
    required this.destinations,
    required this.location,
    required this.onSelect,
  });

  final List<NavDestination> destinations;
  final String location;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) {
    final database = context.watch<AppDatabase>();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
          child: Row(
            children: [
              Image.asset(
                'assets/icons3d/dashboard.png',
                width: 42,
                height: 42,
                cacheWidth: 84,
                cacheHeight: 84,
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'دیتادیت',
                      style: TextStyle(
                        fontFamily: 'Lalezar',
                        fontSize: 23,
                        height: 1.1,
                        color: Colors.white,
                      ),
                    ),
                    Text(
                      'مدیریت پرسنل و کسب‌وکار',
                      style: TextStyle(fontSize: 10.5, color: _lime),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
          child: _SubscriptionCard(onTap: () => onSelect('/subscription')),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            children: [
              for (final destination in destinations)
                _DrawerItem(
                  destination: destination,
                  selected: navDestinationSelected(location, destination),
                  onTap: () => onSelect(destination.route),
                ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () => _showAccountPicker(context, database),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    children: [
                      _InitialAvatar(name: database.currentAccessAccount.name),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              database.currentAccessAccount.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                              ),
                            ),
                            Text(
                              database.currentAccessRoleName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 10.5,
                                color: Colors.white60,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  _FooterIconButton(
                    icon: HugeIcons.strokeRoundedHelpCircle,
                    tooltip: 'راهنما و آموزش',
                    onTap: () => onSelect('/help'),
                  ),
                  const SizedBox(width: 8),
                  _FooterIconButton(
                    icon: HugeIcons.strokeRoundedSettings01,
                    tooltip: 'ظاهر و تم',
                    onTap: () => onSelect('/settings/appearance'),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      AppVersion.displayFa,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.left,
                      style: const TextStyle(
                        fontSize: 10,
                        color: Colors.white38,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _FooterIconButton extends StatelessWidget {
  const _FooterIconButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final List<List<dynamic>> icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white.withValues(alpha: 0.08),
      shape: const CircleBorder(),
      child: IconButton(
        tooltip: tooltip,
        onPressed: onTap,
        icon: HugeIcon(icon: icon, color: _lime, size: 19),
      ),
    );
  }
}

class _InitialAvatar extends StatelessWidget {
  const _InitialAvatar({required this.name, this.size = 38});
  final String name;
  final double size;

  @override
  Widget build(BuildContext context) {
    final initial = name.trim().isEmpty
        ? '؟'
        : String.fromCharCode(name.trim().runes.first);
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: const BoxDecoration(color: _lime, shape: BoxShape.circle),
      child: Text(
        initial,
        style: TextStyle(
          fontSize: size * 0.42,
          fontWeight: FontWeight.w800,
          color: _black,
        ),
      ),
    );
  }
}

/// کارت لایسنس سالانه در منو: وضعیت واقعی و تعداد دستگاه (۱/۲ یا ۲/۲).
class _SubscriptionCard extends StatelessWidget {
  const _SubscriptionCard({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final business = _maybeBusiness(context);
    final lic = business?.annualLicense;
    final subtitle = lic != null && lic.isActive
        ? '${FaNum.ofInt(lic.daysLeft)} روز مانده • ${FaNum.ofInt(lic.devices.length)} از ۲ دستگاه'
        : 'یک لایسنس سالانه، دو دستگاه';
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                _lime.withValues(alpha: 0.22),
                Colors.white.withValues(alpha: 0.05),
              ],
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
            ),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: _lime.withValues(alpha: 0.35)),
          ),
          child: Row(
            children: [
              Image.asset(
                'assets/icons3d/license-diamond.png',
                width: 38,
                height: 38,
                cacheWidth: 76,
                cacheHeight: 76,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'لایسنس سالانه',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        fontSize: 10.5,
                        color: Colors.white70,
                      ),
                    ),
                  ],
                ),
              ),
              const HugeIcon(
                icon: HugeIcons.strokeRoundedArrowLeft01,
                size: 17,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DrawerItem extends StatelessWidget {
  const _DrawerItem({
    required this.destination,
    required this.selected,
    required this.onTap,
  });

  final NavDestination destination;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: Material(
        color: selected ? _lime : Colors.transparent,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              children: [
                HugeIcon(
                  icon: destination.icon,
                  size: 20,
                  color: selected ? _black : _lime,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    destination.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: selected ? FontWeight.w800 : FontWeight.w500,
                      color: selected ? _black : Colors.white,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// ناوبری پایین شناور: قرص مشکی با چهار تب (پیشخوان، فاکتورها، پرسنل،
/// حضور و غیاب) و دکمهٔ «+» دایره‌ای لیمویی جدا کنار قرص. تب انتخاب‌شده
/// باز می‌شود و آیکون و برچسبش داخل حباب شفاف ظریف گلس لیکوئید قرار
/// می‌گیرد؛ حباب با فیزیک فنری ژله‌ای (overshoot و کشش/فشردگی) بین
/// تب‌ها جابه‌جا می‌شود. شیشه‌ها با پکیج liquid_glass_widgets ساخته
/// می‌شوند (GlassContainer برای حباب و GlassIconButton برای دکمهٔ «+»).
class MobileBottomNav extends StatefulWidget {
  const MobileBottomNav({
    super.key,
    required this.location,
    required this.onSelect,
    required this.onAdd,
  });

  final String location;
  final ValueChanged<String> onSelect;
  final VoidCallback onAdd;

  @override
  State<MobileBottomNav> createState() => _MobileBottomNavState();
}

class _MobileBottomNavState extends State<MobileBottomNav>
    with SingleTickerProviderStateMixin {
  /// پیشرفت فنری حرکت حباب از مستطیل قبلی به مستطیل تب جدید؛ فنر
  /// اصلی ژله‌ای (جرم ۱، سختی ۲۱۰، میرایی ۱۵) با overshoot، پس
  /// کنترلر بدون کران است تا مقدار از ۱ رد شود و برگردد.
  late final AnimationController _bubble = AnimationController.unbounded(
    vsync: this,
    value: 1,
  );

  double _fromRight = 0;
  double _fromWidth = 0;
  bool _hasFromRect = false;
  double _startRight = 0;
  double _startWidth = 0;
  bool _pendingStart = false;

  int get _selectedIndex {
    for (var i = 0; i < mobileDestinations.length; i++) {
      final route = mobileDestinations[i].route;
      if (widget.location == route || widget.location.startsWith('$route/')) {
        return i;
      }
    }
    return -1;
  }

  @override
  void didUpdateWidget(MobileBottomNav oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.location == widget.location) return;
    final index = _selectedIndex;
    if (index < 0) return;
    final reduceMotion =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    if (reduceMotion) {
      _bubble.value = 1;
      return;
    }
    // انیمیشن اصلی ژله‌ای: فنر کم‌میرا (جرم ۱، سختی ۲۱۰، میرایی ۱۵)
    // با overshoot و برگشت؛ سرعت حرکت قبلی حفظ می‌شود.
    final velocity = _bubble.isAnimating ? _bubble.velocity : 0.0;
    _pendingStart = true;
    _bubble.animateWith(
      SpringSimulation(
        const SpringDescription(mass: 1, stiffness: 210, damping: 15),
        0,
        1,
        velocity,
      ),
    );
  }

  @override
  void dispose() {
    _bubble.dispose();
    super.dispose();
  }

  /// عرض هر اسلات: تب انتخاب‌شده باز است (آیکون + برچسب)، بقیه فقط آیکون.
  List<double> _slotWidths(double width, int selected) {
    if (selected < 0) return List.filled(4, width / 4);
    final selectedWidth = (width * .42).clamp(118.0, 148.0);
    final other = (width - selectedWidth) / 3;
    return [for (var i = 0; i < 4; i++) i == selected ? selectedWidth : other];
  }

  /// مستطیل حباب برای تب [index] به صورت (فاصله از راست، عرض) در RTL.
  /// حباب عمداً از اسلات خودش پهن‌تر است (۸ واحد از هر طرف) تا سرریز
  /// افقی‌اش نسبت به کانتینر ناوبری واضح دیده شود.
  (double, double) _bubbleRect(double width, int index) {
    final widths = _slotWidths(width, index);
    var right = -8.0;
    for (var i = 0; i < index; i++) {
      right += widths[i];
    }
    return (right, widths[index] + 16);
  }

  @override
  Widget build(BuildContext context) {
    final selected = _selectedIndex;
    final safeBottom = MediaQuery.paddingOf(context).bottom;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        // حالت بلوری ظریف پشت ناوبری: از وسط قرص تا پایین صفحه،
        // با بلر نرم و گرادیانی که به سمت بالا محو می‌شود تا محتوای
        // پشت ناوبری ملایم بلور شود و خود ناوبری خوانا بماند.
        Positioned(
          left: -14,
          right: -14,
          // از وسط قرص ناوبری تا پایین صفحه، تمام عرض پشت کانتینر
          top: 56,
          bottom: -(22 + safeBottom),
          child: const IgnorePointer(child: _NavCrystalBackdrop()),
        ),
        SafeArea(
          top: false,
          child: Padding(
            // فضای بالا/پایین کافی برای سرریز حباب بزرگ‌تر از قرص
            padding: const EdgeInsets.fromLTRB(14, 22, 14, 22),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                // دکمهٔ «+» سمت راست (شروع RTL) و قرص تب‌ها سمت چپ آن
                _AddButton(
                  onTap: widget.onAdd,
                  label: contextAddAction(widget.location).label,
                ),
                const SizedBox(width: 12),
                // قرص مشکی شناور تب‌ها
                Expanded(
                  child: RepaintBoundary(
                    child: SizedBox(
                      key: const ValueKey('nav-pill-container'),
                      height: 68,
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          // پس‌زمینهٔ قرص مشکی (فقط خودش بریده می‌شود تا
                          // حباب بزرگ‌تر از قرص سرریز کند)
                          Positioned.fill(
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(999),
                              child: BackdropFilter(
                                filter: ImageFilter.blur(
                                  sigmaX: 18,
                                  sigmaY: 18,
                                ),
                                child: Container(
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(999),
                                    color: _black.withValues(alpha: 0.82),
                                    border: Border.all(
                                      color: Colors.white.withValues(
                                        alpha: 0.14,
                                      ),
                                      width: 1,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          Container(
                            height: 68,
                            decoration: const BoxDecoration(
                              boxShadow: [
                                BoxShadow(
                                  color: Color(0x29000000),
                                  blurRadius: 32,
                                  spreadRadius: -6,
                                  offset: Offset(0, 12),
                                ),
                              ],
                            ),
                            child: LayoutBuilder(
                              builder: (context, constraints) {
                                final width = constraints.maxWidth;
                                final widths = _slotWidths(width, selected);
                                return Stack(
                                  clipBehavior: Clip.none,
                                  children: [
                                    if (selected >= 0)
                                      AnimatedBuilder(
                                        animation: _bubble,
                                        builder: (context, _) {
                                          final (toRight, toWidth) =
                                              _bubbleRect(width, selected);
                                          if (_pendingStart || !_hasFromRect) {
                                            _startRight = _hasFromRect
                                                ? _fromRight
                                                : toRight;
                                            _startWidth = _hasFromRect
                                                ? _fromWidth
                                                : toWidth;
                                            _pendingStart = false;
                                          }
                                          // مقدار فنر (با overshoot بالای ۱)
                                          final t = _bubble.value;
                                          final right =
                                              _startRight +
                                              (toRight - _startRight) * t;
                                          final bubbleWidth =
                                              _startWidth +
                                              (toWidth - _startWidth) * t;
                                          // برای حرکت بعدی، مستطیل جاری را نگه دار.
                                          _fromRight = right;
                                          _fromWidth = bubbleWidth;
                                          _hasFromRect = true;
                                          // کشش ژله‌ای اصلی از سرعت فنر:
                                          // stretch = 1 + min(|vel|*0.09, 0.38)
                                          // squash = 1 / sqrt(stretch)
                                          final velocity = _bubble.velocity;
                                          final double stretch =
                                              1 +
                                              math.min(
                                                velocity.abs() * 0.09,
                                                0.38,
                                              );
                                          final squash = 1 / math.sqrt(stretch);
                                          final flow = ((stretch - 1) / 0.38)
                                              .clamp(0.0, 1.0);
                                          // در RTL بزرگ‌شدن «right» یعنی حرکت
                                          // به سمت چپ صفحه.
                                          final movingLeft =
                                              (toRight - _startRight) > 0;
                                          final trailLength = 10 + 52 * flow;
                                          return Positioned.fill(
                                            child: Stack(
                                              // حباب از قرص بزرگ‌تر است و
                                              // نباید بریده شود
                                              clipBehavior: Clip.none,
                                              children: [
                                                // رد نور لیمویی نرم پشت حباب،
                                                // خلاف جهت حرکت و محوشونده.
                                                if (flow > .04)
                                                  Positioned(
                                                    key: const ValueKey(
                                                      'nav-liquid-trail',
                                                    ),
                                                    right: movingLeft
                                                        ? right -
                                                              trailLength +
                                                              bubbleWidth * .45
                                                        : right +
                                                              bubbleWidth * .55,
                                                    top: 17,
                                                    width: trailLength,
                                                    height: 34,
                                                    child: _LiquidTrail(
                                                      flow: flow,
                                                      movingLeft: movingLeft,
                                                    ),
                                                  ),
                                                Positioned(
                                                  key: const ValueKey(
                                                    'nav-liquid-bubble',
                                                  ),
                                                  right: right,
                                                  // حباب کمی کوچک‌تر ولی هنوز
                                                  // بزرگ‌تر از قرص (۶۸): ارتفاع
                                                  // ۸۲، سرریز ۷ از بالا و پایین
                                                  top: -7,
                                                  width: bubbleWidth,
                                                  height: 82,
                                                  child: Transform(
                                                    // کشش از لبهٔ جلویی آب
                                                    alignment: movingLeft
                                                        ? Alignment.centerLeft
                                                        : Alignment.centerRight,
                                                    // لنز هنگام جریان کمی
                                                    // بلند می‌شود (lift)
                                                    transform:
                                                        Matrix4.identity()
                                                          ..translateByDouble(
                                                            0,
                                                            -2.5 * flow,
                                                            0,
                                                            1,
                                                          )
                                                          ..scaleByDouble(
                                                            stretch,
                                                            squash,
                                                            1,
                                                            1,
                                                          ),
                                                    child: _LiquidBubble(
                                                      flow: flow,
                                                      phase: t,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          );
                                        },
                                      ),
                                    Row(
                                      children: [
                                        for (var i = 0; i < 4; i++)
                                          AnimatedContainer(
                                            duration: const Duration(
                                              milliseconds: 420,
                                            ),
                                            curve: Curves.easeOutCubic,
                                            width: widths[i],
                                            child: _NavSlot(
                                              destination:
                                                  mobileDestinations[i],
                                              selected: selected == i,
                                              onTap: () {
                                                var sound = true;
                                                try {
                                                  sound = context
                                                      .read<SettingsProvider>()
                                                      .navSoundEnabled;
                                                } catch (_) {}
                                                if (sound) {
                                                  NavSoundService.instance
                                                      .playDroplet();
                                                }
                                                widget.onSelect(
                                                  mobileDestinations[i].route,
                                                );
                                              },
                                            ),
                                          ),
                                      ],
                                    ),
                                  ],
                                );
                              },
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// پس‌زمینهٔ بلوری ظریف زیر ناوبری پایین: بلر نرم محتوای پشت ناوبری
/// با پوشش یخی گرادیانی که از پایین صفحه به سمت بالا محو می‌شود.
class _NavCrystalBackdrop extends StatelessWidget {
  const _NavCrystalBackdrop();

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final frost = dark ? _black : const Color(0xFF232B12);
    // بلوری گرادیانی پشت کانتینر ناوبری: چند نوار روی هم که شدت بلر و
    // پوشش یخی از بالا (کم) به پایین (زیاد) می‌رسد؛ هر نوار با ماسک
    // گرادیانی لبه‌هایش محو می‌شود تا محتوا زیرش دیده و بلور شود و
    // سطح کاملاً سفید/مات نشود.
    // شدت بلوری از پایین صفحه (قوی) تا نیمهٔ ناوبری (ضعیف) کم می‌شود؛
    // ته‌رنگ بسیار کم و شفاف است تا سطح سفید/مات نشود و محتوای
    // بلورشدهٔ پشت کانتینر در همهٔ بخش‌ها و تم‌ها دیده شود.
    const bands = <(double, double, double, double)>[
      // (شروع نسبی، پایان نسبی، سیگمای بلر، آلفای پوشش)
      (0.0, 0.55, 3.0, 0.008),
      (0.25, 0.8, 7.0, 0.018),
      (0.5, 1.0, 12.0, 0.05),
      (0.75, 1.0, 18.0, 0.085),
    ];
    return ClipRect(
      key: const ValueKey('nav-crystal-backdrop'),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final h = constraints.maxHeight;
          return Stack(
            children: [
              for (final (start, end, sigma, alpha) in bands)
                Positioned(
                  left: 0,
                  right: 0,
                  top: h * start,
                  height: h * (end - start),
                  child: ShaderMask(
                    blendMode: BlendMode.dstIn,
                    shaderCallback: (rect) => const LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Colors.transparent, Colors.black, Colors.black],
                      stops: [0, 0.45, 1],
                    ).createShader(rect),
                    child: BackdropFilter(
                      filter: ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
                      child: ColoredBox(
                        color: frost.withValues(
                          alpha: dark ? alpha * 1.6 : alpha,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

/// رد نور لیمویی نرم پشت حباب هنگام جاری‌شدن بین تب‌ها؛ خلاف جهت
/// حرکت کشیده و محو می‌شود تا حس جریان آب بدهد، بدون سایهٔ تند.
class _LiquidTrail extends StatelessWidget {
  const _LiquidTrail({required this.flow, required this.movingLeft});

  final double flow;
  final bool movingLeft;

  @override
  Widget build(BuildContext context) {
    // در تم شب رد نور هم خنثی و بدون ته‌رنگ لیمویی است.
    final dark = Theme.of(context).brightness == Brightness.dark;
    final trail = dark ? Colors.white : _lime;
    // گرادیان از سمت حباب (پررنگ‌تر) به دم رد (شفاف) محو می‌شود.
    final colors = [
      trail.withValues(alpha: .13 * flow),
      trail.withValues(alpha: .07 * flow),
      trail.withValues(alpha: 0),
    ];
    return IgnorePointer(
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(999),
          gradient: LinearGradient(
            begin: movingLeft ? Alignment.centerLeft : Alignment.centerRight,
            end: movingLeft ? Alignment.centerRight : Alignment.centerLeft,
            colors: colors,
          ),
          boxShadow: [
            BoxShadow(
              color: trail.withValues(alpha: .14 * flow),
              blurRadius: 18,
              spreadRadius: -4,
            ),
          ],
        ),
      ),
    );
  }
}

/// حباب گلس لیکوئید روی تب انتخاب‌شده: مات و براق، با ته‌رنگ و
/// درخشش سبز لیمویی نرم روی پس‌زمینهٔ تیره و موج ظریف پایین حباب
/// هنگام جریان (GlassContainer از پکیج liquid_glass_widgets).
class _LiquidBubble extends StatelessWidget {
  const _LiquidBubble({required this.flow, required this.phase});

  /// شدت جریان ۰ تا ۱ از سرعت فنر؛ درخشش لیمویی را بیشتر می‌کند.
  final double flow;

  /// پیشرفت حرکت برای فاز موج داخل حباب.
  final double phase;

  @override
  Widget build(BuildContext context) {
    // در تم شب حباب فقط شیشهٔ شفاف خنثی است؛ نه سفیدِ توپر و نه
    // ته‌رنگ لیمویی. در تم روشن ته‌رنگ لیمویی دارد.
    final dark = Theme.of(context).brightness == Brightness.dark;
    final tint = dark ? Colors.white : _lime;
    // لنز کریستالی بلندشدهٔ GlassTabBar (Slow-Motion Macro Refraction):
    // بر پایهٔ پریست ایندیکیتور iOS27 پکیج liquid_glass_widgets
    // (لنز پاراکسیال شفاف، rimShade بالا و rimLight داخلی) با ضخامت و
    // ضریب شکست بیشتر هنگام جریان تا لبهٔ منحنی محتوا را خم کند؛
    // پراکندگی رنگی ظریف فقط در حرکت دیده می‌شود. در تم شب شفافِ خنثی
    // (نه سفید توپر، نه ته‌رنگ لیمویی) و در تم روز ته‌رنگ لیمویی دارد.
    return GlassContainer(
      useOwnLayer: true,
      quality: GlassQuality.premium,
      shape: const LiquidRoundedSuperellipse(borderRadius: 46),
      color: tint.withValues(alpha: dark ? .03 : .10),
      settings: LiquidGlassSettings(
        glassColor: const Color.from(alpha: 0, red: 1, green: 1, blue: 1),
        thickness: 30 + 16 * flow,
        refractiveIndex: 1.20 + .09 * flow,
        lensModel: GlassLensModel.paraxial,
        blur: 0,
        frost: 0,
        saturation: dark ? 1.0 : 1.08,
        chromaticAberration: .30 * flow,
        lightAngle: math.pi / 2,
        lightIntensity: 0,
        ambientStrength: 0,
        fresnelStrength: 0,
        edgeAbsorption: 0,
        rimShade: 1,
        rimShadeEnds: .56,
        rimLight: 1.15,
        shadowElevation: 0,
        sizeAdaptive: true,
      ),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(46),
          color: tint.withValues(alpha: dark ? .02 : .05),
          border: Border.all(
            color: tint.withValues(alpha: dark ? .32 : .25 + .2 * flow),
            width: 0.8,
          ),
          boxShadow: [
            // درخشش نرم دور حباب
            BoxShadow(
              color: tint.withValues(alpha: dark ? .08 : .07 + .12 * flow),
              blurRadius: 18,
              spreadRadius: 1,
            ),
          ],
        ),
        child: Stack(
          children: [
            // ریم منحنی عکاسی ماکرو: برق آینه‌ای روی لبهٔ بالا و پایین
            // و نور لبه‌های کناری؛ با جریان قوی‌تر می‌شود.
            Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(
                  painter: _BubbleRimPainter(flow: flow, dark: dark),
                ),
              ),
            ),
            // موج آب ظریف پایین حباب هنگام جاری‌شدن
            if (flow > .03)
              Positioned(
                left: 10,
                right: 10,
                bottom: 5,
                height: 12,
                child: CustomPaint(
                  painter: _BubbleWavePainter(
                    flow: flow,
                    phase: phase,
                    dark: dark,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// ریم منحنی لنز حباب: قوس برق بالا/پایین و هایلایت لبه‌های کناری،
/// مثل شکست نور روی لبهٔ خمیدهٔ لنز کریستالی GlassTabBar.
class _BubbleRimPainter extends CustomPainter {
  const _BubbleRimPainter({required this.flow, required this.dark});

  final double flow;
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final rrect = RRect.fromRectAndRadius(
      rect.deflate(1),
      const Radius.circular(45),
    );
    // برق قوس بالا (پرنورتر در میانه، محو در دو سر)
    final topPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round
      ..shader = LinearGradient(
        colors: [
          Colors.white.withValues(alpha: 0),
          Colors.white.withValues(alpha: .55 + .35 * flow),
          Colors.white.withValues(alpha: 0),
        ],
      ).createShader(rect);
    canvas.drawArc(
      rrect.outerRect,
      math.pi * 1.08,
      math.pi * .84,
      false,
      topPaint,
    );
    // بازتاب قوس پایین، کم‌نورتر؛ در روز ته‌رنگ لیمویی، در شب خنثی
    final bottomPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..strokeCap = StrokeCap.round
      ..shader = LinearGradient(
        colors: [
          Colors.white.withValues(alpha: 0),
          (dark ? Colors.white : _lime).withValues(alpha: .28 + .3 * flow),
          Colors.white.withValues(alpha: 0),
        ],
      ).createShader(rect);
    canvas.drawArc(
      rrect.outerRect,
      math.pi * .12,
      math.pi * .76,
      false,
      bottomPaint,
    );
    // هایلایت عمودی لبه‌های کناری لنز
    for (final x in [2.5, size.width - 2.5]) {
      final sidePaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.1
        ..strokeCap = StrokeCap.round
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.white.withValues(alpha: 0),
            Colors.white.withValues(alpha: .30 + .35 * flow),
            Colors.white.withValues(alpha: 0),
          ],
        ).createShader(rect);
      canvas.drawLine(
        Offset(x, size.height * .30),
        Offset(x, size.height * .70),
        sidePaint,
      );
    }
  }

  @override
  bool shouldRepaint(_BubbleRimPainter old) =>
      old.flow != flow || old.dark != dark;
}

/// موج سینوسی ظریف داخل حباب؛ دامنه و شفافیتش با شدت جریان است.
class _BubbleWavePainter extends CustomPainter {
  const _BubbleWavePainter({
    required this.flow,
    required this.phase,
    this.dark = false,
  });

  final double flow;
  final double phase;
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = (dark ? Colors.white : _lime).withValues(alpha: .45 * flow)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round;
    final path = Path();
    final amplitude = 1.5 + 2.5 * flow;
    for (var x = 0.0; x <= size.width; x += 2) {
      final y =
          size.height / 2 +
          math.sin(x / size.width * math.pi * 2 + phase * math.pi * 3) *
              amplitude;
      if (x == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(_BubbleWavePainter old) =>
      old.flow != flow || old.phase != phase || old.dark != dark;
}

class _NavSlot extends StatelessWidget {
  const _NavSlot({
    required this.destination,
    required this.selected,
    required this.onTap,
  });

  final NavDestination destination;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    // روی حباب شفاف تم شب، آیکون و برچسب انتخاب‌شده سفید و خوانا‌اند.
    final selectedColor = Theme.of(context).brightness == Brightness.dark
        ? Colors.white
        : _lime;
    return Semantics(
      button: true,
      selected: selected,
      label: destination.label,
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: onTap,
        child: SizedBox(
          height: 68,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AnimatedScale(
                    // بزرگ‌نمایی لنز روی آیکون انتخاب‌شده و پرترشدن آن
                    // (outline ← filled در GlassTabBar) با خط ضخیم‌تر؛
                    // HugeIcons فقط استایل stroke دارد.
                    scale: selected ? 1.12 : 1,
                    duration: const Duration(milliseconds: 320),
                    curve: Curves.easeOutBack,
                    child: HugeIcon(
                      icon: destination.icon,
                      size: selected ? 25 : 23,
                      strokeWidth: selected ? 2.6 : 1.7,
                      color: selected ? selectedColor : const Color(0xFFB9B9C0),
                    ),
                  ),
                  AnimatedSize(
                    duration: const Duration(milliseconds: 380),
                    curve: Curves.easeOutCubic,
                    child: selected
                        ? TweenAnimationBuilder<double>(
                            tween: Tween(begin: 0, end: 1),
                            duration: const Duration(milliseconds: 420),
                            curve: const Interval(
                              .45,
                              1,
                              curve: Curves.easeOut,
                            ),
                            builder: (context, opacity, child) =>
                                Opacity(opacity: opacity, child: child),
                            child: Padding(
                              padding: const EdgeInsetsDirectional.only(
                                start: 7,
                              ),
                              child: Text(
                                destination.label,
                                maxLines: 1,
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w800,
                                  color: selectedColor,
                                ),
                              ),
                            ),
                          )
                        : const SizedBox.shrink(),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// دکمهٔ «+» دایره‌ای لیمویی جدا از قرص، گلس لیکوئید با GlassIconButton
/// پکیج liquid_glass_widgets؛ اقدامش متناسب با بخش جاری است.
class _AddButton extends StatelessWidget {
  const _AddButton({required this.onTap, required this.label});
  final VoidCallback onTap;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: label,
      child: Semantics(
        button: true,
        label: label,
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 260),
          transitionBuilder: (c, a) => ScaleTransition(scale: a, child: c),
          child: Container(
            key: ValueKey(label),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.18),
                  blurRadius: 24,
                  spreadRadius: -4,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: GlassIconButton(
              icon: const HugeIcon(
                icon: HugeIcons.strokeRoundedAdd01,
                color: _black,
                size: 30,
              ),
              onPressed: onTap,
              size: 64,
              iconSize: 30,
              iconColor: _black,
              tintColor: _lime,
              useOwnLayer: true,
              settings: LiquidGlassSettings(
                glassColor: _lime.withValues(alpha: .84),
                blur: 8,
                saturation: 1,
                backerColor: _lime.withValues(alpha: .88),
              ),
              semanticLabel: label,
            ),
          ),
        ),
      ),
    );
  }
}

/// سایدبار گلس دسکتاپ (مشکی/لیمویی).
class AppSidebar extends StatelessWidget {
  const AppSidebar({
    super.key,
    required this.destinations,
    required this.location,
    required this.expanded,
    required this.onSelect,
    required this.onAdd,
  });

  final List<NavDestination> destinations;
  final String location;
  final bool expanded;
  final ValueChanged<String> onSelect;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final database = context.watch<AppDatabase>();
    final width = expanded ? 252.0 : 86.0;
    return AnimatedContainer(
      duration: AppDurations.normal,
      curve: Curves.easeOutCubic,
      width: width,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [_black, Color(0xFF1B2410)],
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
        ),
        border: Border(left: BorderSide(color: Color(0xFF2C2C33))),
      ),
      child: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            // هنگام انیمیشن عرض سایدبار، محتوای باز فقط وقتی جا هست نمایش داده می‌شود.
            final expanded = this.expanded && constraints.maxWidth > 170;
            return Column(
              children: [
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    expanded ? 18 : 10,
                    18,
                    expanded ? 18 : 10,
                    6,
                  ),
                  child: Row(
                    mainAxisAlignment: expanded
                        ? MainAxisAlignment.start
                        : MainAxisAlignment.center,
                    children: [
                      Image.asset(
                        'assets/icons3d/dashboard.png',
                        width: 40,
                        height: 40,
                        cacheWidth: 80,
                        cacheHeight: 80,
                      ),
                      if (expanded) ...[
                        const SizedBox(width: 10),
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'دیتادیت',
                                style: TextStyle(
                                  fontFamily: 'Lalezar',
                                  fontSize: 22,
                                  height: 1.1,
                                  color: Colors.white,
                                ),
                              ),
                              Text(
                                'مدیریت پرسنل و کسب‌وکار',
                                style: TextStyle(fontSize: 10, color: _lime),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (expanded)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 10, 14, 4),
                    child: _SubscriptionCard(
                      onTap: () => onSelect('/subscription'),
                    ),
                  ),
                Expanded(
                  child: ListView(
                    padding: EdgeInsets.symmetric(
                      horizontal: expanded ? 12 : 10,
                      vertical: 10,
                    ),
                    children: [
                      for (final destination in destinations)
                        _SidebarItem(
                          destination: destination,
                          selected: navDestinationSelected(
                            location,
                            destination,
                          ),
                          expanded: expanded,
                          onTap: () => onSelect(destination.route),
                        ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Tooltip(
                    message: contextAddAction(location).label,
                    child: Material(
                      shape: const CircleBorder(),
                      elevation: 3,
                      child: InkWell(
                        customBorder: const CircleBorder(),
                        onTap: onAdd,
                        child: const SizedBox(
                          width: 48,
                          height: 48,
                          child: Center(
                            child: HugeIcon(
                              icon: HugeIcons.strokeRoundedAdd01,
                              color: _black,
                              size: 24,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const Divider(color: Color(0xFF2C2C33), height: 1),
                Padding(
                  padding: EdgeInsets.all(expanded ? 12 : 8),
                  child: expanded
                      ? Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            InkWell(
                              borderRadius: BorderRadius.circular(14),
                              onTap: () =>
                                  _showAccountPicker(context, database),
                              child: Row(
                                children: [
                                  _InitialAvatar(
                                    name: database.currentAccessAccount.name,
                                    size: 36,
                                  ),
                                  const SizedBox(width: 9),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          database.currentAccessAccount.name,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w700,
                                            color: Colors.white,
                                          ),
                                        ),
                                        Text(
                                          database.currentAccessRoleName,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 10,
                                            color: Colors.white60,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                _FooterIconButton(
                                  icon: HugeIcons.strokeRoundedHelpCircle,
                                  tooltip: 'راهنما و آموزش',
                                  onTap: () => onSelect('/help'),
                                ),
                                const SizedBox(width: 8),
                                _FooterIconButton(
                                  icon: HugeIcons.strokeRoundedSettings01,
                                  tooltip: 'ظاهر و تم',
                                  onTap: () => onSelect('/settings/appearance'),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    AppVersion.displayFa,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    textAlign: TextAlign.left,
                                    style: const TextStyle(
                                      fontSize: 9.5,
                                      color: Colors.white38,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        )
                      : Center(
                          child: IconButton(
                            tooltip: 'نقش و دسترسی',
                            onPressed: () =>
                                _showAccountPicker(context, database),
                            icon: _InitialAvatar(
                              name: database.currentAccessAccount.name,
                              size: 34,
                            ),
                          ),
                        ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _SidebarItem extends StatelessWidget {
  const _SidebarItem({
    required this.destination,
    required this.selected,
    required this.expanded,
    required this.onTap,
  });

  final NavDestination destination;
  final bool selected;
  final bool expanded;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 3),
      child: Tooltip(
        message: expanded ? '' : destination.label,
        child: Material(
          color: selected ? _lime : Colors.transparent,
          borderRadius: BorderRadius.circular(14),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: onTap,
            child: AnimatedContainer(
              duration: AppDurations.fast,
              padding: EdgeInsets.symmetric(
                horizontal: expanded ? 12 : 0,
                vertical: 8,
              ),
              child: Row(
                mainAxisAlignment: expanded
                    ? MainAxisAlignment.start
                    : MainAxisAlignment.center,
                children: [
                  HugeIcon(
                    icon: destination.icon,
                    size: 19,
                    color: selected ? _black : _lime,
                  ),
                  if (expanded) ...[
                    const SizedBox(width: 11),
                    Expanded(
                      child: Text(
                        destination.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: selected
                              ? FontWeight.w800
                              : FontWeight.w500,
                          color: selected ? _black : Colors.white,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// نمایش شماره صفحه‌ها برای هدرها.
String faCount(int value) => FaNum.ofInt(value);
