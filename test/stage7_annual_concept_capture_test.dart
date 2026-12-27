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

TextStyle v(double s, Color c, [FontWeight w = FontWeight.w400]) => TextStyle(
    fontFamily: 'Vazirmatn', fontSize: s, color: c, fontWeight: w, height: 1.45);
TextStyle l(double s, Color c) =>
    TextStyle(fontFamily: 'Lalezar', fontSize: s, color: c, height: 1.2);

Widget glass(String label, String value, String sub) => Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: .10),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.white.withValues(alpha: .16)),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: v(10, Colors.white70)),
          Text(value, style: l(19, lime)),
          Text(sub, style: v(9.5, Colors.white60)),
        ]),
      ),
    );

Widget row(List<List<dynamic>> ic, String t, String s, [Widget? trail]) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(children: [
        Container(
          width: 36, height: 36, alignment: Alignment.center,
          decoration: BoxDecoration(color: lime.withValues(alpha: .22),
              borderRadius: BorderRadius.circular(12)),
          child: HugeIcon(icon: ic, size: 18, color: limeDeep),
        ),
        const SizedBox(width: 10),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(t, style: v(13, ink, FontWeight.w700)),
          Text(s, style: v(10.5, muted)),
        ])),
        if (trail != null) trail,
      ]),
    );

Widget chip(String t, Color c) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(color: c.withValues(alpha: .16),
          borderRadius: BorderRadius.circular(999)),
      child: Text(t, style: v(10, c, FontWeight.w700)),
    );

class Annual extends StatelessWidget {
  const Annual({super.key});
  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: bg,
        body: Stack(children: [
          Positioned(top: -90, right: -60, child: Container(width: 280, height: 280,
            decoration: BoxDecoration(shape: BoxShape.circle,
              gradient: RadialGradient(colors: [lime.withValues(alpha: .45), lime.withValues(alpha: 0)])))),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                Container(width: 42, height: 42, alignment: Alignment.center,
                  decoration: const BoxDecoration(color: black, shape: BoxShape.circle),
                  child: const HugeIcon(icon: HugeIcons.strokeRoundedMenu01, size: 19, color: lime)),
                const SizedBox(width: 10),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('لایسنس سالانه', style: l(23, ink)),
                  Text('یک لایسنس، یک گوشی، همه امکانات', style: v(11, muted)),
                ])),
                chip('فعال', limeDeep),
              ]),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(colors: [Color(0xFF232329), Color(0xFF0E0E10)],
                      begin: Alignment.topRight, end: Alignment.bottomLeft),
                  borderRadius: BorderRadius.circular(26),
                  boxShadow: [BoxShadow(color: black.withValues(alpha: .28), blurRadius: 30, offset: const Offset(0, 16))],
                ),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Row(children: [
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('اشتراک یک‌ساله دیتادیت', style: v(12, Colors.white70)),
                      Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                        Text('۴٬۹۰۰٬۰۰۰', style: l(32, Colors.white)),
                        const SizedBox(width: 6),
                        Padding(padding: const EdgeInsets.only(bottom: 5),
                            child: Text('تومان / سال', style: v(11, lime, FontWeight.w700))),
                      ]),
                    ])),
                    Container(width: 52, height: 52, alignment: Alignment.center,
                      decoration: BoxDecoration(color: lime.withValues(alpha: .16),
                          borderRadius: BorderRadius.circular(17),
                          border: Border.all(color: lime.withValues(alpha: .35))),
                      child: const HugeIcon(icon: HugeIcons.strokeRoundedKey01, size: 25, color: lime)),
                  ]),
                  const SizedBox(height: 12),
                  Row(children: [
                    glass('روز باقی‌مانده', '۲۸۴ روز', 'تا ۲۷ آذر ۱۴۰۶'),
                    const SizedBox(width: 8),
                    glass('دستگاه متصل', '۱ گوشی', 'همین گوشی'),
                    const SizedBox(width: 8),
                    glass('مهلت آفلاین', '۷ روز', 'بدون اینترنت'),
                  ]),
                  const SizedBox(height: 12),
                  ClipRRect(borderRadius: BorderRadius.circular(999),
                    child: LinearProgressIndicator(value: .78, minHeight: 7,
                      backgroundColor: Colors.white.withValues(alpha: .14),
                      valueColor: const AlwaysStoppedAnimation(lime))),
                  const SizedBox(height: 6),
                  Text('۸۱ روز از اشتراک سالانه استفاده شده', style: v(10.5, Colors.white60)),
                ]),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
                decoration: BoxDecoration(color: Colors.white,
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(color: border)),
                child: Column(children: [
                  row(HugeIcons.strokeRoundedSmartPhone01, 'گوشی متصل', 'Galaxy A55 · ورود ۶ دی ۱۴۰۵', chip('همین گوشی', limeDeep)),
                  const Divider(height: 1, color: border),
                  row(HugeIcons.strokeRoundedArrowDataTransferHorizontal, 'انتقال به گوشی دیگر',
                      'با قطع این گوشی، روی گوشی جدید فعال می‌شه',
                      const HugeIcon(icon: HugeIcons.strokeRoundedArrowLeft01, size: 17, color: muted)),
                  const Divider(height: 1, color: border),
                  row(HugeIcons.strokeRoundedKey01, 'کلید لایسنس', 'DD-••••-••••-7K2P',
                      const HugeIcon(icon: HugeIcons.strokeRoundedCopy01, size: 17, color: muted)),
                ]),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.fromLTRB(14, 11, 14, 11),
                decoration: BoxDecoration(color: amber.withValues(alpha: .13),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: amber.withValues(alpha: .35))),
                child: Row(children: [
                  const HugeIcon(icon: HugeIcons.strokeRoundedNotification02, size: 20, color: amber),
                  const SizedBox(width: 10),
                  Expanded(child: Text('۳۰ روز قبل از پایان سال، یادآوری تمدید می‌فرستیم.',
                      style: v(11.5, ink, FontWeight.w600))),
                ]),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.fromLTRB(14, 11, 14, 8),
                decoration: BoxDecoration(color: Colors.white,
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(color: border)),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('همه امکانات، بدون سقف پیچیده', style: v(13.5, ink, FontWeight.w700)),
                  const SizedBox(height: 4),
                  Wrap(spacing: 7, runSpacing: 7, children: [
                    for (final t in ['پرسنل و حقوق', 'فاکتور و پیش‌فاکتور', 'انبارداری', 'پروژه و سود', 'چک‌ها', 'هوش مصنوعی', 'بکاپ درایو'])
                      chip(t, limeDeep),
                  ]),
                  const SizedBox(height: 8),
                ]),
              ),
              const SizedBox(height: 14),
              Row(children: [
                Expanded(child: Container(height: 52, alignment: Alignment.center,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(colors: [Color(0xFFD2F47E), Color(0xFF9DBE3F)]),
                    borderRadius: BorderRadius.circular(18)),
                  child: Text('تمدید یک‌ساله', style: v(14, black, FontWeight.w700)))),
                const SizedBox(width: 10),
                Container(height: 52, padding: const EdgeInsets.symmetric(horizontal: 18),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: black, borderRadius: BorderRadius.circular(18)),
                  child: Text('فعال‌سازی کلید', style: v(13, lime, FontWeight.w700))),
              ]),
            ]),
          ),
          Positioned(bottom: 14, right: 16, left: 16, child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
            decoration: BoxDecoration(color: black.withValues(alpha: .94),
              borderRadius: BorderRadius.circular(28),
              boxShadow: [BoxShadow(color: black.withValues(alpha: .3), blurRadius: 30, offset: const Offset(0, 16))]),
            child: Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
              for (final (ic, t, on) in [
                (HugeIcons.strokeRoundedHome01, 'پیشخوان', false),
                (HugeIcons.strokeRoundedUserGroup, 'پرسنل', false),
                (HugeIcons.strokeRoundedSettings01, 'تنظیمات', true),
              ])
                Column(mainAxisSize: MainAxisSize.min, children: [
                  HugeIcon(icon: ic, size: 19, color: on ? lime : const Color(0xFF9A9AA2)),
                  Text(t, style: v(10, on ? lime : const Color(0xFF9A9AA2), on ? FontWeight.w700 : FontWeight.w400)),
                ]),
            ]),
          )),
        ]),
      ),
    );
  }
}

void main() {
  testWidgets('stage7 annual concept capture', (tester) async {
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
    final key = GlobalKey();
    await tester.pumpWidget(MaterialApp(
      debugShowCheckedModeBanner: false,
      home: RepaintBoundary(key: key, child: const Annual()),
    ));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.runAsync(() async {
      final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 2);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      await File('ui-preview/stage7-annual-license-concept.png')
          .writeAsBytes(bytes!.buffer.asUint8List());
      // ignore: avoid_print
      print('captured stage7-annual-license-concept (${bytes.lengthInBytes} bytes)');
    });
  });
}
