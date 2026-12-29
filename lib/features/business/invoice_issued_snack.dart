import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:provider/provider.dart';

import '../../app/theme/app_palette.dart';
import '../../core/utils/fa_num.dart';
import '../../core/utils/formatters.dart';
import 'business_models.dart';
import 'business_provider.dart';
import 'invoice_letterhead.dart';
import 'invoice_pdf.dart';
import 'widgets.dart';

/// پیش‌نمایش و چاپ/اشتراک فاکتور — فقط بعد از صدور فاکتور صدا زده می‌شود.
Future<void> showInvoicePreviewSheet(
  BuildContext context,
  Invoice invoice,
) async {
  final provider = context.read<BusinessSuiteProvider>();
  final fresh = provider.invoiceById(invoice.id) ?? invoice;
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useRootNavigator: true,
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'فاکتور ${FaNum.convert(fresh.number)}',
                style: lalezar(19, ctx.pal.textPrimary),
              ),
              const SizedBox(height: 12),
              InvoicePreview(invoice: fresh, profile: provider.profile),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: BizButton(
                      label: 'چاپ',
                      icon: HugeIcons.strokeRoundedPrinter,
                      dark: true,
                      expand: true,
                      onPressed: () => printInvoicePdf(
                        fresh,
                        provider.profile,
                        settings: provider.appSettings,
                        customerBalance: provider.customerBalanceForInvoice(
                          fresh,
                        ),
                        itemBarcodes: provider.itemBarcodesFor(fresh),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: BizButton(
                      label: 'اشتراک PDF',
                      icon: HugeIcons.strokeRoundedShare08,
                      expand: true,
                      onPressed: () => shareInvoicePdf(
                        fresh,
                        provider.profile,
                        settings: provider.appSettings,
                        customerBalance: provider.customerBalanceForInvoice(
                          fresh,
                        ),
                        itemBarcodes: provider.itemBarcodesFor(fresh),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// موج اعوجاجی رنگی (اقتباس فلاتری Distortion Waves): از دکمهٔ صدور باز
/// می‌شود، روی کانتینر موج می‌اندازد و کاربر را به نمایش فاکتور می‌برد.
Future<void> playInvoiceDistortionWave(
  BuildContext context, {
  required Offset source,
}) async {
  if (MediaQuery.disableAnimationsOf(context)) return;
  final overlay = Overlay.of(context, rootOverlay: true);
  final done = Completer<void>();
  late final OverlayEntry entry;
  entry = OverlayEntry(
    builder: (_) => _DistortionWave(
      source: source,
      onDone: () {
        entry.remove();
        if (!done.isCompleted) done.complete();
      },
    ),
  );
  overlay.insert(entry);
  await done.future;
}

class _DistortionWave extends StatefulWidget {
  const _DistortionWave({required this.source, required this.onDone});
  final Offset source;
  final VoidCallback onDone;
  @override
  State<_DistortionWave> createState() => _DistortionWaveState();
}

class _DistortionWaveState extends State<_DistortionWave>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 980),
  );
  @override
  void initState() {
    super.initState();
    _c.addStatusListener((st) {
      if (st == AnimationStatus.completed) widget.onDone();
    });
    _c.forward();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Positioned.fill(
    child: IgnorePointer(
      child: RepaintBoundary(
        child: AnimatedBuilder(
          animation: _c,
          builder: (_, _) => CustomPaint(
            key: const ValueKey('invoice-distortion-wave'),
            painter: _WavePainter(widget.source, _c.value),
          ),
        ),
      ),
    ),
  );
}

class _WavePainter extends CustomPainter {
  _WavePainter(this.source, this.t);
  final Offset source;
  final double t;
  static const _colors = [
    Color(0xFFBFE35C),
    Color(0xFFFF8A2A),
    Color(0xFFF04BC8),
    Color(0xFF8F5BFF),
    Color(0xFF59A2E7),
  ];
  @override
  void paint(Canvas canvas, Size size) {
    final eased = t * t * (3 - 2 * t); // smoothstep: موج آرام باز می‌شود
    final corners = [
      Offset.zero,
      Offset(size.width, 0),
      Offset(0, size.height),
      Offset(size.width, size.height),
    ];
    final maxR = corners.map((c) => (c - source).distance).reduce(math.max);
    final radius = eased * maxR;
    final fade = math.sin(math.pi * t.clamp(0.0, 1.0));
    // هالهٔ داخلی لنز
    canvas.drawCircle(
      source,
      radius,
      Paint()
        ..shader = RadialGradient(
          colors: [
            BizColors.lime.withValues(alpha: .10 * fade),
            Colors.transparent,
          ],
          stops: const [.72, 1],
        ).createShader(Rect.fromCircle(center: source, radius: radius)),
    );
    // حلقه‌های موج‌دار رنگی با انحراف رنگی و بلور لبه
    for (var i = 0; i < _colors.length; i++) {
      final r = radius + (i - 2) * 13 * fade;
      if (r <= 0) continue;
      final path = Path();
      for (var a = 0; a <= 72; a++) {
        final th = a / 72 * 2 * math.pi;
        final wobble =
            math.sin(th * 7 + t * 9 + i) * 10 * fade +
            math.sin(th * 13 - t * 7) * 5 * fade;
        final pt = source + Offset(math.cos(th), math.sin(th)) * (r + wobble);
        if (a == 0) {
          path.moveTo(pt.dx, pt.dy);
        } else {
          path.lineTo(pt.dx, pt.dy);
        }
      }
      path.close();
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = (i == 0 ? 34 : 20) * fade + 2
          ..color = _colors[i].withValues(alpha: (i == 0 ? 0.5 : 0.4) * fade)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 9),
      );
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.2
          ..color = _colors[i].withValues(alpha: .75 * fade),
      );
    }
    // ذرات روی موج
    final rnd = math.Random(42);
    for (var i = 0; i < 70; i++) {
      final th = rnd.nextDouble() * 2 * math.pi;
      final rr = radius + (rnd.nextDouble() - .5) * 90 * fade;
      final pt = source + Offset(math.cos(th), math.sin(th)) * rr;
      canvas.drawCircle(
        pt,
        1 + rnd.nextDouble() * 2.6,
        Paint()
          ..color = _colors[i % _colors.length].withValues(
            alpha: .8 * fade * (1 - t * .5),
          ),
      );
    }
    // برق منبع
    canvas.drawCircle(
      source,
      30 * (1 - t) + 6,
      Paint()
        ..color = Colors.white.withValues(alpha: .5 * (1 - t))
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12),
    );
  }

  @override
  bool shouldRepaint(_WavePainter old) => old.t != t || old.source != source;
}

/// اسنک‌بار لیکوئید گلس بعد از صدور فاکتور: نوار سبز در حال پرشدن؛
/// کامل که شد خودکار پیش‌نمایش/چاپ باز می‌شود، لمس = رفتن فوری،
/// سوایپ به طرفین = بستن و ماندن در صفحه فاکتورها.
void showInvoiceIssuedSnack(
  BuildContext context, {
  required Invoice invoice,
  Duration duration = const Duration(seconds: 4),
}) {
  final overlay = Overlay.of(context, rootOverlay: true);
  final navigator = Navigator.of(context, rootNavigator: true);
  late final OverlayEntry entry;
  var removed = false;
  void remove() {
    if (removed) return;
    removed = true;
    entry.remove();
  }

  void openPreview() {
    remove();
    showInvoicePreviewSheet(navigator.context, invoice);
  }

  entry = OverlayEntry(
    builder: (_) => _IssuedSnack(
      invoice: invoice,
      duration: duration,
      onTap: openPreview,
      onComplete: openPreview,
      onDismissed: remove,
    ),
  );
  overlay.insert(entry);
}

class _IssuedSnack extends StatefulWidget {
  const _IssuedSnack({
    required this.invoice,
    required this.duration,
    required this.onTap,
    required this.onComplete,
    required this.onDismissed,
  });

  final Invoice invoice;
  final Duration duration;
  final VoidCallback onTap;
  final VoidCallback onComplete;
  final VoidCallback onDismissed;

  @override
  State<_IssuedSnack> createState() => _IssuedSnackState();
}

class _IssuedSnackState extends State<_IssuedSnack>
    with SingleTickerProviderStateMixin {
  late final AnimationController _fill = AnimationController(
    vsync: this,
    duration: widget.duration,
  );

  @override
  void initState() {
    super.initState();
    _fill.addStatusListener((status) {
      if (status == AnimationStatus.completed) widget.onComplete();
    });
    _fill.forward();
  }

  @override
  void dispose() {
    _fill.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    return Positioned(
      left: 16,
      right: 16,
      bottom: bottom + 92,
      child: Material(
        type: MaterialType.transparency,
        child: Directionality(
          textDirection: TextDirection.rtl,
          child: Dismissible(
            key: const ValueKey('invoice-issued-snack-dismiss'),
            direction: DismissDirection.horizontal,
            onDismissed: (_) => widget.onDismissed(),
            child: Semantics(
              button: true,
              label: 'فاکتور صادر شد؛ برای پیش‌نمایش و چاپ لمس کنید',
              child: GestureDetector(
                key: const ValueKey('invoice-issued-snack'),
                onTap: widget.onTap,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(22),
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
                    child: Container(
                      decoration: BoxDecoration(
                        color: BizColors.black.withValues(alpha: .72),
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: .35),
                          width: 1.2,
                        ),
                      ),
                      child: Stack(
                        children: [
                          // پرشدن سبز تایمر، از راست به چپ (RTL).
                          Positioned.fill(
                            child: AnimatedBuilder(
                              animation: _fill,
                              builder: (_, _) => FractionallySizedBox(
                                key: const ValueKey('invoice-issued-fill'),
                                alignment: Alignment.centerRight,
                                widthFactor: _fill.value.clamp(0.0, 1.0),
                                child: Container(
                                  color: const Color(
                                    0xFF4CAF7D,
                                  ).withValues(alpha: .55),
                                ),
                              ),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 14,
                            ),
                            child: Row(
                              children: [
                                const HugeIcon(
                                  icon:
                                      HugeIcons.strokeRoundedCheckmarkCircle02,
                                  color: BizColors.lime,
                                  size: 24,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        'فاکتور ${FaNum.convert(widget.invoice.number)} صادر شد',
                                        style: vazir(
                                          14,
                                          Colors.white,
                                          weight: FontWeight.w900,
                                        ),
                                      ),
                                      Text(
                                        '${Fmt.money(widget.invoice.grandTotal)} · برای پیش‌نمایش و چاپ لمس کنید',
                                        style: vazir(
                                          12,
                                          Colors.white.withValues(alpha: .85),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const HugeIcon(
                                  icon: HugeIcons.strokeRoundedPrinter,
                                  color: Colors.white,
                                  size: 20,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
