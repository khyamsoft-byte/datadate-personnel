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
  fontFamily: 'Vazirmatn',
  fontSize: s,
  color: c,
  fontWeight: w,
  height: 1.45,
);
TextStyle l(double s, Color c) =>
    TextStyle(fontFamily: 'Lalezar', fontSize: s, color: c, height: 1.2);

Widget card(Widget child, {Color? color, EdgeInsets? pad}) => Container(
  padding: pad ?? const EdgeInsets.all(14),
  decoration: BoxDecoration(
    color: color ?? Colors.white,
    borderRadius: BorderRadius.circular(22),
    border: color == null ? Border.all(color: border) : null,
    boxShadow: [
      BoxShadow(
        color: black.withValues(alpha: .05),
        blurRadius: 16,
        offset: const Offset(0, 6),
      ),
    ],
  ),
  child: child,
);

Widget glassKpi(String label, String value) => Expanded(
  child: Container(
    padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
    decoration: BoxDecoration(
      color: Colors.white.withValues(alpha: .1),
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: Colors.white.withValues(alpha: .16)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: v(10, const Color(0xFFC9C9CE))),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerRight,
          child: Text(
            value,
            maxLines: 1,
            style: v(15, Colors.white, FontWeight.w700),
          ),
        ),
      ],
    ),
  ),
);

Widget chip(String label, {bool on = false, List<List<dynamic>>? icon}) =>
    Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
      decoration: BoxDecoration(
        color: on ? black : Colors.white,
        borderRadius: BorderRadius.circular(99),
        border: Border.all(color: on ? black : border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            HugeIcon(icon: icon, size: 14, color: on ? lime : limeDeep),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: v(11, on ? lime : const Color(0xFF55555E), FontWeight.w600),
          ),
        ],
      ),
    );

Widget pill(String label, Color bgc, Color fg) => Container(
  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
  decoration: BoxDecoration(
    color: bgc,
    borderRadius: BorderRadius.circular(99),
  ),
  child: Text(label, style: v(9.5, fg, FontWeight.w700)),
);

Widget section(String title, String more) => Padding(
  padding: const EdgeInsets.fromLTRB(2, 9, 2, 6),
  child: Row(
    mainAxisAlignment: MainAxisAlignment.spaceBetween,
    children: [
      Text(title, style: v(14.5, ink, FontWeight.w700)),
      Text(more, style: v(11, limeDeep, FontWeight.w600)),
    ],
  ),
);

Widget topBar(String title, String sub, String add) => Row(
  children: [
    Container(
      width: 42,
      height: 42,
      decoration: const BoxDecoration(color: black, shape: BoxShape.circle),
      child: const HugeIcon(
        icon: HugeIcons.strokeRoundedMenu01,
        color: lime,
        size: 19,
      ),
    ),
    const SizedBox(width: 10),
    Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: l(22, ink)),
          Text(sub, style: v(10.5, muted)),
        ],
      ),
    ),
    Container(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(99),
        gradient: const LinearGradient(
          colors: [Color(0xFFD2F47E), Color(0xFF9DBE3F)],
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const HugeIcon(
            icon: HugeIcons.strokeRoundedAdd01,
            color: Color(0xFF1A2405),
            size: 15,
          ),
          const SizedBox(width: 4),
          Text(add, style: v(12, const Color(0xFF1A2405), FontWeight.w700)),
        ],
      ),
    ),
  ],
);

Widget hero(Widget child) => Container(
  padding: const EdgeInsets.all(16),
  decoration: BoxDecoration(
    borderRadius: BorderRadius.circular(26),
    gradient: const LinearGradient(
      colors: [Color(0xFF232329), black, Color(0xFF1E2A12)],
      begin: Alignment.topRight,
      end: Alignment.bottomLeft,
    ),
    boxShadow: [
      BoxShadow(
        color: black.withValues(alpha: .28),
        blurRadius: 32,
        offset: const Offset(0, 16),
      ),
    ],
  ),
  child: child,
);

Widget nav() => Positioned(
  bottom: 12,
  right: 14,
  left: 14,
  child: Container(
    height: 66,
    padding: const EdgeInsets.symmetric(horizontal: 8),
    decoration: BoxDecoration(
      color: black.withValues(alpha: .94),
      borderRadius: BorderRadius.circular(25),
    ),
    child: Row(
      children: [
        navItem(HugeIcons.strokeRoundedHome01, 'پیشخوان'),
        navItem(HugeIcons.strokeRoundedBriefcase01, 'پروژه‌ها', on: true),
        Transform.translate(
          offset: const Offset(0, -16),
          child: Container(
            width: 54,
            height: 54,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: const LinearGradient(
                colors: [Color(0xFFD2F47E), Color(0xFF9DBE3F)],
              ),
              border: Border.all(color: bg, width: 5),
            ),
            child: const HugeIcon(
              icon: HugeIcons.strokeRoundedAdd01,
              color: black,
              size: 26,
            ),
          ),
        ),
        navItem(HugeIcons.strokeRoundedCalendar03, 'پیگیری'),
        navItem(HugeIcons.strokeRoundedLayer, 'بیشتر'),
      ],
    ),
  ),
);

Widget navItem(List<List<dynamic>> icon, String label, {bool on = false}) =>
    Expanded(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          HugeIcon(
            icon: icon,
            size: 21,
            color: on ? lime : const Color(0xFF9A9AA2),
          ),
          Text(label, style: v(9.5, on ? lime : const Color(0xFF9A9AA2))),
        ],
      ),
    );

Widget shell(List<Widget> children) => Directionality(
  textDirection: TextDirection.rtl,
  child: Material(
    color: bg,
    child: Stack(
      children: [
        Positioned(
          top: -90,
          right: -60,
          child: Container(
            width: 280,
            height: 280,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                colors: [lime.withValues(alpha: .4), lime.withValues(alpha: 0)],
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.topCenter,
            child: SizedBox(
              width: 388,
              height: 868,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: children,
              ),
            ),
          ),
        ),
        nav(),
      ],
    ),
  ),
);


Widget thumb(List<List<dynamic>> icon) => Container(
  width: 38, height: 38,
  decoration: BoxDecoration(color: black, borderRadius: BorderRadius.circular(13)),
  child: HugeIcon(icon: icon, color: lime, size: 19),
);

Widget projectCard(String name, String sub, String margin, Color mBg, Color mFg,
    List<(double, Color)> segs, List<(String, String)> nums) => card(Column(children: [
  Row(children: [
    thumb(HugeIcons.strokeRoundedBriefcase01),
    const SizedBox(width: 10),
    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(name, style: v(13.5, ink, FontWeight.w700)),
      Text(sub, style: v(10, muted)),
    ])),
    pill(margin, mBg, mFg),
  ]),
  const SizedBox(height: 10),
  ClipRRect(borderRadius: BorderRadius.circular(99), child: Row(children: [
    for (final (f, c) in segs) Expanded(flex: (f * 100).round(), child: Container(height: 7, color: c)),
  ])),
  const SizedBox(height: 8),
  Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
    for (final (k, val) in nums)
      Text.rich(TextSpan(children: [
        TextSpan(text: '$k ', style: v(10, muted)),
        TextSpan(text: val, style: v(11.5, k == 'سود' ? const Color(0xFF5C7A1E) : ink, FontWeight.w700)),
      ])),
  ]),
]));

Widget checkRow(String name, String sub, String amt, String when, Widget st) =>
  Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: Row(children: [
    thumb(HugeIcons.strokeRoundedMoney01),
    const SizedBox(width: 10),
    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(name, style: v(13, ink, FontWeight.w700)),
      Text(sub, style: v(10, muted), maxLines: 1, overflow: TextOverflow.ellipsis),
    ])),
    Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
      Text(amt, style: v(12.5, ink, FontWeight.w700)),
      Text(when, style: v(9.5, muted)),
    ]),
    const SizedBox(width: 8), st,
  ]));

class ProjectsChecksConcept extends StatelessWidget {
  const ProjectsChecksConcept({super.key});
  @override
  Widget build(BuildContext context) => shell([
    topBar('پروژه‌ها و چک‌ها', 'سود هر پروژه و سررسید چک‌ها', 'پروژه جدید'),
    const SizedBox(height: 12),
    hero(Column(children: [
      Row(children: [
        Container(width:54,height:54,decoration:BoxDecoration(color:lime.withValues(alpha:.16),borderRadius:BorderRadius.circular(18),border:Border.all(color:lime.withValues(alpha:.4))),child:const HugeIcon(icon:HugeIcons.strokeRoundedChartLineData01,color:lime,size:28)),
        const SizedBox(width: 11),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('سود خالص پروژه‌های جاری', style: v(11, const Color(0xFFC9C9CE))),
          Text('۴۸٬۵۰۰٬۰۰۰ تومان', style: l(25, lime)),
        ])),
      ]),
      const SizedBox(height: 12),
      Row(children: [
        glassKpi('درآمد پروژه‌ها', '۹۲ میلیون'),
        const SizedBox(width: 9),
        glassKpi('مواد اولیه', '۲۷٫۵ میلیون'),
        const SizedBox(width: 9),
        glassKpi('هزینه پرسنل', '۱۶ میلیون'),
      ]),
    ])),
    const SizedBox(height: 11),
    SingleChildScrollView(scrollDirection: Axis.horizontal, child: Row(children: [
      chip('همه پروژه‌ها', on: true, icon: HugeIcons.strokeRoundedBriefcase01),
      const SizedBox(width: 7),
      chip('در حال اجرا', icon: HugeIcons.strokeRoundedChartLineData01),
      const SizedBox(width: 7),
      chip('تمام‌شده', icon: HugeIcons.strokeRoundedCheckmarkCircle02),
      const SizedBox(width: 7),
      chip('سودآورترین', icon: HugeIcons.strokeRoundedChartColumn),
    ])),
    section('پروژه‌ها', 'رتبه‌بندی سود ←'),
    projectCard('بازسازی فروشگاه مرکزی', 'مشتری: آقای رضایی · شروع ۱ آذر', 'حاشیه سود ۵۸٪',
      const Color(0xFFEFF6DC), const Color(0xFF5C7A1E),
      [(0.31, const Color(0xFFE8A33D)), (0.16, const Color(0xFF6495D8)), (0.53, lime)],
      [('درآمد', '۴۰ م'), ('مواد', '۱۲٫۵ م'), ('پرسنل', '۶٫۵ م'), ('سود', '۲۱ م تومان')]),
    const SizedBox(height: 9),
    projectCard('نصب تجهیزات کافه', 'مشتری: خانم محمدی · شروع ۱۰ آذر', 'حاشیه سود ۳۲٪',
      const Color(0xFFFBF0DC), const Color(0xFFA96F14),
      [(0.36, const Color(0xFFE8A33D)), (0.32, const Color(0xFF6495D8)), (0.32, lime)],
      [('درآمد', '۲۵ م'), ('مواد', '۹ م'), ('پرسنل', '۸ م'), ('سود', '۸ م تومان')]),
    section('چک‌های نزدیک', 'ثبت چک ←'),
    Container(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
      decoration: BoxDecoration(color: const Color(0xFFFBF0DC), borderRadius: BorderRadius.circular(17),
        border: Border.all(color: const Color(0xFFEFD9AC))),
      child: Row(children: [
        const HugeIcon(icon: HugeIcons.strokeRoundedNotification02, size: 17, color: Color(0xFFA96F14)),
        const SizedBox(width: 8),
        Expanded(child: Text('۲ چک این هفته سررسید می‌شود · یادآوری ۳ روز قبل فعال است',
          style: v(11, const Color(0xFF8A5A10), FontWeight.w600))),
      ]),
    ),
    const SizedBox(height: 9),
    card(Column(children: [
      checkRow('چک دریافتی · آقای رضایی', 'بانک ملت · ۴۵۶۷۸۱ · سررسید ۱۲ دی', '۱۵٬۰۰۰٬۰۰۰', '۲ روز مانده',
        pill('نزدیک', const Color(0xFFFBF0DC), const Color(0xFFA96F14))),
      const Divider(height: 1, color: Color(0xFFF0F0EA)),
      checkRow('چک پرداختی · تأمین‌کننده مواد', 'بانک صادرات · ۹۸۷۶۵۴ · سررسید ۱۵ دی', '۸٬۵۰۰٬۰۰۰', '۵ روز مانده',
        pill('در انتظار', const Color(0xFFEEEEF1), muted)),
      const Divider(height: 1, color: Color(0xFFF0F0EA)),
      checkRow('چک دریافتی · خانم محمدی', 'بانک ملی · ۱۲۳۴۵۶ · سررسید ۵ دی', '۱۰٬۰۰۰٬۰۰۰', 'وصول شد',
        pill('تسویه', const Color(0xFFEFF6DC), const Color(0xFF5C7A1E))),
    ]), pad: const EdgeInsets.symmetric(horizontal: 14, vertical: 2)),
  ]);
}

Widget calCell(int d, {bool sel = false, bool over = false, List<Color> dots = const []}) =>
  Expanded(child: Container(
    margin: const EdgeInsets.all(2.5), height: 42,
    decoration: BoxDecoration(
      color: sel ? black : (over ? const Color(0xFFFBE9E6) : const Color(0xFFF7F7F3)),
      borderRadius: BorderRadius.circular(13),
    ),
    child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
      Text('$d'.replaceAllMapped(RegExp(r'\d'), (m) => '۰۱۲۳۴۵۶۷۸۹'[int.parse(m[0]!)]),
        style: v(12.5, sel ? lime : (over ? const Color(0xFFC0453A) : ink), FontWeight.w600)),
      const SizedBox(height: 2),
      Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        for (final c in dots) Container(width: 6, height: 6, margin: const EdgeInsets.symmetric(horizontal: 1.5),
          decoration: BoxDecoration(color: c, shape: BoxShape.circle)),
      ]),
    ]),
  ));

Widget planRow(List<List<dynamic>> icon, String name, String sub, Widget st) =>
  Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: Row(children: [
    thumb(icon),
    const SizedBox(width: 10),
    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(name, style: v(13, ink, FontWeight.w700)),
      Text(sub, style: v(10, muted)),
    ])),
    st,
  ]));

class FollowupCalendarConcept extends StatelessWidget {
  const FollowupCalendarConcept({super.key});
  @override
  Widget build(BuildContext context) {
    const limeDot = Color(0xFF9DBE3F), amber = Color(0xFFE8A33D),
        red = Color(0xFFD96C5F), blue = Color(0xFF6495D8);
    final marks = <int, List<Color>>{3: [red], 5: [limeDot], 8: [limeDot, amber],
      9: [limeDot], 12: [blue, limeDot], 15: [amber], 18: [limeDot],
      22: [limeDot, blue], 26: [amber]};
    return shell([
      topBar('پیگیری روزانه', 'تقویم شمسی سررسیدها و پیگیری‌ها', 'پیگیری جدید'),
      const SizedBox(height: 12),
      hero(Column(children: [
        Row(children: [
          Container(width:54,height:54,decoration:BoxDecoration(color:lime.withValues(alpha:.16),borderRadius:BorderRadius.circular(18),border:Border.all(color:lime.withValues(alpha:.4))),child:const HugeIcon(icon:HugeIcons.strokeRoundedCalendar03,color:lime,size:28)),
          const SizedBox(width: 11),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('خلاصه دی‌ماه', style: v(11, const Color(0xFFC9C9CE))),
            Text('۱۸ پیگیری · ۶ سررسید فاکتور', style: l(23, lime)),
          ])),
        ]),
        const SizedBox(height: 12),
        Row(children: [
          glassKpi('امروز', '۴ پیگیری'),
          const SizedBox(width: 9),
          glassKpi('سررسید گذشته', '۲ فاکتور'),
          const SizedBox(width: 9),
          glassKpi('موفق این ماه', '۱۱ مورد'),
        ]),
      ])),
      const SizedBox(height: 11),
      card(Column(children: [
        Row(children: [
          Container(width: 32, height: 32, decoration: const BoxDecoration(color: black, shape: BoxShape.circle),
            child: const HugeIcon(icon: HugeIcons.strokeRoundedArrowRight01, color: lime, size: 16)),
          Expanded(child: Text('دی ۱۴۰۵', textAlign: TextAlign.center, style: l(19, ink))),
          Container(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
            decoration: BoxDecoration(color: const Color(0xFFEFF6DC), borderRadius: BorderRadius.circular(99)),
            child: Text('امروز', style: v(11, const Color(0xFF5C7A1E), FontWeight.w700))),
          const SizedBox(width: 8),
          Container(width: 32, height: 32, decoration: const BoxDecoration(color: black, shape: BoxShape.circle),
            child: const HugeIcon(icon: HugeIcons.strokeRoundedArrowLeft01, color: lime, size: 16)),
        ]),
        const SizedBox(height: 10),
        Row(children: [for (final d in ['شنبه','یکشنبه','دوشنبه','سه‌شنبه','چهارشنبه','پنجشنبه','جمعه'])
          Expanded(child: Text(d, textAlign: TextAlign.center, style: v(9.5, muted, FontWeight.w600)))]),
        const SizedBox(height: 5),
        for (var w = 0; w < 5; w++)
          Row(children: [
            for (var i = 1; i <= 7; i++)
              if (w * 7 + i - 3 < 1 || w * 7 + i - 3 > 30)
                const Expanded(child: SizedBox(height: 47))
              else
                calCell(w * 7 + i - 3, sel: w * 7 + i - 3 == 8,
                  over: w * 7 + i - 3 == 3, dots: marks[w * 7 + i - 3] ?? const []),
          ]),
        const SizedBox(height: 8),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          for (final (c, t) in [(limeDot, 'پیگیری'), (amber, 'سررسید فاکتور'), (red, 'گذشته'), (blue, 'چک')]) ...[
            Container(width: 8, height: 8, decoration: BoxDecoration(color: c, shape: BoxShape.circle)),
            const SizedBox(width: 4),
            Text(t, style: v(10, muted)),
            const SizedBox(width: 12),
          ],
        ]),
      ]), pad: const EdgeInsets.all(13)),
      section('برنامه امروز · سه‌شنبه ۸ دی', 'همه پیگیری‌ها ←'),
      card(Column(children: [
        planRow(HugeIcons.strokeRoundedCall02, 'تماس با آقای رضایی',
          'پیگیری پرداخت فاکتور ۱۲۴ · ساعت ۱۰:۰۰',
          pill('در انتظار', const Color(0xFFFBF0DC), const Color(0xFFA96F14))),
        const Divider(height: 1, color: Color(0xFFF0F0EA)),
        planRow(HugeIcons.strokeRoundedInvoice01, 'سررسید فاکتور خانم محمدی',
          'مانده ۴٬۵۰۰٬۰۰۰ تومان · امروز',
          pill('سررسید', const Color(0xFFFBE9E6), const Color(0xFFC0453A))),
        const Divider(height: 1, color: Color(0xFFF0F0EA)),
        planRow(HugeIcons.strokeRoundedMoney01, 'چک دریافتی آقای کریمی',
          '۱۵٬۰۰۰٬۰۰۰ تومان · ۱۲ دی',
          pill('چک', const Color(0xFFEEEEF1), muted)),
      ]), pad: const EdgeInsets.symmetric(horizontal: 14, vertical: 2)),
    ]);
  }
}

void main() {
  testWidgets('stage5 concept capture', (tester) async {
    tester.view.physicalSize = const Size(780, 1688);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.runAsync(() async {
      for (final e in {
        'Vazirmatn': [
          'assets/fonts/Vazirmatn-Regular.ttf',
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
    await capture(const ProjectsChecksConcept(), 'stage5-projects-checks-concept');
    await capture(const FollowupCalendarConcept(), 'stage5-followup-calendar-concept');
  });
}
