import 'package:hugeicons/hugeicons.dart';

/// یک مقصد ناوبری در سایدبار/ناوبری پایین.
class NavDestination {
  const NavDestination({
    required this.label,
    required this.icon,
    required this.route,
    this.activeIcon,
    this.shortLabel,
  });

  final String label;
  final List<List<dynamic>> icon;
  final String route;
  final List<List<dynamic>>? activeIcon;
  final String? shortLabel;

  List<List<dynamic>> get iconResolved => activeIcon ?? icon;
}

const List<NavDestination> appDestinations = [
  NavDestination(label: 'پیشخوان', icon: HugeIcons.strokeRoundedDashboardSquare01, activeIcon: HugeIcons.strokeRoundedDashboardSquare01, route: '/dashboard'),
  NavDestination(label: 'نوبت‌ها', icon: HugeIcons.strokeRoundedCalendarCheckIn01, activeIcon: HugeIcons.strokeRoundedCalendarCheckIn01, route: '/appointments'),
  NavDestination(label: 'تقویم', icon: HugeIcons.strokeRoundedCalendar03, activeIcon: HugeIcons.strokeRoundedCalendar03, route: '/calendar'),
  NavDestination(label: 'مشتریان', icon: HugeIcons.strokeRoundedUserGroup, activeIcon: HugeIcons.strokeRoundedUserGroup, route: '/customers'),
  NavDestination(label: 'خدمات', icon: HugeIcons.strokeRoundedScissor, activeIcon: HugeIcons.strokeRoundedScissor, route: '/services'),
  NavDestination(label: 'پرسنل', icon: HugeIcons.strokeRoundedIdentification, activeIcon: HugeIcons.strokeRoundedIdentification, route: '/employees'),
  NavDestination(label: 'کیف پول من', icon: HugeIcons.strokeRoundedWallet01, activeIcon: HugeIcons.strokeRoundedWallet01, route: '/my-wallet'),
  NavDestination(label: 'پیامک', icon: HugeIcons.strokeRoundedMessage01, activeIcon: HugeIcons.strokeRoundedMessage01, route: '/sms'),
  NavDestination(label: 'گزارش‌ها', icon: HugeIcons.strokeRoundedChartLineData01, activeIcon: HugeIcons.strokeRoundedChartLineData01, route: '/reports'),
  NavDestination(label: 'فعالیت‌ها', icon: HugeIcons.strokeRoundedClock01, activeIcon: HugeIcons.strokeRoundedClock01, route: '/activity'),
  NavDestination(label: 'فاکتورها', icon: HugeIcons.strokeRoundedInvoice01, activeIcon: HugeIcons.strokeRoundedInvoice01, route: '/invoices'),
  NavDestination(label: 'مشتری‌های فروش', icon: HugeIcons.strokeRoundedUserGroup, activeIcon: HugeIcons.strokeRoundedUserGroup, route: '/business-customers'),
  NavDestination(label: 'پروژه‌ها', icon: HugeIcons.strokeRoundedFolder01, activeIcon: HugeIcons.strokeRoundedFolder01, route: '/projects'),
  NavDestination(label: 'چک‌ها', icon: HugeIcons.strokeRoundedCheckmarkBadge01, activeIcon: HugeIcons.strokeRoundedCheckmarkBadge01, route: '/checks'),
  NavDestination(label: 'پیش‌فاکتورها', icon: HugeIcons.strokeRoundedFile01, activeIcon: HugeIcons.strokeRoundedFile01, route: '/quotations'),
  NavDestination(label: 'انبارداری', icon: HugeIcons.strokeRoundedPackage, activeIcon: HugeIcons.strokeRoundedPackage, route: '/inventory'),
  NavDestination(label: 'حضور و غیاب', icon: HugeIcons.strokeRoundedClock01, activeIcon: HugeIcons.strokeRoundedClock01, route: '/attendance'),
  NavDestination(label: 'شیفت‌ها', icon: HugeIcons.strokeRoundedCalendar03, activeIcon: HugeIcons.strokeRoundedCalendar03, route: '/shifts'),
  NavDestination(label: 'مرخصی‌ها', icon: HugeIcons.strokeRoundedCalendar03, activeIcon: HugeIcons.strokeRoundedCalendar03, route: '/leave'),
  NavDestination(label: 'حقوق و پورسانت', icon: HugeIcons.strokeRoundedWallet01, activeIcon: HugeIcons.strokeRoundedWallet01, route: '/payroll'),
  NavDestination(label: 'دستیار هوش مصنوعی', icon: HugeIcons.strokeRoundedSparkles, activeIcon: HugeIcons.strokeRoundedSparkles, route: '/ai'),
  NavDestination(label: 'اشتراک و لایسنس', icon: HugeIcons.strokeRoundedKey01, activeIcon: HugeIcons.strokeRoundedKey01, route: '/subscription'),
  NavDestination(label: 'پشتیبان‌گیری', icon: HugeIcons.strokeRoundedCloudUpload, activeIcon: HugeIcons.strokeRoundedCloudUpload, route: '/backup'),
  NavDestination(label: 'ابری و همگام‌سازی', icon: HugeIcons.strokeRoundedCloud, activeIcon: HugeIcons.strokeRoundedCloud, route: '/cloud-settings'),
  NavDestination(label: 'راهنما و آموزش', icon: HugeIcons.strokeRoundedHelpCircle, activeIcon: HugeIcons.strokeRoundedHelpCircle, route: '/help'),
  NavDestination(label: 'تنظیمات', icon: HugeIcons.strokeRoundedSettings01, activeIcon: HugeIcons.strokeRoundedSettings01, route: '/settings'),
];

/// اقلام ناوبری پایین موبایل (مطابق تصویر مرجع).
const List<NavDestination> mobileDestinations = [
  NavDestination(label: 'پیشخوان', icon: HugeIcons.strokeRoundedHome01, activeIcon: HugeIcons.strokeRoundedHome01, route: '/dashboard'),
  NavDestination(label: 'نوبت‌ها', icon: HugeIcons.strokeRoundedCalendar03, activeIcon: HugeIcons.strokeRoundedCalendar03, route: '/appointments'),
  NavDestination(label: 'مشتریان', icon: HugeIcons.strokeRoundedUser, activeIcon: HugeIcons.strokeRoundedUser, route: '/customers'),
  NavDestination(label: 'فاکتورها', icon: HugeIcons.strokeRoundedInvoice01, activeIcon: HugeIcons.strokeRoundedInvoice01, route: '/invoices'),
  NavDestination(label: 'حضور و غیاب', icon: HugeIcons.strokeRoundedClock01, activeIcon: HugeIcons.strokeRoundedClock01, route: '/attendance'),
  NavDestination(label: 'شیفت‌ها', icon: HugeIcons.strokeRoundedCalendar03, activeIcon: HugeIcons.strokeRoundedCalendar03, route: '/shifts'),
  NavDestination(label: 'حقوق و پورسانت', icon: HugeIcons.strokeRoundedWallet01, activeIcon: HugeIcons.strokeRoundedWallet01, route: '/payroll'),
  NavDestination(label: 'دستیار هوش مصنوعی', icon: HugeIcons.strokeRoundedSparkles, activeIcon: HugeIcons.strokeRoundedSparkles, route: '/ai'),
  NavDestination(label: 'اشتراک و لایسنس', icon: HugeIcons.strokeRoundedKey01, activeIcon: HugeIcons.strokeRoundedKey01, route: '/subscription'),
  NavDestination(label: 'پشتیبان‌گیری', icon: HugeIcons.strokeRoundedCloudUpload, activeIcon: HugeIcons.strokeRoundedCloudUpload, route: '/backup'),
  NavDestination(label: 'ابری و همگام‌سازی', icon: HugeIcons.strokeRoundedCloud, activeIcon: HugeIcons.strokeRoundedCloud, route: '/cloud-settings'),
  NavDestination(label: 'تنظیمات', icon: HugeIcons.strokeRoundedSettings01, activeIcon: HugeIcons.strokeRoundedSettings01, route: '/settings'),
];
