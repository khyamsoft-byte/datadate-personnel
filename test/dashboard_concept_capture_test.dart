import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hugeicons/hugeicons.dart';

const black = Color(0xFF141416);
const lime = Color(0xFFBFE35C);
const bg = Color(0xFFF4F4F1);
const muted = Color(0xFF76767E);
const border = Color(0xFFE7E7DF);

TextStyle v(double s, Color c, [FontWeight w = FontWeight.w400]) =>
    TextStyle(fontFamily: 'Vazirmatn', fontSize: s, color: c, fontWeight: w, height: 1.5);
TextStyle l(double s, Color c) =>
    TextStyle(fontFamily: 'Lalezar', fontSize: s, color: c, height: 1.2);

Widget card(Widget child, {Color? color, EdgeInsets? pad}) => Container(
      padding: pad ?? const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: color ?? Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: color == null ? Border.all(color: border) : null,
        boxShadow: [BoxShadow(color: black.withValues(alpha: .05), blurRadius: 16, offset: const Offset(0, 6))],
      ),
      child: child,
    );

Widget kpi(String label, String value, {bool limeValue = false}) => Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: .09),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: Colors.white.withValues(alpha: .16)),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: v(10.5, const Color(0xFFC9C9CE))),
          FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerRight, child: Text(value, maxLines: 1, style: v(16.5, limeValue ? lime : Colors.white, FontWeight.w700))),
        ]),
      ),
    );

Widget quick(String icon, String label) => Expanded(
      child: card(Column(children: [
        Image.asset('assets/icons3d/$icon.webp', width: 40, height: 40),
        const SizedBox(height: 5),
        Text(label, style: v(11, const Color(0xFF1C1C1E), FontWeight.w600)),
      ]), pad: const EdgeInsets.symmetric(vertical: 12, horizontal: 4)),
    );

Widget person(String initial, String name, {bool off = false}) => Column(children: [
      Stack(clipBehavior: Clip.none, children: [
        CircleAvatar(
          radius: 22,
          backgroundColor: off ? const Color(0xFFF0F0EC) : const Color(0xFFEFF6DC),
          child: Text(initial, style: v(16, off ? const Color(0xFF9A9AA2) : const Color(0xFF3E5410), FontWeight.w700)),
        ),
        Positioned(
          bottom: 1, left: 1,
          child: Container(
            width: 13, height: 13,
            decoration: BoxDecoration(
              color: off ? const Color(0xFFC9C9CE) : const Color(0xFF4CAF7D),
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 2.5),
            ),
          ),
        ),
      ]),
      const SizedBox(height: 5),
      Text(name, style: v(10.5, const Color(0xFF55555E))),
    ]);

Widget section(String title, String more) => Padding(
      padding: const EdgeInsets.fromLTRB(2, 13, 2, 8),
      child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        Text(title, style: v(15, const Color(0xFF1C1C1E), FontWeight.w700)),
        Text(more, style: v(11.5, const Color(0xFF7A9A2E), FontWeight.w600)),
      ]),
    );

Widget invoiceRow(String name, String sub, String pill, bool warn) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 11),
      child: Row(children: [
        Image.asset('assets/icons3d/invoice.webp', width: 38, height: 38),
        const SizedBox(width: 11),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(name, style: v(13, const Color(0xFF1C1C1E), FontWeight.w600)),
          Text(sub, style: v(10.5, const Color(0xFF9A9AA2))),
        ])),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
          decoration: BoxDecoration(
            color: warn ? const Color(0xFFFBF0DC) : const Color(0xFFEFF6DC),
            borderRadius: BorderRadius.circular(99),
          ),
          child: Text(pill, style: v(10, warn ? const Color(0xFFA96F14) : const Color(0xFF5C7A1E), FontWeight.w700)),
        ),
      ]),
    );

Widget navItem(List<List<dynamic>> icon, String label, {bool on = false}) => Expanded(
      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        HugeIcon(icon: icon, size: 22, color: on ? lime : const Color(0xFF9A9AA2)),
        Text(label, style: v(10, on ? lime : const Color(0xFF9A9AA2))),
      ]),
    );

class Concept extends StatelessWidget {
  const Concept({super.key});
  @override
  Widget build(BuildContext context) {
    final bars = [.38, .55, .44, .82, .63, .72, 1.0];
    final days = ['ش', 'ی', 'د', 'س', 'چ', 'پ', 'ج'];
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Material(
        color: bg,
        child: Stack(children: [
          Positioned(top: -90, right: -60, child: Container(width: 280, height: 280, decoration: BoxDecoration(shape: BoxShape.circle, gradient: RadialGradient(colors: [lime.withValues(alpha: .4), lime.withValues(alpha: 0)])))),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 18, 16, 0),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                Container(width: 44, height: 44, decoration: const BoxDecoration(color: black, shape: BoxShape.circle), child: const HugeIcon(icon: HugeIcons.strokeRoundedMenu01, color: lime, size: 20)),
                const SizedBox(width: 10),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('دیتادیت', style: l(23, const Color(0xFF1C1C1E))),
                  Text('مدیریت پرسنل و کسب‌وکار', style: v(11, muted)),
                ])),
                CircleAvatar(radius: 22, backgroundColor: lime, child: Text('ا', style: v(16, const Color(0xFF1A2405), FontWeight.w700))),
              ]),
              const SizedBox(height: 13),
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(28),
                  gradient: const LinearGradient(colors: [Color(0xFF232329), black, Color(0xFF1E2A12)], begin: Alignment.topRight, end: Alignment.bottomLeft),
                  boxShadow: [BoxShadow(color: black.withValues(alpha: .28), blurRadius: 34, offset: const Offset(0, 18))],
                ),
                child: Column(children: [
                  Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('سلام امیر', style: l(25, Colors.white)),
                      Text('یکشنبه ۷ دی ۱۴۰۵ · خلاصه امروز کسب‌وکارت', style: v(11.5, lime)),
                    ])),
                    Image.asset('assets/icons3d/dashboard.webp', width: 54, height: 54),
                  ]),
                  const SizedBox(height: 12),
                  Row(children: [
                    kpi('فروش امروز', '۴۸٫۵ میلیون', limeValue: true),
                    const SizedBox(width: 10),
                    kpi('پرسنل حاضر', '۸ از ۱۰ نفر'),
                    const SizedBox(width: 10),
                    kpi('فاکتور باز', '۶ فاکتور'),
                  ]),
                ]),
              ),
              const SizedBox(height: 16),
              Row(children: [
                quick('invoice', 'فاکتور جدید'), const SizedBox(width: 10),
                quick('attendance', 'ثبت حضور'), const SizedBox(width: 10),
                quick('personnel', 'افزودن پرسنل'), const SizedBox(width: 10),
                quick('payroll', 'ثبت چک'),
              ]),
              section('پرسنل حاضر امروز', 'همه پرسنل ←'),
              card(Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                person('س', 'سارا'), person('م', 'محمد'), person('ن', 'نگار'), person('ع', 'علی'),
                person('ر', 'رضا · مرخصی', off: true),
              ]), pad: const EdgeInsets.all(14)),
              const SizedBox(height: 12),
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(flex: 135, child: card(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('فروش هفته', style: v(11, muted)),
                  Text('۲۱۲ میلیون تومان', style: v(17, const Color(0xFF1C1C1E), FontWeight.w700)),
                  const SizedBox(height: 12),
                  Directionality(
                    textDirection: TextDirection.ltr,
                    child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                      for (var i = 0; i < 7; i++) ...[
                        if (i > 0) const SizedBox(width: 7),
                        Expanded(child: Column(children: [
                          Container(
                            height: 50 * bars[i],
                            decoration: BoxDecoration(
                              borderRadius: const BorderRadius.vertical(top: Radius.circular(7), bottom: Radius.circular(3)),
                              gradient: (i == 3 || i == 6)
                                  ? const LinearGradient(colors: [Color(0xFFD2F47E), Color(0xFF9DBE3F)], begin: Alignment.topCenter, end: Alignment.bottomCenter)
                                  : null,
                              color: (i == 3 || i == 6) ? null : const Color(0xFFE3EBCB),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(days[i], style: v(9.5, const Color(0xFF9A9AA2))),
                        ])),
                      ],
                    ]),
                  ),
                ]))),
                const SizedBox(width: 12),
                Expanded(flex: 100, child: card(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('چک‌های نزدیک', style: v(11, lime)),
                  Text('۳ چک', style: v(17, Colors.white, FontWeight.w700)),
                  for (final c in [('فردا', '۲۵ م'), ('۱۲ دی', '۴۰ م'), ('۱۸ دی', '۱۵ م')])
                    Padding(
                      padding: const EdgeInsets.only(top: 11),
                      child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                        Text(c.$1, style: v(11.5, const Color(0xFFE8E8EA))),
                        Text(c.$2, style: v(11.5, Colors.white, FontWeight.w700)),
                      ]),
                    ),
                ]), color: black)),
              ]),
              section('فاکتورهای باز', 'همه فاکتورها ←'),
              card(Column(children: [
                invoiceRow('فروشگاه مرکزی', 'فاکتور ۱۰۴۲ · مانده ۱۲٫۵ میلیون', 'نیمه‌پرداخت', true),
              ]), pad: const EdgeInsets.symmetric(horizontal: 15, vertical: 6)),
            ]),
          ),
          Positioned(
            bottom: 14, right: 14, left: 14,
            child: Container(
              height: 70,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              decoration: BoxDecoration(color: black.withValues(alpha: .94), borderRadius: BorderRadius.circular(26), boxShadow: [BoxShadow(color: black.withValues(alpha: .35), blurRadius: 32, offset: const Offset(0, 16))]),
              child: Row(children: [
                navItem(HugeIcons.strokeRoundedHome01, 'پیشخوان', on: true),
                navItem(HugeIcons.strokeRoundedUserGroup, 'پرسنل'),
                Transform.translate(
                  offset: const Offset(0, -17),
                  child: Container(
                    width: 56, height: 56,
                    decoration: BoxDecoration(shape: BoxShape.circle, gradient: const LinearGradient(colors: [Color(0xFFD2F47E), Color(0xFF9DBE3F)]), border: Border.all(color: bg, width: 5)),
                    child: const HugeIcon(icon: HugeIcons.strokeRoundedAdd01, color: black, size: 27),
                  ),
                ),
                navItem(HugeIcons.strokeRoundedInvoice01, 'فاکتورها'),
                navItem(HugeIcons.strokeRoundedLayer, 'بیشتر'),
              ]),
            ),
          ),
        ]),
      ),
    );
  }
}

void main() {
  testWidgets('dashboard concept capture', (tester) async {
    tester.view.physicalSize = const Size(780, 1688);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.runAsync(() async {
    for (final e in {
      'Vazirmatn': ['assets/fonts/Vazirmatn-Regular.ttf', 'assets/fonts/Vazirmatn-SemiBold.ttf', 'assets/fonts/Vazirmatn-Bold.ttf'],
      'Lalezar': ['assets/fonts/Lalezar-Regular.ttf'],
    }.entries) {
      final loader = FontLoader(e.key);
      for (final p in e.value) {
        final bytes = await File(p).readAsBytes();
        loader.addFont(Future.value(ByteData.view(bytes.buffer)));
      }
      await loader.load();
    }
    });
    final key = GlobalKey();
    await tester.pumpWidget(RepaintBoundary(key: key, child: const SizedBox(width: 390, height: 844, child: Concept())));
    await tester.runAsync(() async {
      for (final a in ['dashboard','invoice','attendance','personnel','payroll']) {
        await precacheImage(AssetImage('assets/icons3d/$a.webp'), key.currentContext!);
      }
    });
    await tester.pump(const Duration(milliseconds: 300));
    await tester.runAsync(() async {
      final boundary = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 2);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      await File('ui-preview/dashboard-concept.png').writeAsBytes(data!.buffer.asUint8List());
    });
  });
}
