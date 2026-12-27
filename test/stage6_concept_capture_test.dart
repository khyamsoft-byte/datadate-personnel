import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hugeicons/hugeicons.dart';

const black = Color(0xFF141416);
const lime = Color(0xFFBFE35C);
const limeDeep = Color(0xFF7A9A2E);
const bg = Color(0xFFF4F4F1);
const muted = Color(0xFF76767E);
const border = Color(0xFFE7E7DF);
const ink = Color(0xFF1C1C1E);

TextStyle v(double s, Color c, [FontWeight w = FontWeight.w400]) => TextStyle(
  fontFamily: 'Vazirmatn', fontSize: s, color: c, fontWeight: w, height: 1.45);
TextStyle l(double s, Color c) =>
    TextStyle(fontFamily: 'Lalezar', fontSize: s, color: c, height: 1.2);

Widget shell(List<Widget> children) => Directionality(
  textDirection: TextDirection.rtl,
  child: Scaffold(
    backgroundColor: bg,
    body: Stack(children: [
      Positioned(top: -90, right: -60, child: Container(width: 280, height: 280,
        decoration: BoxDecoration(shape: BoxShape.circle,
          gradient: RadialGradient(colors: [lime.withValues(alpha: .45), lime.withValues(alpha: 0)])))),
      Padding(padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children)),
      const Positioned(bottom: 14, right: 16, left: 16, child: Nav()),
    ]),
  ),
);

class Nav extends StatelessWidget {
  const Nav({super.key});
  @override
  Widget build(BuildContext context) {
    Widget item(List<List<dynamic>> ic, String t, [bool on = false]) => Expanded(child: Column(
      mainAxisSize: MainAxisSize.min, children: [
        HugeIcon(icon: ic, size: 19, color: on ? lime : const Color(0xFF9A9AA2)),
        Text(t, style: v(10, on ? lime : const Color(0xFF9A9AA2), on ? FontWeight.w700 : FontWeight.w400)),
      ]));
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
      decoration: BoxDecoration(color: black.withValues(alpha: .94),
        borderRadius: BorderRadius.circular(28),
        boxShadow: [BoxShadow(color: black.withValues(alpha: .3), blurRadius: 30, offset: const Offset(0, 16))]),
      child: Row(children: [
        item(HugeIcons.strokeRoundedHome01, 'پیشخوان'),
        item(HugeIcons.strokeRoundedUserGroup, 'پرسنل'),
        Transform.translate(offset: const Offset(0, -20), child: Container(
          width: 44, height: 44, alignment: Alignment.center,
          decoration: const BoxDecoration(shape: BoxShape.circle,
            gradient: LinearGradient(colors: [Color(0xFFD2F47E), Color(0xFF9DBE3F)])),
          child: HugeIcon(icon: HugeIcons.strokeRoundedAdd01, size: 26, color: Color(0xFF1A2405)))),
        item(HugeIcons.strokeRoundedInvoice01, 'فاکتورها'),
        item(HugeIcons.strokeRoundedMenu01, 'بیشتر', true),
      ]),
    );
  }
}

Widget header(String t, String s) => Row(children: [
  Container(width: 42, height: 42, alignment: Alignment.center,
    decoration: const BoxDecoration(color: black, shape: BoxShape.circle),
    child: HugeIcon(icon: HugeIcons.strokeRoundedMenu01, size: 18, color: lime)),
  const SizedBox(width: 10),
  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    Text(t, style: l(23, ink)),
    Text(s, style: v(11, muted)),
  ])),
]);

Widget tabs(List<String> items, int on) => Container(
  margin: const EdgeInsets.only(top: 12), padding: const EdgeInsets.all(5),
  decoration: BoxDecoration(color: black.withValues(alpha: .92),
    borderRadius: BorderRadius.circular(20),
    boxShadow: [BoxShadow(color: black.withValues(alpha: .22), blurRadius: 22, offset: const Offset(0, 10))]),
  child: Row(children: [
    for (var i = 0; i < items.length; i++)
      Expanded(child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8), alignment: Alignment.center,
        decoration: BoxDecoration(
          gradient: i == on ? const LinearGradient(colors: [Color(0xFFD2F47E), Color(0xFF9DBE3F)]) : null,
          borderRadius: BorderRadius.circular(15)),
        child: Text(items[i], style: v(11, i == on ? const Color(0xFF1A2405) : const Color(0xFFC9C9D0),
          i == on ? FontWeight.w700 : FontWeight.w600)))),
  ]),
);

Widget subTabs(List<String> items, int on) => Padding(
  padding: const EdgeInsets.only(top: 10),
  child: Row(children: [
    for (var i = 0; i < items.length; i++) ...[
      if (i > 0) const SizedBox(width: 6),
      Expanded(child: Container(
        padding: const EdgeInsets.symmetric(vertical: 7), alignment: Alignment.center,
        decoration: BoxDecoration(
          color: i == on ? black : Colors.white.withValues(alpha: .85),
          borderRadius: BorderRadius.circular(99),
          border: Border.all(color: i == on ? black : border)),
        child: Text(items[i], style: v(11, i == on ? lime : const Color(0xFF55555E), FontWeight.w600)))),
    ],
  ]),
);

Widget sec(String t, [String? s]) => Padding(
  padding: const EdgeInsets.fromLTRB(2, 10, 2, 6),
  child: Row(children: [
    Expanded(child: Text(t, style: v(14.5, ink, FontWeight.w700))),
    if (s != null) Text(s, style: v(11, limeDeep, FontWeight.w600)),
  ]),
);

Widget card(List<Widget> rows) => Container(
  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
  decoration: BoxDecoration(color: Colors.white.withValues(alpha: .92),
    borderRadius: BorderRadius.circular(22), border: Border.all(color: border),
    boxShadow: [BoxShadow(color: black.withValues(alpha: .05), blurRadius: 16, offset: const Offset(0, 6))]),
  child: Column(children: rows),
);

Widget thumb(List<List<dynamic>> ic) => Container(
  width: 32, height: 32, alignment: Alignment.center,
  decoration: BoxDecoration(borderRadius: BorderRadius.circular(12),
    gradient: const LinearGradient(colors: [Color(0xFF232329), black])),
  child: HugeIcon(icon: ic, size: 16, color: lime));

Widget row(List<List<dynamic>> ic, String t, String s, Widget trail, {bool last = false}) => Container(
  padding: const EdgeInsets.symmetric(vertical: 5.5),
  decoration: BoxDecoration(border: last ? null : const Border(bottom: BorderSide(color: Color(0xFFEFEFE8)))),
  child: Row(children: [
    thumb(ic), const SizedBox(width: 10),
    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(t, style: v(13, ink, FontWeight.w600)),
      Text(s, style: v(10.5, const Color(0xFF9A9AA2))),
    ])),
    trail,
  ]),
);

Widget val(String t) => Container(
  padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
  decoration: BoxDecoration(color: const Color(0xFFEFF6DC), borderRadius: BorderRadius.circular(99)),
  child: Text(t, style: v(11.5, const Color(0xFF5C7A1E), FontWeight.w700)));

Widget sw(bool on) => Container(
  width: 46, height: 27, padding: const EdgeInsets.all(3),
  alignment: on ? Alignment.centerLeft : Alignment.centerRight,
  decoration: BoxDecoration(borderRadius: BorderRadius.circular(99),
    gradient: on ? const LinearGradient(colors: [Color(0xFFD2F47E), Color(0xFF9DBE3F)]) : null,
    color: on ? null : const Color(0xFFE3E3DA)),
  child: Container(width: 21, height: 21,
    decoration: BoxDecoration(shape: BoxShape.circle, color: on ? black : Colors.white)),
);

class SettingsConcept extends StatelessWidget {
  const SettingsConcept({super.key});
  @override
  Widget build(BuildContext context) {
    Widget tag(Color c, String t) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(99),
        border: Border.all(color: border)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Container(width: 10, height: 10, decoration: BoxDecoration(color: c, shape: BoxShape.circle)),
        const SizedBox(width: 6), Text(t, style: v(11, ink, FontWeight.w600)),
      ]));
    return shell([
      header('تنظیمات', 'همه‌چیز از یک جا، به سلیقه‌ی تو'),
      tabs(const ['اشتراک', 'عمومی', 'تنظیمات فاکتور', 'تگ رنگی'], 1),
      sec('تنظیمات عمومی', 'پیش‌نمایش زنده'),
      card([
        row(HugeIcons.strokeRoundedLanguageCircle, 'زبان', 'زبان رابط کاربری اپ', val('فارسی')),
        row(HugeIcons.strokeRoundedCalendar03, 'تقویم', 'تاریخ‌ها در کل اپ', val('شمسی')),
        row(HugeIcons.strokeRoundedTextNumberSign, 'ارقام', 'نمایش عددها', val('طبق زبان')),
        row(HugeIcons.strokeRoundedMoney01, 'واحد پول', 'ذخیره‌سازی به ریال', val('تومان'), last: true),
      ]),
      Container(
        margin: const EdgeInsets.only(top: 10), padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 12),
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(20),
          gradient: const LinearGradient(colors: [Color(0xFF232329), Color(0xFF0E0E10)])),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('پیش‌نمایش زنده‌ی نمونه', style: v(10.5, const Color(0xFFB9B9C0))),
          Row(children: [
            Expanded(child: Text('فاکتور شماره ۱۲۴ · ۶ دی ۱۴۰۵', style: v(13.5, Colors.white, FontWeight.w600))),
            Text('۲٬۰۸۰٬۵۰۰ تومان', style: l(19, lime)),
          ]),
        ]),
      ),
      sec('تگ‌های رنگی مشتری', 'رنگ ثابت، برچسب با تو'),
      subTabs(const ['تگ فاکتور', 'تگ مشتری', 'تگ پیگیری'], 1),
      const SizedBox(height: 8),
      Wrap(spacing: 7, runSpacing: 7, children: [
        tag(const Color(0xFFD96C5F), 'بدحساب'),
        tag(const Color(0xFFE8A33D), 'جدید'),
        tag(const Color(0xFF4CAF7D), 'دائمی'),
        tag(const Color(0xFF8076DB), 'ویژه'),
        tag(const Color(0xFF6495D8), 'عمده‌فروش'),
        tag(const Color(0xFF2E9E8F), 'همکار'),
        tag(const Color(0xFF9A9AA2), 'غیرفعال'),
        Container(padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(99),
            border: Border.all(color: const Color(0xFFC9D8A8))),
          child: Text('ویرایش برچسب‌ها', style: v(11, limeDeep, FontWeight.w600))),
      ]),
      sec('کمک و آموزش'),
      card([
        row(HugeIcons.strokeRoundedHome01, 'افزودن به صفحه‌ی اصلی', 'اپ را مثل برنامه‌ی گوشی باز کن',
          HugeIcon(icon: HugeIcons.strokeRoundedArrowLeft01, size: 16, color: Color(0xFFB9B9C0))),
      ]),
    ]);
  }
}

class InvoiceSettingsConcept extends StatelessWidget {
  const InvoiceSettingsConcept({super.key});
  @override
  Widget build(BuildContext context) {
    Widget mini(String s, String b, String sub) => Expanded(child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(19),
        gradient: const LinearGradient(colors: [Color(0xFF232329), Color(0xFF0E0E10)])),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(s, style: v(10, const Color(0xFFB9B9C0))),
        Text(b, style: v(13, Colors.white, FontWeight.w700)),
        Text(sub, style: v(9.5, const Color(0xFF9A9AA2))),
      ])));
    return shell([
      header('تنظیمات فاکتور', 'چاپ، تسویه، قالب و مالی در یک نگاه'),
      tabs(const ['اشتراک', 'عمومی', 'تنظیمات فاکتور', 'تگ رنگی'], 2),
      subTabs(const ['چاپ', 'تسویه', 'قالب', 'مالی', 'سفارشی'], 0),
      sec('روی فاکتور چاپ شود', 'پیش‌نمایش'),
      card([
        row(HugeIcons.strokeRoundedPen01, 'امضای فروشنده', 'پایین فاکتور، کنار مهر', sw(true)),
        row(HugeIcons.strokeRoundedStamp, 'مهر فروشگاه', 'روی جمع کل فاکتور', sw(true)),
        row(HugeIcons.strokeRoundedPercent, 'تفکیک مالیات', 'سطر جدا برای مالیات', sw(true)),
        row(HugeIcons.strokeRoundedCreditCard, 'جزئیات پرداخت', 'کارت و شبا روی فاکتور', sw(true)),
        row(HugeIcons.strokeRoundedBarCode01, 'بارکد کالا', 'کنار هر ردیف کالا', sw(false)),
        row(HugeIcons.strokeRoundedWallet01, 'مانده حساب مشتری', 'بدهی قبلی زیر جمع کل', sw(true)),
        row(HugeIcons.strokeRoundedCalendar03, 'تاریخ تسویه', 'موعد پرداخت روی فاکتور', sw(true)),
        row(HugeIcons.strokeRoundedMultiplicationSign, 'محاسبه واحد', 'قیمت × تعداد در هر ردیف', sw(true)),
        row(HugeIcons.strokeRoundedDiscount, 'نمایش تخفیف', 'مبلغ تخفیف هر ردیف و کل', sw(false), last: true),
      ]),
      sec('پیش‌فرض‌ها', 'قابل تغییر در هر فاکتور'),
      Row(children: [
        mini('تسویه پیش‌فرض', 'تا ۳۰ روز', 'یادآوری موعد فعال'),
        const SizedBox(width: 8),
        mini('قالب چاپ', 'رنگی برند', 'رند ۱۰۰ تومان'),
        const SizedBox(width: 8),
        mini('مالیات پیش‌فرض', '۱۰٪', 'ارزش افزوده'),
      ]),
      sec('لوگو، امضا و مهر', 'آپلود در تب قالب'),
    ]);
  }
}

void main() {
  testWidgets('stage6 concept capture', (tester) async {
    tester.view.physicalSize = const Size(780, 1688);
    tester.view.devicePixelRatio = 2;
    await tester.runAsync(() async {
      for (final e in {
        'Vazirmatn': [
          'assets/fonts/Vazirmatn-Regular.ttf',
          'assets/fonts/Vazirmatn-Medium.ttf',
          'assets/fonts/Vazirmatn-SemiBold.ttf',
          'assets/fonts/Vazirmatn-Bold.ttf',
        ],
        'Lalezar': ['assets/fonts/Lalezar-Regular.ttf'],
      }.entries) {
        final loader = FontLoader(e.key);
        for (final path in e.value) {
          loader.addFont(Future.value(ByteData.sublistView(await File(path).readAsBytes())));
        }
        await loader.load();
      }
    });
    Future<void> capture(Widget widget, String name) async {
      final key = GlobalKey();
      await tester.pumpWidget(MaterialApp(
        debugShowCheckedModeBanner: false,
        home: RepaintBoundary(key: key, child: widget),
      ));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.runAsync(() async {
        final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final image = await boundary.toImage(pixelRatio: 2);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        await File('ui-preview/$name.png').writeAsBytes(bytes!.buffer.asUint8List());
        // ignore: avoid_print
        print('captured $name (${bytes.lengthInBytes} bytes)');
      });
    }
    await capture(const SettingsConcept(), 'stage6-settings-concept');
    await capture(const InvoiceSettingsConcept(), 'stage6-invoice-settings-concept');
  });
}
