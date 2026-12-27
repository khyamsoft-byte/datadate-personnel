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
const green = Color(0xFF4CAF7D);

TextStyle v(double s, Color c, [FontWeight w = FontWeight.w400]) => TextStyle(
    fontFamily: 'Vazirmatn', fontSize: s, color: c, fontWeight: w, height: 1.45);
TextStyle l(double s, Color c) =>
    TextStyle(fontFamily: 'Lalezar', fontSize: s, color: c, height: 1.2);

Widget shell(List<Widget> children) => Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: bg,
        body: Stack(children: [
          Positioned(
              top: -90,
              right: -60,
              child: Container(
                  width: 280,
                  height: 280,
                  decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(colors: [
                        lime.withValues(alpha: .45),
                        lime.withValues(alpha: 0)
                      ])))),
          Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: children)),
          const Positioned(bottom: 14, right: 16, left: 16, child: Nav()),
        ]),
      ),
    );

class Nav extends StatelessWidget {
  const Nav({super.key});
  @override
  Widget build(BuildContext context) {
    Widget item(List<List<dynamic>> ic, String t, [bool on = false]) =>
        Expanded(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
          HugeIcon(
              icon: ic, size: 19, color: on ? lime : const Color(0xFF9A9AA2)),
          Text(t,
              style: v(10, on ? lime : const Color(0xFF9A9AA2),
                  on ? FontWeight.w700 : FontWeight.w400)),
        ]));
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
      decoration: BoxDecoration(
          color: black.withValues(alpha: .94),
          borderRadius: BorderRadius.circular(28),
          boxShadow: [
            BoxShadow(
                color: black.withValues(alpha: .3),
                blurRadius: 30,
                offset: const Offset(0, 16))
          ]),
      child: Row(children: [
        item(HugeIcons.strokeRoundedHome01, 'پیشخوان'),
        item(HugeIcons.strokeRoundedUserGroup, 'پرسنل'),
        Transform.translate(
            offset: const Offset(0, -20),
            child: Container(
                width: 44,
                height: 44,
                alignment: Alignment.center,
                decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                        colors: [Color(0xFFD2F47E), Color(0xFF9DBE3F)])),
                child: HugeIcon(
                    icon: HugeIcons.strokeRoundedAdd01,
                    size: 26,
                    color: const Color(0xFF1A2405)))),
        item(HugeIcons.strokeRoundedInvoice01, 'فاکتورها'),
        item(HugeIcons.strokeRoundedMenu01, 'بیشتر', true),
      ]),
    );
  }
}

Widget header(String t, String s) => Row(children: [
      Container(
          width: 42,
          height: 42,
          alignment: Alignment.center,
          decoration: const BoxDecoration(color: black, shape: BoxShape.circle),
          child: HugeIcon(
              icon: HugeIcons.strokeRoundedMenu01, size: 18, color: lime)),
      const SizedBox(width: 10),
      Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(t, style: l(23, ink)),
        Text(s, style: v(11, muted)),
      ])),
    ]);

Widget hero(String small, String big, List<List<dynamic>> ic, List<Widget> boxes) =>
    Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.fromLTRB(16, 13, 16, 14),
      decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(26),
          gradient: const LinearGradient(
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
              colors: [Color(0xFF232329), Color(0xFF0E0E10)]),
          boxShadow: [
            BoxShadow(
                color: black.withValues(alpha: .28),
                blurRadius: 30,
                offset: const Offset(0, 16))
          ]),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(width:52,height:52,alignment:Alignment.center,decoration:BoxDecoration(color:Colors.white.withValues(alpha:.10),borderRadius:BorderRadius.circular(17),border:Border.all(color:lime.withValues(alpha:.35))),child:HugeIcon(icon:ic,size:27,color:lime)),
          const SizedBox(width: 12),
          Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                Text(small, style: v(11, const Color(0xFFB9B9C0))),
                Text(big, style: l(23, lime)),
              ])),
        ]),
        const SizedBox(height: 11),
        Row(children: boxes),
      ]),
    );

Widget gbox(String s, String b) => Expanded(
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 3),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: .10),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.white.withValues(alpha: .14))),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(s, style: v(9.5, const Color(0xFFB9B9C0))),
          Text(b, style: v(12.5, Colors.white, FontWeight.w700)),
        ]),
      ),
    );

Widget sec(String t, [String? s]) => Padding(
      padding: const EdgeInsets.fromLTRB(2, 11, 2, 6),
      child: Row(children: [
        Expanded(child: Text(t, style: v(14.5, ink, FontWeight.w700))),
        if (s != null) Text(s, style: v(11, limeDeep, FontWeight.w600)),
      ]),
    );

Widget card(List<Widget> rows) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: .92),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: border),
          boxShadow: [
            BoxShadow(
                color: black.withValues(alpha: .05),
                blurRadius: 16,
                offset: const Offset(0, 6))
          ]),
      child: Column(children: rows),
    );

Widget thumb(List<List<dynamic>> ic, [Color c = lime]) => Container(
    width: 32,
    height: 32,
    alignment: Alignment.center,
    decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        gradient: const LinearGradient(colors: [Color(0xFF232329), black])),
    child: HugeIcon(icon: ic, size: 16, color: c));

Widget row(List<List<dynamic>> ic, String t, String s, Widget trail,
        {bool last = false}) =>
    Container(
      padding: const EdgeInsets.symmetric(vertical: 5.5),
      decoration: BoxDecoration(
          border: last
              ? null
              : const Border(bottom: BorderSide(color: Color(0xFFEFEFE8)))),
      child: Row(children: [
        thumb(ic),
        const SizedBox(width: 10),
        Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(t, style: v(13, ink, FontWeight.w600)),
          Text(s, style: v(10.5, const Color(0xFF9A9AA2))),
        ])),
        trail,
      ]),
    );

Widget chip(List<List<dynamic>> ic, String t, bool on) => Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
            color: on ? black : Colors.white.withValues(alpha: .88),
            borderRadius: BorderRadius.circular(99),
            border: Border.all(color: on ? black : border)),
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          HugeIcon(icon: ic, size: 15, color: on ? lime : limeDeep),
          const SizedBox(width: 5),
          Text(t,
              style: v(11.5, on ? lime : ink,
                  on ? FontWeight.w700 : FontWeight.w600)),
        ]),
      ),
    );

Widget val(String t, [Color bgc = const Color(0xFFEFF6DC), Color c = const Color(0xFF5C7A1E)]) =>
    Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: bgc, borderRadius: BorderRadius.circular(99)),
      child: Text(t, style: v(11, c, FontWeight.w700)),
    );

Widget sw(bool on) => Container(
      width: 46,
      height: 27,
      padding: const EdgeInsets.all(3),
      alignment: on ? Alignment.centerLeft : Alignment.centerRight,
      decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(99),
          gradient: on
              ? const LinearGradient(colors: [Color(0xFFD2F47E), Color(0xFF9DBE3F)])
              : null,
          color: on ? null : const Color(0xFFE3E3DA)),
      child: Container(
          width: 21,
          height: 21,
          decoration:
              BoxDecoration(shape: BoxShape.circle, color: on ? black : Colors.white)),
    );

class ImportConcept extends StatelessWidget {
  const ImportConcept({super.key});
  @override
  Widget build(BuildContext context) {
    Widget step(String n, String t, int state) {
      final on = state == 1, done = state == 2;
      return Expanded(
          child: Column(children: [
        Container(
          width: 34,
          height: 34,
          alignment: Alignment.center,
          decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: on
                  ? const LinearGradient(
                      colors: [Color(0xFFD2F47E), Color(0xFF9DBE3F)])
                  : null,
              color: on ? null : (done ? black : Colors.white),
              border: Border.all(color: done || on ? black : border)),
          child: done
              ? HugeIcon(
                  icon: HugeIcons.strokeRoundedCheckmarkCircle01,
                  size: 17,
                  color: lime)
              : Text(n,
                  style: v(12, on ? const Color(0xFF1A2405) : muted,
                      FontWeight.w700)),
        ),
        const SizedBox(height: 3),
        Text(t,
            style: v(10.5, on || done ? ink : muted,
                on ? FontWeight.w700 : FontWeight.w600)),
      ]));
    }

    Widget mapRow(String from, String to, bool ok, {bool last = false}) =>
        Container(
          padding: const EdgeInsets.symmetric(vertical: 5),
          decoration: BoxDecoration(
              border: last
                  ? null
                  : const Border(
                      bottom: BorderSide(color: Color(0xFFEFEFE8)))),
          child: Row(children: [
            Expanded(child: Text(from, style: v(12, ink, FontWeight.w600))),
            HugeIcon(
                icon: HugeIcons.strokeRoundedArrowLeft01,
                size: 15,
                color: limeDeep),
            const SizedBox(width: 6),
            Expanded(child: Text(to, style: v(12, ink, FontWeight.w600))),
            val(ok ? 'تطبیق شد' : 'بررسی کن',
                ok ? const Color(0xFFE3F2E6) : const Color(0xFFFBEED3),
                ok ? const Color(0xFF2E7D4F) : const Color(0xFF9A6A14)),
          ]),
        );

    return shell([
      header('ایمپورت اکسل', 'کالا و مشتری را یکجا وارد کن'),
      hero('بدون تایپ دستی، بدون به‌هم‌ریختگی', 'ورود دسته‌ای اطلاعات',
          HugeIcons.strokeRoundedFileDownload, [
        gbox('حداکثر هر بار', '۲٬۰۰۰ ردیف'),
        gbox('فرمت فایل', 'xlsx و CSV'),
        gbox('ذخیره', 'فقط با تأیید تو'),
      ]),
      const SizedBox(height: 12),
      Row(children: [
        step('۱', 'فایل', 2),
        step('۲', 'تطبیق', 1),
        step('۳', 'بررسی', 0),
        step('۴', 'نتیجه', 0),
      ]),
      sec('چه چیزی وارد می‌کنی؟', 'قالب نمونه بگیر'),
      Row(children: [
        chip(HugeIcons.strokeRoundedPackage, 'کالا', true),
        const SizedBox(width: 7),
        chip(HugeIcons.strokeRoundedUserGroup, 'مشتری', false),
        const SizedBox(width: 7),
        chip(HugeIcons.strokeRoundedFileDownload, 'نمونه کالا', false),
      ]),
      Container(
        margin: const EdgeInsets.only(top: 9),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: .75),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: const Color(0xFFC9D8A8), width: 1.4)),
        child: Row(children: [
          thumb(HugeIcons.strokeRoundedUpload04),
          const SizedBox(width: 10),
          Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                Text('products.xlsx', style: v(13, ink, FontWeight.w700)),
                Text('۱۸۴ ردیف خوانده شد · رها کن یا فایل دیگری انتخاب کن',
                    style: v(10.5, muted)),
              ])),
          val('آماده'),
        ]),
      ),
      sec('تطبیق خودکار ستون‌ها', 'قابل تغییر'),
      card([
        mapRow('نام کالا', 'نام', true),
        mapRow('قیمت فروش', 'قیمت پیش‌فرض', true),
        mapRow('کد بارکد', 'بارکد', true),
        mapRow('دسته‌بندی', 'پوشه', false, last: true),
      ]),
      Container(
        margin: const EdgeInsets.only(top: 9),
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
        decoration: BoxDecoration(
            color: const Color(0xFFFDF3E2),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: const Color(0xFFF0D9AE))),
        child: Row(children: [
          HugeIcon(icon: HugeIcons.strokeRoundedAlert02, size: 19, color: amber),
          const SizedBox(width: 9),
          Expanded(
              child: Text(
                  '۶ ردیف تکراری پیدا شد؛ در مرحله‌ی بررسی انتخاب می‌کنی رد شوند یا به‌روزرسانی.',
                  style: v(11.5, const Color(0xFF7A5510), FontWeight.w600))),
        ]),
      ),
      Container(
        margin: const EdgeInsets.only(top: 10),
        padding: const EdgeInsets.symmetric(vertical: 13),
        alignment: Alignment.center,
        decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(99),
            gradient: const LinearGradient(
                colors: [Color(0xFFD2F47E), Color(0xFF9DBE3F)]),
            boxShadow: [
              BoxShadow(
                  color: limeDeep.withValues(alpha: .35),
                  blurRadius: 18,
                  offset: const Offset(0, 8))
            ]),
        child: Text('ادامه و بررسی ردیف‌ها',
            style: v(14, const Color(0xFF1A2405), FontWeight.w700)),
      ),
    ]);
  }
}

class BackupSearchConcept extends StatelessWidget {
  const BackupSearchConcept({super.key});
  @override
  Widget build(BuildContext context) {
    return shell([
      header('بکاپ و جستجو', 'اطلاعاتت امن، همه‌چیز دم دست'),
      hero('گوگل درایو متصل است', 'بکاپ ابری دیتادیت',
          HugeIcons.strokeRoundedCloudUpload, [
        gbox('آخرین بکاپ', 'امروز ۰۹:۴۰'),
        gbox('حجم', '۲٫۴ مگابایت'),
        gbox('بکاپ خودکار', 'روزانه'),
      ]),
      const SizedBox(height: 10),
      Row(children: [
        Expanded(
            child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          alignment: Alignment.center,
          decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(99),
              gradient: const LinearGradient(
                  colors: [Color(0xFFD2F47E), Color(0xFF9DBE3F)])),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            HugeIcon(
                icon: HugeIcons.strokeRoundedCloudUpload,
                size: 17,
                color: const Color(0xFF1A2405)),
            const SizedBox(width: 6),
            Text('بکاپ بگیر',
                style: v(13, const Color(0xFF1A2405), FontWeight.w700)),
          ]),
        )),
        const SizedBox(width: 8),
        Expanded(
            child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          alignment: Alignment.center,
          decoration: BoxDecoration(
              color: black, borderRadius: BorderRadius.circular(99)),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            HugeIcon(
                icon: HugeIcons.strokeRoundedRefresh, size: 17, color: lime),
            const SizedBox(width: 6),
            Text('بازیابی', style: v(13, lime, FontWeight.w700)),
          ]),
        )),
      ]),
      sec('تنظیم بکاپ', 'درایو و فایل محلی'),
      card([
        row(HugeIcons.strokeRoundedCloud, 'بکاپ خودکار روزانه',
            'هر روز ساعت ۲۳ روی درایو تو', sw(true)),
        row(HugeIcons.strokeRoundedDownload04, 'خروجی JSON',
            'همه‌ی اطلاعات در یک فایل', val('دانلود')),
        row(HugeIcons.strokeRoundedUpload01, 'ورودی JSON',
            'بازیابی از فایل ذخیره‌شده', val('انتخاب فایل'), last: true),
      ]),
      sec('بکاپ‌های قبلی', 'حذف و بازیابی'),
      card([
        row(HugeIcons.strokeRoundedFolderCheck, 'بکاپ ۶ دی ۱۴۰۵',
            '۲٫۴ مگابایت · کامل', val('بازیابی'), last: true),
      ]),
      sec('جستجوی سراسری', 'فاکتور، مشتری، کالا، پیگیری'),
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: .95),
            borderRadius: BorderRadius.circular(99),
            border: Border.all(color: const Color(0xFFC9D8A8), width: 1.3)),
        child: Row(children: [
          HugeIcon(icon: HugeIcons.strokeRoundedSearch01, size: 18, color: limeDeep),
          const SizedBox(width: 8),
          Text('رضا…', style: v(13.5, ink, FontWeight.w600)),
          const Spacer(),
          val('۹ نتیجه'),
        ]),
      ),
      const SizedBox(height: 8),
      Row(children: [
        chip(HugeIcons.strokeRoundedInvoice01, 'فاکتور', true),
        const SizedBox(width: 6),
        chip(HugeIcons.strokeRoundedUser, 'مشتری', false),
        const SizedBox(width: 6),
        chip(HugeIcons.strokeRoundedPackage, 'کالا', false),
        const SizedBox(width: 6),
        chip(HugeIcons.strokeRoundedCalendarCheck, 'پیگیری', false),
      ]),
      const SizedBox(height: 8),
      card([
        row(HugeIcons.strokeRoundedInvoice01, 'فاکتور ۱۲۴ · رضا محمدی',
            'مانده ۱٬۰۴۰٬۲۵۰ تومان', val('نیمه‌پرداخت',
                const Color(0xFFFBEED3), const Color(0xFF9A6A14)), last: true),
      ]),
    ]);
  }
}

void main() {
  testWidgets('stage8 concept capture', (tester) async {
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
      expect(tester.takeException(), isNull);
      await tester.runAsync(() async {
        final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final image = await boundary.toImage(pixelRatio: 2);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        await File('ui-preview/$name.png').writeAsBytes(bytes!.buffer.asUint8List());
        // ignore: avoid_print
        print('captured $name (${bytes.lengthInBytes} bytes)');
      });
    }
    await capture(const ImportConcept(), 'stage8-import-concept');
    await capture(const BackupSearchConcept(), 'stage8-backup-search-concept');
  });
}
