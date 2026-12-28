import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hugeicons/hugeicons.dart';

const black = Color(0xFF0E0E10);
const lime = Color(0xFFBFE35C);
const ink = Color(0xFF1C1C1E);
const muted = Color(0xFF76767E);
TextStyle v(double s, Color c, [FontWeight w = FontWeight.w400]) =>
    TextStyle(fontFamily: 'Vazirmatn', fontSize: s, color: c, fontWeight: w, height: 1.5);
TextStyle l(double s, Color c) => TextStyle(fontFamily: 'Lalezar', fontSize: s, color: c, height: 1.25);

Widget sphere(double size, Color lit, Color shade) => Container(
      width: size, height: size,
      decoration: BoxDecoration(shape: BoxShape.circle,
        gradient: RadialGradient(center: const Alignment(-.45, -.5), radius: .95, colors: [lit, shade])),
    );

Widget concept() => Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: black,
        body: Stack(children: [
          // studio backdrop
          Container(decoration: const BoxDecoration(gradient: LinearGradient(
            begin: Alignment.topCenter, end: Alignment.bottomCenter,
            colors: [Color(0xFF1A1D16), Color(0xFF0E0E10)]))),
          Positioned(top: -60, left: -40, child: Container(width: 300, height: 300,
            decoration: BoxDecoration(shape: BoxShape.circle,
              gradient: RadialGradient(colors: [lime.withValues(alpha: .28), lime.withValues(alpha: 0)])))),
          // pile of 3D spheres bottom
          Positioned(bottom: 60, right: -30, child: sphere(150, const Color(0xFF3A3A40), const Color(0xFF17171B))),
          Positioned(bottom: 40, left: -40, child: sphere(170, const Color(0xFF2E2E35), const Color(0xFF121215))),
          Positioned(bottom: 450, left: 120, child: sphere(120, const Color(0xFFD8F28A), const Color(0xFF7FA83A))),
          Positioned(bottom: 110, right: 70, child: sphere(95, const Color(0xFF4A4A52), const Color(0xFF1B1B1F))),
          Positioned(bottom: 520, right: 60, child: sphere(64, const Color(0xFFBFE35C), const Color(0xFF6E9430))),
          Positioned(bottom: 540, left: 20, child: sphere(58, const Color(0xFF55555F), const Color(0xFF202025))),
          // top bar
          Positioned(top: 18, right: 16, left: 16, child: Row(children: [
            Container(width: 42, height: 42, alignment: Alignment.center,
              decoration: BoxDecoration(color: Colors.white.withValues(alpha: .1), shape: BoxShape.circle,
                border: Border.all(color: Colors.white.withValues(alpha: .25))),
              child: HugeIcon(icon: HugeIcons.strokeRoundedArrowRight01, size: 18, color: Colors.white)),
            const Spacer(),
            Container(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              decoration: BoxDecoration(color: Colors.white.withValues(alpha: .1), borderRadius: BorderRadius.circular(999),
                border: Border.all(color: Colors.white.withValues(alpha: .25))),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                HugeIcon(icon: HugeIcons.strokeRoundedSparkles, size: 14, color: lime),
                const SizedBox(width: 5),
                Text('فاکتور صوتی', style: v(11.5, Colors.white, FontWeight.w700)),
              ])),
          ])),
          // caption
          Positioned(top: 84, right: 24, left: 24, child: Column(children: [
            Text('فاکتور جدید', style: l(34, Colors.white), textAlign: TextAlign.center),
            const SizedBox(height: 4),
            Text('دستی یا با صدا و هوش مصنوعی', style: v(12.5, Colors.white.withValues(alpha: .75)), textAlign: TextAlign.center),
          ])),
          Positioned(top: 176, right: 70, left: 70, child: Container(
            padding: const EdgeInsets.all(5),
            decoration: BoxDecoration(color: Colors.white.withValues(alpha: .1), borderRadius: BorderRadius.circular(999),
              border: Border.all(color: Colors.white.withValues(alpha: .25))),
            child: Row(children: [
              Expanded(child: Container(padding: const EdgeInsets.symmetric(vertical: 9), alignment: Alignment.center,
                child: Text('دستی', style: v(13, Colors.white, FontWeight.w700)))),
              Expanded(child: Container(padding: const EdgeInsets.symmetric(vertical: 9), alignment: Alignment.center,
                decoration: BoxDecoration(color: lime, borderRadius: BorderRadius.circular(999)),
                child: Text('هوش مصنوعی', style: v(13, black, FontWeight.w800)))),
            ]))),
          Positioned(top: 236, right: 24, left: 24, child: Text('با صدات می‌درخشه', style: v(15, Colors.white.withValues(alpha: .9), FontWeight.w700), textAlign: TextAlign.center)),
          // recording pill with glow
          Positioned(bottom: 26, right: 22, left: 22, child: Container(
            height: 86,
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(999),
              color: Colors.white.withValues(alpha: .13),
              border: Border.all(color: Colors.white.withValues(alpha: .5), width: 1.2),
              boxShadow: [BoxShadow(color: const Color(0xFFF04BC8).withValues(alpha: .45), blurRadius: 36, offset: const Offset(0, 10))]),
            child: Stack(children: [
              Positioned(bottom: 0, right: 24, left: 24, child: Container(height: 22,
                decoration: BoxDecoration(borderRadius: BorderRadius.circular(999),
                  gradient: const LinearGradient(colors: [Color(0xFFFF8A2A), Color(0xFFF04BC8), Color(0xFF8F5BFF), Color(0xFF59A2E7)])),
              )),
              Positioned.fill(child: Container(decoration: BoxDecoration(borderRadius: BorderRadius.circular(999),
                color: Colors.black.withValues(alpha: .28)))),
              Padding(padding: const EdgeInsets.symmetric(horizontal: 14), child: Row(children: [
                HugeIcon(icon: HugeIcons.strokeRoundedMic01, size: 26, color: const Color(0xFFFF3B30)),
                const Spacer(),
                Text('۰۰:۱۲', style: v(30, Colors.white, FontWeight.w700)),
                const Spacer(),
                Container(width: 62, height: 62, alignment: Alignment.center,
                  decoration: BoxDecoration(shape: BoxShape.circle,
                    color: Colors.white.withValues(alpha: .16),
                    border: Border.all(color: Colors.white.withValues(alpha: .55))),
                  child: Container(width: 22, height: 22,
                    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(6)))),
              ])),
            ]),
          )),
          // bottom sheet: transcript + parsed invoice
          Positioned(bottom: 132, right: 14, left: 14, child: Container(
            padding: const EdgeInsets.fromLTRB(18, 12, 18, 20),
            decoration: BoxDecoration(color: const Color(0xFFF4F4F1),
              borderRadius: BorderRadius.circular(30),
              boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: .4), blurRadius: 30, offset: const Offset(0, -8))]),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Center(child: Container(width: 44, height: 5,
                decoration: BoxDecoration(color: const Color(0xFFD8D8DE), borderRadius: BorderRadius.circular(999)))),
              const SizedBox(height: 12),
              Row(children: [
                HugeIcon(icon: HugeIcons.strokeRoundedQuoteDown, size: 16, color: muted),
                const SizedBox(width: 6),
                Expanded(child: Text('«برای آقای رضایی دو تا شامپو ۱۸۰ تومن و یه کوتاهی مو ۲۶۰ تومن»',
                  style: v(12.5, ink, FontWeight.w600))),
              ]),
              const SizedBox(height: 12),
              Container(padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20)),
                child: Column(children: [
                  Row(children: [
                    Image.asset('assets/icons3d/invoice.webp', width: 40, height: 40),
                    const SizedBox(width: 8),
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('پیش‌نمایش فاکتور', style: v(13.5, ink, FontWeight.w800)),
                      Text('مشتری: آقای رضایی', style: v(11.5, muted)),
                    ])),
                    Container(padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                      decoration: BoxDecoration(color: lime.withValues(alpha: .35), borderRadius: BorderRadius.circular(999)),
                      child: Text('قابل ویرایش', style: v(10.5, ink, FontWeight.w700))),
                  ]),
                  const Divider(height: 20),
                  _line('شامپو × ۲', '۳۶۰٬۰۰۰ تومان'),
                  _line('کوتاهی مو × ۱', '۲۶۰٬۰۰۰ تومان'),
                  const Divider(height: 20),
                  Row(children: [
                    Expanded(child: Text('جمع قابل پرداخت', style: v(13, ink, FontWeight.w800))),
                    Text('۶۲۰٬۰۰۰ تومان', style: l(19, ink)),
                  ]),
                ])),
              const SizedBox(height: 14),
              Row(children: [
                Expanded(child: Container(padding: const EdgeInsets.symmetric(vertical: 13), alignment: Alignment.center,
                  decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: const Color(0xFFDDDDE2))),
                  child: Text('ویرایش دستی', style: v(13.5, ink, FontWeight.w700)))),
                const SizedBox(width: 10),
                Expanded(flex: 2, child: Container(padding: const EdgeInsets.symmetric(vertical: 13), alignment: Alignment.center,
                  decoration: BoxDecoration(color: const Color(0xFF141416), borderRadius: BorderRadius.circular(999)),
                  child: Text('ذخیره فاکتور', style: v(14, lime, FontWeight.w800)))),
              ]),
            ]),
          )),
        ]),
      ),
    );

Widget _line(String a, String b) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(children: [Expanded(child: Text(a, style: v(12.5, ink))), Text(b, style: v(12.5, ink, FontWeight.w700))]),
    );

void main() {
  testWidgets('capture stage9 ai voice invoice concept v3', (tester) async {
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
      await rootBundle.load('assets/icons3d/invoice.webp');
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
      await File('ui-preview/stage9-ai-voice-invoice-concept-v3.png').writeAsBytes(bytes!.buffer.asUint8List());
    });
  });
}
