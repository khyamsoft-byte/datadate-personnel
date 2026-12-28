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
        navItem(HugeIcons.strokeRoundedUserGroup, 'پرسنل', on: true),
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
        navItem(HugeIcons.strokeRoundedInvoice01, 'فاکتورها'),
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

Widget personRow(
  String init,
  String name,
  String sub,
  double frac,
  String sales,
  Widget status,
) => Padding(
  padding: const EdgeInsets.symmetric(vertical: 6),
  child: Row(
    children: [
      CircleAvatar(
        radius: 20,
        backgroundColor: const Color(0xFFEFF6DC),
        child: Text(
          init,
          style: v(12, const Color(0xFF3E5410), FontWeight.w700),
        ),
      ),
      const SizedBox(width: 10),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(name, style: v(13, ink, FontWeight.w700)),
            Text(
              sub,
              style: v(10, muted),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 4),
            ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: LinearProgressIndicator(
                value: frac,
                minHeight: 6,
                backgroundColor: const Color(0xFFEFEFE8),
                valueColor: const AlwaysStoppedAnimation(Color(0xFF9DBE3F)),
              ),
            ),
          ],
        ),
      ),
      const SizedBox(width: 9),
      Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text(sales, style: v(12, ink, FontWeight.w700)),
          Text('فروش ماه', style: v(9, muted)),
          const SizedBox(height: 3),
          status,
        ],
      ),
    ],
  ),
);

Widget field(String label, String value) => Expanded(
  child: Container(
    padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
    decoration: BoxDecoration(
      color: const Color(0xFFF7F7F3),
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: const Color(0xFFEDEDE4)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: v(9.5, muted)),
        Text(value, style: v(12, ink, FontWeight.w600)),
      ],
    ),
  ),
);

class PersonnelConcept extends StatelessWidget {
  const PersonnelConcept({super.key});
  @override
  Widget build(BuildContext context) => shell([
    topBar('پرسنل', '۱۲ نفر · ۹ حاضر امروز', 'افزودن پرسنل'),
    const SizedBox(height: 12),
    hero(
      Column(
        children: [
          Row(
            children: [
              Image.asset(
                'assets/icons3d/personnel.webp',
                width: 50,
                height: 50,
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'فروش تیم در دی‌ماه',
                      style: v(11, const Color(0xFFC9C9CE)),
                    ),
                    Text('۱۸۴٬۵۰۰٬۰۰۰ تومان', style: l(25, lime)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              glassKpi('پرسنل فعال', '۱۲ نفر'),
              const SizedBox(width: 9),
              glassKpi('حاضر امروز', '۹ نفر'),
              const SizedBox(width: 9),
              glassKpi('پورسانت ماه', '۱۴٫۲ میلیون'),
            ],
          ),
        ],
      ),
    ),
    const SizedBox(height: 11),
    Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: .85),
        borderRadius: BorderRadius.circular(99),
        border: Border.all(color: border),
      ),
      child: Row(
        children: [
          const HugeIcon(
            icon: HugeIcons.strokeRoundedSearch01,
            size: 17,
            color: muted,
          ),
          const SizedBox(width: 8),
          Text('جستجو در نام، سمت یا شماره تماس…', style: v(12, muted)),
        ],
      ),
    ),
    const SizedBox(height: 9),
    SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          chip('همه', on: true, icon: HugeIcons.strokeRoundedUserGroup),
          const SizedBox(width: 7),
          chip('فروش', icon: HugeIcons.strokeRoundedStore01),
          const SizedBox(width: 7),
          chip('فنی', icon: HugeIcons.strokeRoundedSettings01),
          const SizedBox(width: 7),
          chip('حاضر امروز', icon: HugeIcons.strokeRoundedCheckmarkCircle02),
          const SizedBox(width: 7),
          chip('مرخصی', icon: HugeIcons.strokeRoundedBeach02),
        ],
      ),
    ),
    section('عملکرد این ماه', 'مرتب‌سازی: فروش ←'),
    card(
      Column(
        children: [
          personRow(
            'س‌ر',
            'سارا رضایی',
            'کارشناس فروش · ثابت ۱۸ م · پورسانت ۵٪',
            .86,
            '۶۲٫۴ میلیون',
            pill('حاضر', const Color(0xFFEFF6DC), const Color(0xFF5C7A1E)),
          ),
          const Divider(height: 1, color: Color(0xFFF0F0EA)),
          personRow(
            'م‌ا',
            'محمد احمدی',
            'تکنسین فنی · ثابت ۲۲ م · خدمت ۸٪',
            .64,
            '۴۸٫۱ میلیون',
            pill(
              'تأخیر ۱۲ دقیقه',
              const Color(0xFFFBF0DC),
              const Color(0xFFA96F14),
            ),
          ),
          const Divider(height: 1, color: Color(0xFFF0F0EA)),
          personRow(
            'ن‌ک',
            'نگار کریمی',
            'پشتیبانی · ثابت ۱۵ م · بدون پورسانت',
            .38,
            '۲۷٫۹ میلیون',
            pill('مرخصی', const Color(0xFFF0F0EC), muted),
          ),
        ],
      ),
      pad: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
    ),
    section('پروفایل پرسنل', 'سارا رضایی'),
    card(
      Column(
        children: [
          Row(
            children: [
              field('سمت و بخش', 'کارشناس فروش'),
              const SizedBox(width: 8),
              field('حقوق ثابت ماهانه', '۱۸٬۰۰۰٬۰۰۰ تومان'),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              field('درصد پورسانت کلی', '۵٪ فروش شخصی'),
              const SizedBox(width: 8),
              field('پورسانت هر خدمت', 'نصب ۸٪ · مشاوره ۳٪'),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              field('حضور این ماه', '۲۱ روز · ۲ تأخیر'),
              const SizedBox(width: 8),
              field('مانده مرخصی', '۶ روز از ۱۲ روز'),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 11),
                  decoration: BoxDecoration(
                    color: black,
                    borderRadius: BorderRadius.circular(15),
                  ),
                  child: Text(
                    'فیش حقوقی این ماه',
                    textAlign: TextAlign.center,
                    style: v(12, lime, FontWeight.w700),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 11),
                  decoration: BoxDecoration(
                    color: const Color(0xFFEFF6DC),
                    borderRadius: BorderRadius.circular(15),
                  ),
                  child: Text(
                    'ویرایش پرسنل',
                    textAlign: TextAlign.center,
                    style: v(12, const Color(0xFF5C7A1E), FontWeight.w700),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    ),
  ]);
}

Widget calDay(String d, {Color? bgc, Color? fg, bool today = false}) =>
    Expanded(
      child: Container(
        margin: const EdgeInsets.all(2.5),
        padding: const EdgeInsets.symmetric(vertical: 6),
        decoration: BoxDecoration(
          color: bgc ?? const Color(0xFFF7F7F3),
          borderRadius: BorderRadius.circular(11),
          border: today ? Border.all(color: black, width: 1.8) : null,
        ),
        child: Text(
          d,
          textAlign: TextAlign.center,
          style: v(11, fg ?? ink, FontWeight.w600),
        ),
      ),
    );

Widget kv(String label, String value, {bool total = false}) => Padding(
  padding: EdgeInsets.symmetric(vertical: total ? 7 : 4),
  child: Row(
    mainAxisAlignment: MainAxisAlignment.spaceBetween,
    children: [
      Text(label, style: v(12, muted)),
      total
          ? Text(value, style: l(19, const Color(0xFF5C7A1E)))
          : Text(value, style: v(12, ink, FontWeight.w700)),
    ],
  ),
);

class AttendancePayrollConcept extends StatelessWidget {
  const AttendancePayrollConcept({super.key});
  @override
  Widget build(BuildContext context) => shell([
    topBar('حضور و حقوق', 'یکشنبه ۶ دی ۱۴۰۵ · شیفت صبح', 'ثبت حضور'),
    const SizedBox(height: 12),
    hero(
      Column(
        children: [
          Row(
            children: [
              Container(
                width: 88,
                height: 88,
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: const HugeIcon(
                  icon: HugeIcons.strokeRoundedQrCode,
                  size: 70,
                  color: black,
                ),
              ),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('اسکن کن، حاضر شو', style: l(20, Colors.white)),
                    Text(
                      'ورود و خروج با اسکن QR یا کد دستی ثبت می‌شود',
                      style: v(11, const Color(0xFFC9C9CE)),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: .1),
                        borderRadius: BorderRadius.circular(13),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: .3),
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'کد دستی امروز',
                            style: v(11, const Color(0xFFC9C9CE)),
                          ),
                          Text('۴ ۸ ۲ ۹', style: v(14, lime, FontWeight.w700)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              glassKpi('حاضر', '۹ نفر'),
              const SizedBox(width: 9),
              glassKpi('تأخیر', '۲ نفر'),
              const SizedBox(width: 9),
              glassKpi('اضافه‌کاری امروز', '۳٫۵ ساعت'),
            ],
          ),
        ],
      ),
    ),
    const SizedBox(height: 11),
    Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: const Color(0xFFE9E9E2),
        borderRadius: BorderRadius.circular(15),
      ),
      child: Row(
        children: [
          for (final (i, t) in [
            'حضور و غیاب',
            'شیفت‌ها',
            'مرخصی',
            'حقوق',
          ].indexed)
            Expanded(
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 6),
                decoration: BoxDecoration(
                  color: i == 0 ? Colors.white : Colors.transparent,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  t,
                  textAlign: TextAlign.center,
                  style: v(11.5, i == 0 ? ink : muted, FontWeight.w600),
                ),
              ),
            ),
        ],
      ),
    ),
    section('تقویم حضور دی‌ماه', 'سارا رضایی'),
    card(
      Column(
        children: [
          Row(
            children: [
              for (final d in ['ش', 'ی', 'د', 'س', 'چ', 'پ', 'ج'])
                Expanded(
                  child: Text(
                    d,
                    textAlign: TextAlign.center,
                    style: v(9.5, muted),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              calDay(
                '۱',
                bgc: const Color(0xFFEFF6DC),
                fg: const Color(0xFF5C7A1E),
              ),
              calDay(
                '۲',
                bgc: const Color(0xFFEFF6DC),
                fg: const Color(0xFF5C7A1E),
              ),
              calDay(
                '۳',
                bgc: const Color(0xFFFBF0DC),
                fg: const Color(0xFFA96F14),
              ),
              calDay(
                '۴',
                bgc: const Color(0xFFEFF6DC),
                fg: const Color(0xFF5C7A1E),
              ),
              calDay(
                '۵',
                bgc: const Color(0xFFE9E9F6),
                fg: const Color(0xFF5B5BD6),
              ),
              calDay(
                '۶',
                bgc: const Color(0xFFEFF6DC),
                fg: const Color(0xFF5C7A1E),
                today: true,
              ),
              calDay('۷'),
            ],
          ),
          Row(
            children: [
              calDay(
                '۸',
                bgc: const Color(0xFFEFF6DC),
                fg: const Color(0xFF5C7A1E),
              ),
              calDay(
                '۹',
                bgc: const Color(0xFFEFF6DC),
                fg: const Color(0xFF5C7A1E),
              ),
              calDay(
                '۱۰',
                bgc: const Color(0xFFFBE9E6),
                fg: const Color(0xFFC0453A),
              ),
              calDay(
                '۱۱',
                bgc: const Color(0xFFEFF6DC),
                fg: const Color(0xFF5C7A1E),
              ),
              calDay(
                '۱۲',
                bgc: const Color(0xFFEFF6DC),
                fg: const Color(0xFF5C7A1E),
              ),
              calDay('۱۳'),
              calDay('۱۴'),
            ],
          ),
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                chip(
                  'حاضر ۲۱ روز',
                  icon: HugeIcons.strokeRoundedCheckmarkCircle02,
                ),
                const SizedBox(width: 7),
                chip('تأخیر ۲', icon: HugeIcons.strokeRoundedClock01),
                const SizedBox(width: 7),
                chip('غیبت ۱', icon: HugeIcons.strokeRoundedCancel01),
                const SizedBox(width: 7),
                chip('مرخصی ۱', icon: HugeIcons.strokeRoundedBeach02),
                const SizedBox(width: 7),
                chip('اضافه‌کاری ۹ ساعت', icon: HugeIcons.strokeRoundedTimer01),
              ],
            ),
          ),
        ],
      ),
      pad: const EdgeInsets.all(12),
    ),
    section('شیفت و مرخصی', 'درخواست جدید ←'),
    Row(
      children: [
        field('شیفت این هفته', 'صبح · ۸ تا ۱۶'),
        const SizedBox(width: 8),
        field('جابه‌جایی شیفت', 'با محمد احمدی'),
        const SizedBox(width: 8),
        field('مرخصی در انتظار', '۲ درخواست'),
      ],
    ),
    section('فیش حقوقی دی‌ماه', 'سارا رضایی'),
    card(
      Column(
        children: [
          kv('حقوق ثابت', '۱۸٬۰۰۰٬۰۰۰'),
          kv('پورسانت ۵٪ از ۶۲٫۴ میلیون فروش', '+۳٬۱۲۰٬۰۰۰'),
          kv('اضافه‌کاری ۹ ساعت', '+۹۰۰٬۰۰۰'),
          kv('کسورات (مرخصی بدون حقوق)', '−۶۰۰٬۰۰۰'),
          const Divider(height: 10, color: Color(0xFFE0E0D4)),
          kv('خالص پرداختی', '۲۱٬۴۲۰٬۰۰۰ تومان', total: true),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 11),
                  decoration: BoxDecoration(
                    color: black,
                    borderRadius: BorderRadius.circular(15),
                  ),
                  child: Text(
                    'دانلود فیش PDF',
                    textAlign: TextAlign.center,
                    style: v(12, lime, FontWeight.w700),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 11),
                  decoration: BoxDecoration(
                    color: const Color(0xFFEFF6DC),
                    borderRadius: BorderRadius.circular(15),
                  ),
                  child: Text(
                    'اشتراک‌گذاری',
                    textAlign: TextAlign.center,
                    style: v(12, const Color(0xFF5C7A1E), FontWeight.w700),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    ),
  ]);
}

void main() {
  testWidgets('stage4 concept capture', (tester) async {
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
          loader.addFont(
            Future.value(ByteData.sublistView(await File(path).readAsBytes())),
          );
        }
        await loader.load();
      }
    });

    Future<void> capture(Widget widget, String name) async {
      final key = GlobalKey();
      await tester.pumpWidget(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          home: RepaintBoundary(key: key, child: widget),
        ),
      );
      await tester.pump(const Duration(milliseconds: 400));
      await tester.runAsync(() async {
        final boundary =
            key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final image = await boundary.toImage(pixelRatio: 2);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        await File(
          'ui-preview/$name.png',
        ).writeAsBytes(bytes!.buffer.asUint8List());
        // ignore: avoid_print
        print('captured $name (${bytes.lengthInBytes} bytes)');
      });
    }

    await capture(const PersonnelConcept(), 'stage4-personnel-concept');
    await capture(
      const AttendancePayrollConcept(),
      'stage4-attendance-payroll-concept',
    );
  });
}
