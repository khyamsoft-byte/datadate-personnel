import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:provider/provider.dart';

import '../../app/theme/app_palette.dart';
import '../../core/utils/fa_num.dart';
import '../../core/utils/formatters.dart';
import 'business_models.dart';
import 'business_provider.dart';
import 'distortion_wave.dart';
import 'invoice_letterhead.dart';
import 'invoice_pdf.dart';
import 'widgets.dart';

/// پیش‌نمایش و چاپ/اشتراک فاکتور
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
              InvoicePreview(
                invoice: fresh,
                profile: provider.profile,
              ),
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
                        customerBalance:
                            provider.customerBalanceForInvoice(fresh),
                        itemBarcodes:
                            provider.itemBarcodesFor(fresh),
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
                        customerBalance:
                            provider.customerBalanceForInvoice(fresh),
                        itemBarcodes:
                            provider.itemBarcodesFor(fresh),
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

/// اسنک‌بار شیشه‌ای بعد از صدور فاکتور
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
      if (status == AnimationStatus.completed) {
        widget.onComplete();
      }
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
                    filter: ImageFilter.blur(
                      sigmaX: 14,
                      sigmaY: 14,
                    ),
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
                          Positioned.fill(
                            child: AnimatedBuilder(
                              animation: _fill,
                              builder: (_, _) => FractionallySizedBox(
                                key: const ValueKey(
                                  'invoice-issued-fill',
                                ),
                                alignment: Alignment.centerRight,
                                widthFactor:
                                    _fill.value.clamp(0.0, 1.0),
                                child: Container(
                                  color: const Color(0xFF4CAF7D)
                                      .withValues(alpha: .55),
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
                                  icon: HugeIcons
                                      .strokeRoundedCheckmarkCircle02,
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
                                          Colors.white.withValues(
                                            alpha: .85,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const HugeIcon(
                                  icon: HugeIcons
                                      .strokeRoundedPrinter,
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

/// پیش‌نمایش موجی فاکتور صادرشده
Future<void> showInvoiceWavePreview(
  BuildContext context, {
  required Invoice invoice,
  required GlobalKey sourceKey,
  Offset? sourceOffset,
  Uint8List? backgroundBytes,
}) async {
  final provider = context.read<BusinessSuiteProvider>();
  final fresh = provider.invoiceById(invoice.id) ?? invoice;

  await showGeneralDialog<void>(
    context: context,
    useRootNavigator: true,
    barrierDismissible: false,
    barrierLabel: 'نمایش فاکتور',
    barrierColor: Colors.transparent,
    transitionDuration: Duration.zero,
    transitionBuilder: (_, animation, _, child) =>
        FadeTransition(
          opacity: animation,
          child: child,
        ),
    pageBuilder: (ctx, _, _) => _InvoiceWavePreview(
      invoice: fresh,
      provider: provider,
      sourceKey: sourceKey,
      sourceOffset: sourceOffset,
      backgroundBytes: backgroundBytes,
    ),
  );
}

class _InvoiceWavePreview extends StatefulWidget {
  const _InvoiceWavePreview({
    required this.invoice,
    required this.provider,
    required this.sourceKey,
    this.sourceOffset,
    this.backgroundBytes,
  });

  final Invoice invoice;
  final BusinessSuiteProvider provider;
  final GlobalKey sourceKey;
  final Offset? sourceOffset;
  final Uint8List? backgroundBytes;

  @override
  State<_InvoiceWavePreview> createState() =>
      _InvoiceWavePreviewState();
}

class _InvoiceWavePreviewState
    extends State<_InvoiceWavePreview> {
  final _controller = DistortionWaveController();
  bool _revealed = false;

  @override
  void initState() {
    super.initState();

    Future<void>.delayed(
      const Duration(milliseconds: 450),
      () {
        if (!mounted) return;
        setState(() => _revealed = true);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final invoice = widget.invoice;
    final provider = widget.provider;

    return Material(
      color: Colors.transparent,
      child: DistortionWave(
        key: const ValueKey('invoice-distortion-wave'),
        revealed: _revealed,
        controller: _controller,
        source: widget.sourceKey,
        sourceOffset: widget.sourceOffset,
        type: DistortionWaveType.vertical,
        palette: DistortionWavePalette.colorful,
        cornerRadius: 0,
        waveStyle: const DistortionWaveStyle(
          anticipation: 0.12,
          travel: 1.65,
          amplitude: 0.045,
          lensWidth: 0.30,
          aberration: 0.014,
          blur: 2.5,
          rimWidth: 0.018,
          particleCount: 42,
        ),
        overlay: Positioned(
          top: 10,
          left: 10,
          child: IconButton(
            key: const ValueKey('invoice-wave-close'),
            tooltip: 'بستن',
            onPressed: () => Navigator.of(context).pop(),
            style: IconButton.styleFrom(
              backgroundColor: BizColors.blackGlass,
              foregroundColor: Colors.white,
            ),
            icon: const HugeIcon(
              icon: HugeIcons.strokeRoundedCancel01,
              size: 18,
              color: Colors.white,
            ),
          ),
        ),
        child: widget.backgroundBytes != null
            ? Image.memory(
                widget.backgroundBytes!,
                fit: BoxFit.cover,
                alignment: Alignment.topCenter,
                gaplessPlayback: true,
              )
            : Container(
                color: BizColors.black,
                alignment: Alignment.center,
                padding: const EdgeInsets.all(28),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'فاکتور ${FaNum.convert(invoice.number)}',
                      style: lalezar(26, Colors.white),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      invoice.customerName.isEmpty
                          ? 'فروش نقدی'
                          : invoice.customerName,
                      style: vazir(
                        14,
                        Colors.white.withValues(alpha: .75),
                      ),
                    ),
                    const SizedBox(height: 18),
                    Text(
                      Fmt.money(invoice.grandTotal),
                      style: lalezar(30, BizColors.lime),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'قابل پرداخت',
                      style: vazir(
                        12,
                        Colors.white.withValues(alpha: .6),
                      ),
                    ),
                  ],
                ),
              ),
        revealedContent: Container(
          color: pal.background,
          padding: const EdgeInsets.fromLTRB(16, 24, 16, 24),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'فاکتور ${FaNum.convert(invoice.number)}',
                  style: lalezar(19, pal.textPrimary),
                ),
                const SizedBox(height: 12),
                InvoicePreview(
                  invoice: invoice,
                  profile: provider.profile,
                ),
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
                          invoice,
                          provider.profile,
                          settings: provider.appSettings,
                          customerBalance:
                              provider.customerBalanceForInvoice(
                            invoice,
                          ),
                          itemBarcodes:
                              provider.itemBarcodesFor(invoice),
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
                          invoice,
                          provider.profile,
                          settings: provider.appSettings,
                          customerBalance:
                              provider.customerBalanceForInvoice(
                            invoice,
                          ),
                          itemBarcodes:
                              provider.itemBarcodesFor(invoice),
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
}
