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
const amber = Color(0xFFE8A33D);
const red = Color(0xFFD96C5F);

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

Widget sec(String t, [String? s]) => Padding(
  padding: const EdgeInsets.fromLTRB(2, 8, 2, 5),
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
  padding: const EdgeInsets.symmetric(vertical: 4.5),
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

Widget val(String t, [Color bgc = const Color(0xFFEFF6DC), Color fg = const Color(0xFF5C7A1E)]) => Container(
  padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
  decoration: BoxDecoration(color: bgc, borderRadius: BorderRadius.circular(99)),
  child: Text(t, style: v(11.5, fg, FontWeight.w700)));

Widget glassBox(String s, String b, String sub) => Expanded(child: Container(
  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
  decoration: BoxDecoration(borderRadius: BorderRadius.circular(16),
    color: Colors.white.withValues(alpha: .10),
    border: Border.all(color: Colors.white.withValues(alpha: .16))),
  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    Text(s, style: v(9.5, const Color(0xFFB9B9C0))),
    Text(b, style: v(13.5, Colors.white, FontWeight.w700)),
    Text(sub, style: v(9, const Color(0xFF9A9AA2))),
  ])));

Widget hero({required String img, required String small, required String big,
    required List<Widget> boxes}) => Container(
  margin: const EdgeInsets.only(top: 10), padding: const EdgeInsets.fromLTRB(16, 11, 16, 11),
  decoration: BoxDecoration(borderRadius: BorderRadius.circular(26),
    gradient: const LinearGradient(colors: [Color(0xFF232329), Color(0xFF0E0E10)]),
    boxShadow: [BoxShadow(color: black.withValues(alpha: .28), blurRadius: 30, offset: const Offset(0, 16))]),
  child: Column(children: [
    Row(children: [
      Container(width: 44, height: 44, alignment: Alignment.center,
        decoration: BoxDecoration(shape: BoxShape.circle, color: lime.withValues(alpha: .16),
          border: Border.all(color: lime.withValues(alpha: .4))),
        child: HugeIcon(icon: HugeIcons.strokeRoundedCrown, size: 24, color: lime)),
      const SizedBox(width: 12),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(small, style: v(11, const Color(0xFFB9B9C0))),
        Text(big, style: l(23, lime)),
      ])),
    ]),
    const SizedBox(height: 9),
    Row(children: boxes),
  ]),
);

class SubscriptionConcept extends StatelessWidget {
  const SubscriptionConcept({super.key});
  @override
  Widget build(BuildContext context) {
    Widget plan(String name, String price, String feat, {bool on = false, bool trial = false}) =>
      Expanded(child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 10),
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(20),
          color: on ? black : Colors.white.withValues(alpha: .92),
          border: Border.all(color: on ? black : border),
          boxShadow: [BoxShadow(color: black.withValues(alpha: .06), blurRadius: 14, offset: const Offset(0, 6))]),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            HugeIcon(icon: HugeIcons.strokeRoundedCrown, size: 15, color: on ? lime : limeDeep),
            const SizedBox(width: 5),
            Text(name, style: v(13, on ? Colors.white : ink, FontWeight.w700)),
          ]),
          const SizedBox(height: 4),
          Text(price, style: l(17, on ? lime : ink)),
          Text(feat, style: v(9.5, on ? const Color(0xFFB9B9C0) : muted)),
          const SizedBox(height: 7),
          Container(alignment: Alignment.center, padding: const EdgeInsets.symmetric(vertical: 6),
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(99),
              gradient: on ? const LinearGradient(colors: [Color(0xFFD2F47E), Color(0xFF9DBE3F)]) : null,
              color: on ? null : const Color(0xFFEFF6DC)),
            child: Text(on ? 'پلن فعلی تو' : 'انتخاب پلن',
              style: v(11, on ? const Color(0xFF1A2405) : const Color(0xFF5C7A1E), FontWeight.w700))),
        ])));
    Widget lockRow(String t, bool open, {bool last = false}) => Container(
      padding: const EdgeInsets.symmetric(vertical: 2.8),
      decoration: BoxDecoration(border: last ? null : const Border(bottom: BorderSide(color: Color(0xFFEFEFE8)))),
      child: Row(children: [
        HugeIcon(icon: open ? HugeIcons.strokeRoundedCheckmarkCircle02 : HugeIcons.strokeRoundedLock,
          size: 16, color: open ? limeDeep : amber),
        const SizedBox(width: 8),
        Expanded(child: Text(t, style: v(12.5, ink, FontWeight.w600))),
        Text(open ? 'فعال' : 'با ارتقا باز می‌شه',
          style: v(10.5, open ? limeDeep : const Color(0xFFB57A1E), FontWeight.w600)),
      ]));
    return shell([
      header('اشتراک و اعتبار', 'پلن، اعتبار و سقف‌های کسب‌وکارت'),
      hero(img: 'assets/icons3d/subscription.webp',
        small: 'پلن فعال · حرفه‌ای', big: '۲۳ روز تا تمدید',
        boxes: [
          glassBox('موجودی اعتبار', '۴۸ اعتبار', 'انقضا: ۳۰ بهمن ۱۴۰۵'),
          const SizedBox(width: 8),
          glassBox('حساب', '۰۹۱۲···۴۵۶۷', 'نقش: مدیر کسب‌وکار'),
          const SizedBox(width: 8),
          glassBox('دستگاه‌ها', '۲ از ۳', 'ظرفیت پلن حرفه‌ای'),
        ]),
      sec('پلن‌ها', 'پرداخت ماهانه'),
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        plan('پایه', '۱۹۰٬۰۰۰ تومان', '۱۴ روز آزمایشی · ۱ دستگاه'),
        const SizedBox(width: 8),
        plan('حرفه‌ای', '۴۹۰٬۰۰۰ تومان', '۳ دستگاه · همه‌ی ماژول‌ها', on: true),
        const SizedBox(width: 8),
        plan('سازمانی', '۹۹۰٬۰۰۰ تومان', '۱۰ دستگاه · سقف نامحدود'),
      ]),
      sec('امکانات پلن تو'),
      card([
        lockRow('پرسنل، حضور، حقوق و پورسانت', true),
        lockRow('فاکتور، پروژه، چک و انبارداری', true),
        lockRow('دستیار هوش مصنوعی و گزارش پیشرفته', false, last: true),
      ]),
      sec('اعتبار', 'راهنمای مصرف'),
      card([
        row(HugeIcons.strokeRoundedCoins01, 'خرید اعتبار', 'بسته‌های ۵۰، ۱۰۰ و ۲۵۰ اعتباری',
          val('خرید')),
        row(HugeIcons.strokeRoundedClock01, 'تاریخچه مصرف', 'آخرین مصرف: ایمپورت اکسل، ۱۵ اعتبار',
          HugeIcon(icon: HugeIcons.strokeRoundedArrowLeft01, size: 16, color: Color(0xFFB9B9C0))),
        row(HugeIcons.strokeRoundedCreditCard, 'تاریخچه پرداخت', 'پرداخت موفق ۴۹۰٬۰۰۰ تومان · ۶ دی',
          val('موفق'), last: true),
      ]),
    ]);
  }
}

class LicenseConcept extends StatelessWidget {
  const LicenseConcept({super.key});
  @override
  Widget build(BuildContext context) {
    Widget limit(String t, String used, double p, Color c, {bool last = false}) => Container(
      padding: const EdgeInsets.symmetric(vertical: 2.8),
      decoration: BoxDecoration(border: last ? null : const Border(bottom: BorderSide(color: Color(0xFFEFEFE8)))),
      child: Column(children: [
        Row(children: [
          Expanded(child: Text(t, style: v(12, ink, FontWeight.w600))),
          Text(used, style: v(11, muted, FontWeight.w600)),
        ]),
        const SizedBox(height: 3),
        ClipRRect(borderRadius: BorderRadius.circular(99),
          child: LinearProgressIndicator(value: p, minHeight: 6,
            backgroundColor: const Color(0xFFEDEDE4), color: c)),
      ]));
    return shell([
      header('لایسنس و سقف‌ها', 'فعال‌سازی، دستگاه‌ها و ظرفیت رکوردها'),
      hero(img: 'assets/icons3d/license.webp',
        small: 'لایسنس فعال · پلن حرفه‌ای', big: 'تا ۳۰ بهمن ۱۴۰۵',
        boxes: [
          glassBox('روزهای باقی‌مانده', '۲۳ روز', 'هشدار از ۷ روز قبل'),
          const SizedBox(width: 8),
          glassBox('مهلت آفلاین', '۷ روز', 'بدون اینترنت هم کار می‌کنه'),
          const SizedBox(width: 8),
          glassBox('فضای تصویر فاکتور', '۱۸۰ از ۵۰۰ مگ', 'سهمیه‌ی پلن تو'),
        ]),
      Container(
        margin: const EdgeInsets.only(top: 8), padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(18),
          color: const Color(0xFFFDF3E2), border: Border.all(color: const Color(0xFFF0DDB4))),
        child: Row(children: [
          HugeIcon(icon: HugeIcons.strokeRoundedAlert02, size: 18, color: amber),
          const SizedBox(width: 9),
          Expanded(child: Text('اشتراکت ۲۳ روز دیگه تموم می‌شه؛ تمدید کن.',
            style: v(11.5, const Color(0xFF7A5A14), FontWeight.w600))),
          val('تمدید'),
        ]),
      ),
      sec('فعال‌سازی لایسنس', 'کلید را وارد کن'),
      Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(color: Colors.white.withValues(alpha: .92),
          borderRadius: BorderRadius.circular(22), border: Border.all(color: border)),
        child: Row(children: [
          Expanded(child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
            decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(15),
              border: Border.all(color: border)),
            child: Text('DD-XXXX-XXXX-XXXX', style: v(13, muted, FontWeight.w600),
              textDirection: TextDirection.ltr, textAlign: TextAlign.left),
          )),
          const SizedBox(width: 8),
          Container(padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(15),
              gradient: const LinearGradient(colors: [Color(0xFFD2F47E), Color(0xFF9DBE3F)])),
            child: Text('فعال‌سازی', style: v(13, const Color(0xFF1A2405), FontWeight.w700))),
        ]),
      ),
      sec('دستگاه‌های متصل', 'ظرفیت ۳ دستگاه'),
      card([
        row(HugeIcons.strokeRoundedSmartPhone01, 'این دستگاه · اندروید', 'ورود: امروز ۰۹:۱۴ · دستگاه فعلی', val('فعال')),
        row(HugeIcons.strokeRoundedSmartPhone01, 'مرورگر وب', 'ورود: ۵ دی ۱۴۰۵ · ۱۸:۴۰',
          Text('قطع اتصال', style: v(11, red, FontWeight.w700)), last: true),
      ]),
      sec('سقف رکوردها', 'ارتقای سقف'),
      card([
        limit('مشتری', '۱۲۴ از ۵۰۰', .25, limeDeep),
        limit('کالا', '۸۶ از ۵۰۰', .17, limeDeep),
        limit('فاکتور', '۴۱۰ از ۱٬۰۰۰', .41, limeDeep),
        limit('ردیف فاکتور', '۲٬۹۸۰ از ۵٬۰۰۰', .6, amber),
        limit('پیگیری', '۶۴ از ۵۰۰', .13, limeDeep, last: true),
      ]),
      const SizedBox(height: 8),
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(22),
          gradient: const LinearGradient(colors: [Color(0xFF232329), Color(0xFF0E0E10)])),
        child: Row(children: [
          HugeIcon(icon: HugeIcons.strokeRoundedCrown, size: 20, color: lime),
          const SizedBox(width: 10),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('کارت اشتراک در منوی کشویی', style: v(12.5, Colors.white, FontWeight.w700)),
            Text('پلن حرفه‌ای · ۴۸ اعتبار · ۲۳ روز مانده', style: v(10.5, const Color(0xFFB9B9C0))),
          ])),
          Container(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(99),
              gradient: const LinearGradient(colors: [Color(0xFFD2F47E), Color(0xFF9DBE3F)])),
            child: Text('خرید اعتبار', style: v(11, const Color(0xFF1A2405), FontWeight.w700))),
        ]),
      ),
    ]);
  }
}

void main() {
  testWidgets('stage7 concept capture', (tester) async {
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
    await capture(const SubscriptionConcept(), 'stage7-subscription-concept');
    await capture(const LicenseConcept(), 'stage7-license-concept');
  });
}
