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
const ink = Color(0xFF1C1C1E);
const muted = Color(0xFF76767E);
TextStyle v(double s, Color c, [FontWeight w = FontWeight.w400]) =>
    TextStyle(fontFamily: 'Vazirmatn', fontSize: s, color: c, fontWeight: w, height: 1.45);
TextStyle l(double s, Color c) => TextStyle(fontFamily: 'Lalezar', fontSize: s, color: c, height: 1.2);

Widget glassBox(Widget child, {EdgeInsets? padding}) => Container(
      padding: padding ?? const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: .82),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: Colors.white),
        boxShadow: [BoxShadow(color: black.withValues(alpha: .06), blurRadius: 18, offset: const Offset(0, 8))],
      ),
      child: child,
    );

Widget concept() => Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: bg,
        body: Stack(children: [
          Positioned(top: -80, right: -50, child: Container(width: 260, height: 260, decoration: BoxDecoration(shape: BoxShape.circle, gradient: RadialGradient(colors: [lime.withValues(alpha: .5), lime.withValues(alpha: 0)])))),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                Container(width: 42, height: 42, alignment: Alignment.center, decoration: const BoxDecoration(color: black, shape: BoxShape.circle), child: HugeIcon(icon: HugeIcons.strokeRoundedMenu01, size: 18, color: lime)),
                const SizedBox(width: 10),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('فاکتور جدید', style: l(24, ink)),
                  Text('دستی یا با صدا و هوش مصنوعی', style: v(11, muted)),
                ])),
                Image.asset('assets/icons3d/ai.webp', width: 52, height: 52),
              ]),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(5),
                decoration: BoxDecoration(color: black, borderRadius: BorderRadius.circular(999)),
                child: Row(children: [
                  Expanded(child: Container(padding: const EdgeInsets.symmetric(vertical: 9), decoration: BoxDecoration(color: Colors.white.withValues(alpha: .12), borderRadius: BorderRadius.circular(999)), child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [HugeIcon(icon: HugeIcons.strokeRoundedEdit02, size: 16, color: Colors.white), const SizedBox(width: 6), Text('دستی', style: v(13, Colors.white, FontWeight.w700))]))),
                  Expanded(child: Container(padding: const EdgeInsets.symmetric(vertical: 9), decoration: BoxDecoration(color: lime, borderRadius: BorderRadius.circular(999)), child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [HugeIcon(icon: HugeIcons.strokeRoundedSparkles, size: 16, color: black), const SizedBox(width: 6), Text('هوش مصنوعی', style: v(13, black, FontWeight.w800))]))),
                ]),
              ),
              const SizedBox(height: 12),
              // Liquid glass recording pill
              Container(
                height: 104,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(52),
                  gradient: const LinearGradient(colors: [Color(0xFF232329), Color(0xFF0E0E10)]),
                  border: Border.all(color: Colors.white.withValues(alpha: .55), width: 1.2),
                  boxShadow: [BoxShadow(color: const Color(0xFFF04BC8).withValues(alpha: .35), blurRadius: 34, offset: const Offset(0, 14))],
                ),
                child: Stack(children: [
                  Positioned(left: 18, right: 18, bottom: 8, height: 42, child: Container(decoration: BoxDecoration(borderRadius: BorderRadius.circular(999), gradient: const LinearGradient(colors: [Color(0xFFFF8A2A), Color(0xFFF04BC8), Color(0xFFED4DED), Color(0xFF8F5BFF), Color(0xFF59A2E7)]), boxShadow: [BoxShadow(color: const Color(0xFFED4DED).withValues(alpha: .75), blurRadius: 24)]))),
                  Row(children: [
                    const SizedBox(width: 18),
                    // mic with red level fill
                    Container(width: 58, height: 58, alignment: Alignment.center, decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white.withValues(alpha: .14), border: Border.all(color: Colors.white.withValues(alpha: .5))), child: Stack(alignment: Alignment.center, children: [
                      HugeIcon(icon: HugeIcons.strokeRoundedMic01, size: 28, color: Colors.white),
                      ClipRect(child: Align(alignment: Alignment.bottomCenter, heightFactor: .62, child: HugeIcon(icon: HugeIcons.strokeRoundedMic01, size: 28, color: const Color(0xFFFF3B30)))),
                    ])),
                    Expanded(child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                      Text('۰۰:۱۲', style: v(30, Colors.white, FontWeight.w700)),
                      Text('در حال شنیدن…', style: v(10.5, Colors.white.withValues(alpha: .85))),
                    ])),
                    Container(width: 62, height: 62, alignment: Alignment.center, decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white.withValues(alpha: .16), border: Border.all(color: Colors.white.withValues(alpha: .65))), child: Container(width: 22, height: 22, decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(6)))),
                    const SizedBox(width: 14),
                  ]),
                ]),
              ),
              const SizedBox(height: 12),
              glassBox(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [HugeIcon(icon: HugeIcons.strokeRoundedText, size: 16, color: const Color(0xFF7A9A2E)), const SizedBox(width: 6), Text('متن شنیده‌شده', style: v(12, muted, FontWeight.w700))]),
                const SizedBox(height: 4),
                Text('«برای آقای رضایی دو تا شامپو هرکدوم ۱۸۰ هزار و یک اصلاح مو ۲۵۰ هزار فاکتور بزن»', style: v(13.5, ink, FontWeight.w600)),
              ])),
              const SizedBox(height: 10),
              glassBox(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(child: Text('پیش‌نمایش فاکتور — قابل ویرایش', style: v(14, ink, FontWeight.w800))),
                  Container(padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3), decoration: BoxDecoration(color: lime.withValues(alpha: .45), borderRadius: BorderRadius.circular(999)), child: Text('آماده ذخیره', style: v(10.5, ink, FontWeight.w700))),
                ]),
                const SizedBox(height: 8),
                _line('مشتری', 'آقای رضایی'),
                _line('شامپو × ۲', '۳۶۰٬۰۰۰ تومان'),
                _line('اصلاح مو × ۱', '۲۵۰٬۰۰۰ تومان'),
                const Divider(height: 16),
                Row(children: [Expanded(child: Text('قابل پرداخت', style: v(13, muted, FontWeight.w700))), Text('۶۱۰٬۰۰۰ تومان', style: l(19, ink))]),
              ])),
              const SizedBox(height: 12),
              Row(children: [
                Expanded(child: Container(padding: const EdgeInsets.symmetric(vertical: 13), alignment: Alignment.center, decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(999), border: Border.all(color: const Color(0xFFE7E7DF))), child: Text('ویرایش دستی', style: v(13, ink, FontWeight.w700)))),
                const SizedBox(width: 10),
                Expanded(flex: 2, child: Container(padding: const EdgeInsets.symmetric(vertical: 13), alignment: Alignment.center, decoration: BoxDecoration(color: lime, borderRadius: BorderRadius.circular(999)), child: Text('ذخیره فاکتور', style: v(14, black, FontWeight.w800)))),
              ]),
              const SizedBox(height: 10),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                HugeIcon(icon: HugeIcons.strokeRoundedSettings01, size: 14, color: muted),
                const SizedBox(width: 5),
                Text('هوش مصنوعی از تنظیمات فعال می‌شود • کلید API خودت', style: v(10.5, muted)),
              ]),
            ]),
          ),
        ]),
      ),
    );

Widget _line(String a, String b) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(children: [Expanded(child: Text(a, style: v(12.5, ink))), Text(b, style: v(12.5, ink, FontWeight.w700))]),
    );

void main() {
  testWidgets('capture stage9 ai voice invoice concept', (tester) async {
    await tester.runAsync(() async {
      for (final entry in {
        'Vazirmatn': ['assets/fonts/Vazirmatn-Regular.ttf', 'assets/fonts/Vazirmatn-Bold.ttf'],
        'Lalezar': ['assets/fonts/Lalezar-Regular.ttf'],
      }.entries) {
        final loader = FontLoader(entry.key);
        for (final path in entry.value) {
          final bytes = await File(path).readAsBytes();
          loader.addFont(Future.value(ByteData.view(bytes.buffer)));
        }
        await loader.load();
      }
      await rootBundle.load('assets/icons3d/ai.webp');
    });
    tester.view.physicalSize = const Size(780, 1688);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final key = GlobalKey();
    await tester.pumpWidget(MaterialApp(debugShowCheckedModeBanner: false, home: RepaintBoundary(key: key, child: concept())));
    await tester.runAsync(() async { await Future<void>.delayed(const Duration(milliseconds: 500)); });
    await tester.pump(const Duration(milliseconds: 600));
    final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 2);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      await File('ui-preview/stage9-ai-voice-invoice-concept.png').writeAsBytes(bytes!.buffer.asUint8List());
    });
  });
}
