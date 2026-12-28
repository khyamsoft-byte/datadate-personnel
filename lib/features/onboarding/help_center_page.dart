import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/widgets/animated_search_border.dart';

import '../../core/motion/app_motion.dart';
import '../../core/widgets/app_page.dart';

class _Section {
  const _Section(this.title, this.body, this.route, this.icon);
  final String title, body, route;
  final String icon;
}

const _sections = <_Section>[
  _Section(
    'پیشخوان',
    'خلاصه امروز: فروش، پرسنل حاضر، فاکتورهای باز، چک‌های نزدیک سررسید، نمودار هفته و پیگیری‌های پیش رو. با چیپ‌های دوره (امروز/هفته/ماه/سال جاری) شاخص‌ها را جابه‌جا کنید و از اقدام‌های سریع به هر بخش بروید.',
    '/dashboard',
    'dashboard',
  ),
  _Section(
    'پیگیری مشتری‌ها',
    'برای هر مشتری تاریخ و ساعت شمسی پیگیری ثبت کنید و وضعیت آن را مشخص کنید: در انتظار، موفق، ناموفق یا پیگیری. پیگیری‌های ۱۴ روز آینده و آخرین پیگیری‌ها در پیشخوان نمایش داده می‌شوند.',
    '/follow-ups',
    'reports',
  ),
  _Section(
    'پرسنل',
    'افزودن و ویرایش پرسنل، نقش، حقوق ثابت و درصد پورسانت هر نفر و عملکرد فروش ماه جاری.',
    '/employees',
    'personnel',
  ),
  _Section(
    'حضور و غیاب',
    'ثبت ورود و خروج با دکمه یا کد QR، محاسبه خودکار تأخیر و اضافه‌کاری و تقویم حضور هر نفر.',
    '/attendance',
    'attendance',
  ),
  _Section(
    'شیفت‌ها',
    'برنامه هفتگی شیفت، درخواست جابه‌جایی شیفت و درخواست مرخصی.',
    '/shifts',
    'shifts',
  ),
  _Section(
    'حقوق و پورسانت',
    'محاسبه خودکار حقوق ثابت + پورسانت فروش شخصی + پاداش − کسورات و صدور فیش حقوقی PDF.',
    '/payroll',
    'payroll',
  ),
  _Section(
    'مشتری‌های فروش',
    'اول مشتری را بسازید؛ بعد همه فاکتورها زیر نام او صادر می‌شود. پروفایل مشتری مرکز تاریخچه، مانده بدهی و دکمه «فاکتور جدید» است.',
    '/business-customers',
    'personnel',
  ),
  _Section(
    'فاکتورها',
    'صدور فاکتور با سربرگ‌های متنوع، لوگو، مهر و امضا، مبلغ به حروف، QR و PDF. تاریخچه کامل با جستجو و فیلتر و پرداخت‌های جزئی.',
    '/invoices',
    'invoice',
  ),
  _Section(
    'پیش‌فاکتورها',
    'پیش‌فاکتور برای مشتری با تاریخ اعتبار؛ با یک ضربه به فاکتور تبدیل می‌شود.',
    '/quotations',
    'invoice',
  ),
  _Section(
    'پروژه‌ها و سود',
    'برای هر پروژه مواد اولیه، هزینه پرسنل و سایر هزینه‌ها جدا حساب می‌شود؛ سود = درآمد − مواد − پرسنل − سایر هزینه‌ها، همراه حاشیه سود و نمودار.',
    '/projects',
    'reports',
  ),
  _Section(
    'چک‌ها',
    'چک‌های دریافتی و پرداختی، سررسید جلالی، یادآوری قبل از سررسید و علامت‌گذاری وصول‌شده یا برگشتی.',
    '/checks',
    'license',
  ),
  _Section(
    'انبارداری',
    'موجودی کالا و مواد، هشدار حداقل موجودی، ورود و خروج انبار و گزارش ارزش انبار. با صدور فاکتور موجودی کم می‌شود.',
    '/inventory',
    'backup',
  ),
  _Section(
    'دستیار هوش مصنوعی',
    'با کلید API خودتان فعال می‌شود؛ درباره فروش و عملکرد پرسنل بپرسید یا از متن فاکتور بسازید. پیش‌فرض خاموش است.',
    '/ai',
    'ai',
  ),
  _Section(
    'پشتیبان‌گیری',
    'پشتیبان‌گیری در Google Drive یا فایل JSON، زمان‌بندی خودکار روزانه/هفتگی و بازیابی با تأیید.',
    '/backup',
    'backup',
  ),
  _Section(
    'اشتراک و لایسنس',
    'یک لایسنس سالانه برای دو دستگاه؛ فعال‌سازی، روزهای باقی‌مانده، دستگاه‌ها و تمدید.',
    '/subscription',
    'subscription',
  ),
  _Section(
    'به‌روزرسانی',
    'بررسی نسخه جدید از داخل اپ در بخش ابری و همگام‌سازی؛ تغییرات هر نسخه به فارسی نمایش داده می‌شود.',
    '/cloud-settings',
    'settings',
  ),
  _Section(
    'گزارش‌ها',
    'گزارش فروش، حقوق، حضور، پروژه و انبار با خروجی CSV و Excel (xlsx).',
    '/business-reports',
    'reports',
  ),
  _Section(
    'فاکتور صوتی و هوش مصنوعی',
    'در فاکتور جدید تب «هوش مصنوعی» را بزنید و بگویید: «برای آقای رضایی دو تا شامپو ۱۸۰ تومن». متن گفته‌شده و پیش‌نمایش قابل ویرایش است و ذخیره فقط با تأیید شماست. سوییچ اصلی هوش مصنوعی در تنظیمات پیش‌فرض خاموش است؛ خاموش یعنی تجزیهٔ محلی و هیچ درخواستی ارسال نمی‌شود. با کلید خودتان OpenAI، Gemini، Anthropic یا سرویس سازگار با OpenAI وصل می‌شود.',
    '/invoices/new',
    'ai',
  ),
  _Section(
    'مرخصی‌ها',
    'مرخصی استحقاقی، استعلاجی، بدون حقوق و ساعتی؛ تأیید مدیر، مانده و سهمیه و اثر مرخصی بدون حقوق روی حقوق.',
    '/leave',
    'attendance',
  ),
  _Section(
    'تقویم پیگیری روزانه',
    'تقویم شمسی پیگیری‌ها، فاکتورهای سررسیدشده و چک‌ها با خلاصهٔ ماه و برنامهٔ هر روز.',
    '/follow-ups/calendar',
    'reports',
  ),
  _Section(
    'تاریخچه فاکتورها',
    'جستجو و فیلتر همهٔ فاکتورها، وضعیت پرداخت، مانده و پرداخت‌های جزئی هر فاکتور.',
    '/invoice-history',
    'invoice',
  ),
  _Section(
    'ایمپورت اکسل',
    'وارد کردن کالا و مشتری از فایل xlsx یا CSV در چهار مرحله با تطبیق خودکار ستون‌ها، تشخیص تکراری و ذخیره فقط با تأیید شما.',
    '/import',
    'backup',
  ),
  _Section(
    'جستجوی سراسری',
    'جستجو در فاکتور، مشتری، کالا و پیگیری با نام، تماس، شمارهٔ فاکتور یا بارکد؛ با ارقام فارسی و لاتین.',
    '/search',
    'reports',
  ),
  _Section(
    'ابری و همگام‌سازی',
    'اتصال Supabase با آدرس پروژه و کلید anon، ورود با ایمیل یا کد یک‌بارمصرف، صف آفلاین و وضعیت همگام‌سازی و Realtime. بدون اتصال، حالت محلی کامل کار می‌کند.',
    '/cloud-settings',
    'settings',
  ),
  _Section(
    'تنظیمات',
    'اشتراک، تنظیمات عمومی، تنظیمات فاکتور (چاپ، تسویه، قالب، مالی)، تگ‌های رنگی، هوش مصنوعی و بررسی به‌روزرسانی.',
    '/settings',
    'settings',
  ),
  _Section(
    'پروفایل کسب‌وکار',
    'نام، لوگو، مهر و امضا و اطلاعات فروشنده که روی سربرگ فاکتور چاپ می‌شود.',
    '/business-profile',
    'personnel',
  ),
  _Section(
    'فعالیت‌ها',
    'ردگیری رویدادهای سیستم و تغییرات مهم داده‌ها.',
    '/activity',
    'reports',
  ),
];

const _checklist = <(String, String)>[
  ('پروفایل کسب‌وکار را کامل کن (لوگو، مهر، امضا)', '/invoices'),
  ('اولین پرسنل را اضافه کن', '/employees'),
  ('اولین مشتری را بساز', '/business-customers'),
  ('اولین فاکتور را صادر کن', '/invoices'),
  ('یک کالا به انبار اضافه کن', '/inventory'),
  ('از داده‌ها پشتیبان بگیر', '/backup'),
  ('لایسنس سالانه را فعال کن', '/subscription'),
];

/// مرکز راهنما: توضیح همه بخش‌ها + جستجو + چک‌لیست شروع سریع + پخش دوباره آموزش.
class HelpCenterPage extends StatefulWidget {
  const HelpCenterPage({super.key});
  @override
  State<HelpCenterPage> createState() => _HelpCenterPageState();
}

class _HelpCenterPageState extends State<HelpCenterPage> {
  String _query = '';
  final Set<int> _done = {};

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((p) {
      final saved = p.getStringList('quick_start_done') ?? [];
      if (mounted) setState(() => _done.addAll(saved.map(int.parse)));
    });
  }

  Future<void> _toggle(int i) async {
    setState(() => _done.contains(i) ? _done.remove(i) : _done.add(i));
    final p = await SharedPreferences.getInstance();
    await p.setStringList('quick_start_done', _done.map((e) => '$e').toList());
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    String norm(String v) => v
        .replaceAll('ي', 'ی')
        .replaceAll('ك', 'ک')
        .replaceAll('‌', ' ')
        .toLowerCase();
    final q = norm(_query);
    final items = _sections
        .where(
          (s) =>
              q.isEmpty ||
              norm(s.title).contains(q) ||
              norm(s.body).contains(q),
        )
        .toList();
    return PageScaffold(
      title: 'راهنما و آموزش',
      subtitle: 'توضیح همه بخش‌های دیتادیت',
      icon: HugeIcons.strokeRoundedHelpCircle,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // شروع سریع
          Card(
            color: const Color(0xFF141416),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(24),
            ),
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Image.asset(
                        'assets/icons3d/dashboard.webp',
                        width: 44,
                        height: 44,
                        cacheWidth: 88,
                        cacheHeight: 88,
                        errorBuilder: (_, _, _) => const SizedBox(width: 44),
                      ),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Text(
                          'شروع سریع',
                          style: TextStyle(
                            fontFamily: 'Lalezar',
                            fontSize: 22,
                            color: Colors.white,
                          ),
                        ),
                      ),
                      Text(
                        '${_done.length} از ${_checklist.length}',
                        style: const TextStyle(
                          color: Color(0xFFBFE35C),
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(99),
                    child: LinearProgressIndicator(
                      value: _checklist.isEmpty
                          ? 0
                          : _done.length / _checklist.length,
                      minHeight: 8,
                      backgroundColor: Colors.white24,
                      color: const Color(0xFFBFE35C),
                    ),
                  ),
                  const SizedBox(height: 8),
                  for (var i = 0; i < _checklist.length; i++)
                    ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: Checkbox(
                        value: _done.contains(i),
                        onChanged: (_) => _toggle(i),
                        activeColor: const Color(0xFFBFE35C),
                        checkColor: Colors.black,
                        side: const BorderSide(color: Colors.white54),
                      ),
                      title: Text(
                        _checklist[i].$1,
                        style: TextStyle(
                          color: Colors.white,
                          decoration: _done.contains(i)
                              ? TextDecoration.lineThrough
                              : null,
                        ),
                      ),
                      trailing: HugeIcon(
                        icon: HugeIcons.strokeRoundedArrowLeft01,
                        color: const Color(0xFFBFE35C),
                        size: 20,
                      ),
                      onTap: () => context.go(_checklist[i].$2),
                    ),
                  const SizedBox(height: 6),
                  OutlinedButton.icon(
                    onPressed: () => showOnboarding(context),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFFBFE35C),
                      side: const BorderSide(color: Color(0xFFBFE35C)),
                    ),
                    icon: HugeIcon(
                      icon: HugeIcons.strokeRoundedPlay,
                      size: 18,
                      color: const Color(0xFFBFE35C),
                    ),
                    label: const Text('پخش دوباره آموزش شروع'),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          AnimatedSearchBottomBorder(
            child: TextField(
              onChanged: (v) => setState(() => _query = v.trim()),
              decoration: InputDecoration(
                hintText: 'جستجو در راهنما…',
                prefixIcon: Padding(
                  padding: const EdgeInsets.all(12),
                  child: HugeIcon(
                    icon: HugeIcons.strokeRoundedSearch01,
                    size: 20,
                  ),
                ),
                border: InputBorder.none,
              ),
            ),
          ),
          const SizedBox(height: 16),
          if (items.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 40),
              child: Column(
                children: [
                  Image.asset(
                    'assets/icons3d/ai.webp',
                    width: 84,
                    height: 84,
                    cacheWidth: 168,
                    cacheHeight: 168,
                    errorBuilder: (_, _, _) => const SizedBox(height: 84),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'چیزی پیدا نشد',
                    style: TextStyle(fontFamily: 'Lalezar', fontSize: 20),
                  ),
                  const Text(
                    'عبارت دیگری را امتحان کنید.',
                    style: TextStyle(color: Colors.grey),
                  ),
                ],
              ),
            )
          else
            for (var i = 0; i < items.length; i++)
              StaggeredEntrance(
                index: i,
                child: Card(
                  margin: const EdgeInsets.only(bottom: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: ListTile(
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 10,
                    ),
                    leading: Image.asset(
                      'assets/icons3d/${items[i].icon}.webp',
                      width: 48,
                      height: 48,
                      cacheWidth: 96,
                      cacheHeight: 96,
                      errorBuilder: (_, _, _) => const SizedBox(width: 48),
                    ),
                    title: Text(
                      items[i].title,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                    subtitle: Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        items[i].body,
                        style: theme.textTheme.bodyMedium,
                      ),
                    ),
                    trailing: HugeIcon(
                      icon: HugeIcons.strokeRoundedArrowLeft01,
                      size: 20,
                    ),
                    onTap: () => context.go(items[i].route),
                  ),
                ),
              ),
        ],
      ),
    );
  }
}

const _slides = <(String, String, String)>[
  (
    'dashboard',
    'به دیتادیت خوش آمدید',
    'مدیریت پرسنل، فاکتور، پروژه و سود کسب‌وکارتان در یک جا — برای همه کسب‌وکارها.',
  ),
  (
    'personnel',
    'پرسنل و حضور و غیاب',
    'پرسنل را با حقوق و پورسانت اضافه کنید؛ ورود و خروج، شیفت و مرخصی خودکار ثبت می‌شود.',
  ),
  (
    'invoice',
    'مشتری، بعد فاکتور',
    'اول مشتری ساخته می‌شود، بعد فاکتورها زیر نام او با سربرگ، مهر و امضای شما صادر می‌شود.',
  ),
  (
    'reports',
    'سود هر پروژه',
    'مواد اولیه و هزینه پرسنل هر پروژه جدا حساب می‌شود تا سود واقعی را ببینید.',
  ),
  (
    'ai',
    'بگو، فاکتورش می‌کنم',
    'در فاکتور جدید با صدا یا متن فاکتور بسازید؛ پیش‌نمایش قابل ویرایش است و ذخیره فقط با تأیید شماست.',
  ),
  (
    'reports',
    'گزارش و خروجی',
    'گزارش فروش، حقوق و حضور با خروجی CSV و Excel؛ به‌روزرسانی هم از داخل اپ بررسی می‌شود.',
  ),
  (
    'backup',
    'پشتیبان و امنیت',
    'از داده‌ها در Google Drive پشتیبان بگیرید و هر وقت خواستید بازیابی کنید.',
  ),
];

/// آموزش شروع: اسلایدهای شیشه‌ای با آیکون سه‌بعدی، رد کردن/بعدی و نقطه پیشرفت.
Future<void> showOnboarding(BuildContext context) {
  return showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) => const _OnboardingDialog(),
  );
}

/// در اولین اجرا آموزش را نشان می‌دهد.
Future<void> maybeShowFirstLaunchOnboarding(BuildContext context) async {
  final p = await SharedPreferences.getInstance();
  if (p.getBool('onboarding_seen') ?? false) return;
  if (!context.mounted) return;
  await showOnboarding(context);
  await p.setBool('onboarding_seen', true);
}

class _OnboardingDialog extends StatefulWidget {
  const _OnboardingDialog();
  @override
  State<_OnboardingDialog> createState() => _OnboardingDialogState();
}

class _OnboardingDialogState extends State<_OnboardingDialog> {
  final _controller = PageController();
  int _page = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final last = _page == _slides.length - 1;
    return Dialog(
      backgroundColor: const Color(0xFF141416),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(32)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text(
                  'رد کردن',
                  style: TextStyle(color: Colors.white70),
                ),
              ),
            ),
            SizedBox(
              height: 300,
              child: PageView.builder(
                controller: _controller,
                onPageChanged: (i) => setState(() => _page = i),
                itemCount: _slides.length,
                itemBuilder: (context, i) => Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Image.asset(
                      'assets/icons3d/${_slides[i].$1}.webp',
                      width: 130,
                      height: 130,
                      cacheWidth: 260,
                      cacheHeight: 260,
                      errorBuilder: (_, _, _) => const SizedBox(height: 130),
                    ),
                    const SizedBox(height: 18),
                    Text(
                      _slides[i].$2,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontFamily: 'Lalezar',
                        fontSize: 26,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      _slides[i].$3,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Colors.white70,
                        height: 1.8,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 0; i < _slides.length; i++)
                  AnimatedContainer(
                    duration: AppMotion.normal,
                    curve: AppMotion.spring,
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    width: i == _page ? 26 : 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: i == _page
                          ? const Color(0xFFBFE35C)
                          : Colors.white24,
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFFBFE35C),
                  foregroundColor: Colors.black,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                  ),
                ),
                onPressed: () {
                  if (last) {
                    Navigator.of(context).pop();
                  } else {
                    _controller.nextPage(
                      duration: AppMotion.normal,
                      curve: AppMotion.spring,
                    );
                  }
                },
                child: Text(
                  last ? 'شروع کنیم' : 'بعدی',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
