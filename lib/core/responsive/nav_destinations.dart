import 'package:hugeicons/hugeicons.dart';

/// یک مقصد ناوبری در سایدبار/منوی کشویی/ناوبری پایین.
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

/// مقصدهای سایدبار دسکتاپ و منوی کشویی موبایل — فقط ماژول‌های
/// مدیریت پرسنل و کسب‌وکار (مسیرهای موجود در روتر).
const List<NavDestination> appDestinations = [
  NavDestination(
    label: 'پیشخوان',
    icon: HugeIcons.strokeRoundedHome01,
    route: '/dashboard',
  ),
  NavDestination(
    label: 'پرسنل',
    icon: HugeIcons.strokeRoundedUserGroup,
    route: '/employees',
  ),
  NavDestination(
    label: 'حضور و غیاب',
    icon: HugeIcons.strokeRoundedClock01,
    route: '/attendance',
  ),
  NavDestination(
    label: 'شیفت‌ها',
    icon: HugeIcons.strokeRoundedCalendar03,
    route: '/shifts',
  ),
  NavDestination(
    label: 'مرخصی‌ها',
    icon: HugeIcons.strokeRoundedBeach02,
    route: '/leave',
  ),
  NavDestination(
    label: 'حقوق و پورسانت',
    icon: HugeIcons.strokeRoundedWallet01,
    route: '/payroll',
  ),
  NavDestination(
    label: 'فاکتورها',
    icon: HugeIcons.strokeRoundedInvoice01,
    route: '/invoices',
  ),
  NavDestination(
    label: 'تاریخچه فاکتورها',
    icon: HugeIcons.strokeRoundedFile01,
    route: '/invoice-history',
  ),
  NavDestination(
    label: 'پیش‌فاکتورها',
    icon: HugeIcons.strokeRoundedFileEdit,
    route: '/quotations',
  ),
  NavDestination(
    label: 'مشتری‌های فروش',
    icon: HugeIcons.strokeRoundedUserGroup,
    route: '/business-customers',
  ),
  NavDestination(
    label: 'پیگیری مشتری‌ها',
    icon: HugeIcons.strokeRoundedCustomerSupport,
    route: '/follow-ups',
  ),
  NavDestination(
    label: 'تقویم پیگیری روزانه',
    icon: HugeIcons.strokeRoundedCalendarCheck,
    route: '/follow-ups/calendar',
  ),
  NavDestination(
    label: 'پروژه‌ها',
    icon: HugeIcons.strokeRoundedFolder01,
    route: '/projects',
  ),
  NavDestination(
    label: 'چک‌ها',
    icon: HugeIcons.strokeRoundedCheckmarkBadge01,
    route: '/checks',
  ),
  NavDestination(
    label: 'کالا و انبارداری',
    icon: HugeIcons.strokeRoundedPackage,
    route: '/inventory',
  ),
  NavDestination(
    label: 'گزارش‌ها',
    icon: HugeIcons.strokeRoundedChartLineData01,
    route: '/business-reports',
  ),
  NavDestination(
    label: 'فعالیت‌ها',
    icon: HugeIcons.strokeRoundedActivity01,
    route: '/activity',
  ),
  NavDestination(
    label: 'دستیار هوش مصنوعی',
    icon: HugeIcons.strokeRoundedSparkles,
    route: '/ai',
  ),
  NavDestination(
    label: 'پروفایل کسب‌وکار',
    icon: HugeIcons.strokeRoundedIdentification,
    route: '/business-profile',
  ),
  NavDestination(
    label: 'اشتراک و لایسنس',
    icon: HugeIcons.strokeRoundedKey01,
    route: '/subscription',
  ),
  NavDestination(
    label: 'جستجوی سراسری',
    icon: HugeIcons.strokeRoundedSearch01,
    route: '/search',
  ),
  NavDestination(
    label: 'ایمپورت اکسل',
    icon: HugeIcons.strokeRoundedFileImport,
    route: '/import',
  ),
  NavDestination(
    label: 'پشتیبان‌گیری',
    icon: HugeIcons.strokeRoundedCloudUpload,
    route: '/backup',
  ),
  NavDestination(
    label: 'ابری و همگام‌سازی',
    icon: HugeIcons.strokeRoundedCloud,
    route: '/cloud-settings',
  ),
  NavDestination(
    label: 'راهنما و آموزش',
    icon: HugeIcons.strokeRoundedHelpCircle,
    route: '/help',
  ),
  NavDestination(
    label: 'تنظیمات',
    icon: HugeIcons.strokeRoundedSettings01,
    route: '/settings',
  ),
];

/// اقلام ناوبری پایین موبایل: پیشخوان، فاکتورها، «+» میانی، پرسنل،
/// حضور و غیاب. بقیهٔ بخش‌ها از منوی کشویی در دسترس‌اند.
/// دکمهٔ «+» در پوسته ساخته می‌شود؛ این فهرست فقط مقصدهای مسیردار است
/// و ترتیب آن از راست (شروع RTL) به چپ است.
const List<NavDestination> mobileDestinations = [
  NavDestination(
    label: 'پیشخوان',
    icon: HugeIcons.strokeRoundedHome01,
    route: '/dashboard',
  ),
  NavDestination(
    label: 'فاکتورها',
    icon: HugeIcons.strokeRoundedInvoice01,
    route: '/invoices',
  ),
  NavDestination(
    label: 'پرسنل',
    icon: HugeIcons.strokeRoundedUserGroup,
    route: '/employees',
  ),
  NavDestination(
    label: 'حضور و غیاب',
    icon: HugeIcons.strokeRoundedClock01,
    route: '/attendance',
  ),
];
