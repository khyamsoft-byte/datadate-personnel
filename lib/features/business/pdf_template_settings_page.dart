import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:provider/provider.dart';

import '../../app/theme/app_palette.dart';
import '../../core/utils/fa_num.dart';
import '../../core/widgets/app_page.dart';
import 'business_models.dart';
import 'business_provider.dart';
import 'invoice_pdf.dart';
import 'settings_models.dart';
import 'widgets.dart';

/// تنظیمات قالب PDF فاکتور و پیش‌فاکتور: اندازه و جهت صفحه، حاشیه،
/// مقیاس فونت، رنگ تأکید، شمارهٔ صفحه و واترمارک. همهٔ مقادیر در
/// [InvoiceSettings] ذخیره و مستقیم در ساخت PDF استفاده می‌شوند.
class PdfTemplateSettingsPage extends StatefulWidget {
  const PdfTemplateSettingsPage({super.key});

  @override
  State<PdfTemplateSettingsPage> createState() =>
      _PdfTemplateSettingsPageState();
}

class _PdfTemplateSettingsPageState extends State<PdfTemplateSettingsPage> {
  final TextEditingController _watermark = TextEditingController();
  bool _watermarkInit = false;
  bool _busy = false;

  @override
  void dispose() {
    _watermark.dispose();
    super.dispose();
  }

  Future<void> _save(
    BusinessSuiteProvider provider,
    InvoiceSettings value,
  ) async {
    await provider.updateInvoiceSettings(value);
  }

  Future<void> _shareTemplateSpecimen(BusinessSuiteProvider provider) async {
    setState(() => _busy = true);
    try {
      // نمونهٔ قالب عمداً بدون مبلغ و مشتری واقعی است تا با فاکتور
      // صادرشده اشتباه گرفته نشود؛ روی آن «نمونه قالب» چاپ می‌شود.
      final specimen = Invoice(
        id: 'pdf-template-specimen',
        number: 'نمونه قالب',
        customerName: '—',
        customerId: '',
        items: const [],
        status: InvoiceStatus.draft,
        letterhead: provider.profile.defaultLetterhead,
        notes: 'این فایل فقط نمونهٔ قالب PDF است و سند مالی نیست.',
      );
      final bytes = await buildInvoicePdf(
        specimen,
        provider.profile,
        settings: provider.appSettings,
        customerBalance: 0,
      );
      await sharePdfBytes(
        'datadate-pdf-template.pdf',
        bytes,
        'نمونهٔ قالب PDF دیتادیت',
      );
    } catch (_) {
      if (mounted) {
        showBizSnack(
          context,
          'ساخت نمونهٔ PDF ممکن نشد؛ دوباره تلاش کنید.',
          error: true,
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final provider = context.watch<BusinessSuiteProvider>();
    final inv = provider.invoiceSettings;
    if (!_watermarkInit && provider.loaded) {
      _watermarkInit = true;
      _watermark.text = inv.pdfWatermarkText;
    }
    return PageScaffold(
      title: 'قالب PDF',
      subtitle: 'فاکتور و پیش‌فاکتور؛ پیش‌نمایش زنده',
      icon: HugeIcons.strokeRoundedPdf01,
      showBackButton: true,
      showGlobalSearch: false,
      child: !provider.loaded
          ? const SizedBox(height: 420, child: BizSkeletonList(count: 3))
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _preview(context, provider, inv),
                const SectionTitle('صفحه و چیدمان'),
                BizCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'اندازهٔ صفحه',
                        style: vazir(
                          13.5,
                          pal.textPrimary,
                          weight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final size in PdfPageSize.values)
                            BizChip(
                              label: size.label,
                              color: BizColors.limeDeep,
                              selected: inv.pdfPageSize == size,
                              onTap: () => _save(
                                provider,
                                inv.copyWith(pdfPageSize: size),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        inv.pdfPageSize.description,
                        style: vazir(12, pal.textSecondary),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'جهت صفحه',
                        style: vazir(
                          13.5,
                          pal.textPrimary,
                          weight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        children: [
                          for (final orientation in PdfOrientation.values)
                            BizChip(
                              label: orientation.label,
                              color: BizColors.limeDeep,
                              selected: inv.pdfOrientation == orientation,
                              onTap: () => _save(
                                provider,
                                inv.copyWith(pdfOrientation: orientation),
                              ),
                            ),
                        ],
                      ),
                      _slider(
                        context,
                        title: 'حاشیهٔ صفحه',
                        valueLabel:
                            '${FaNum.ofInt(inv.pdfMarginMm.round())} میلی‌متر',
                        value: inv.pdfMarginMm.toDouble(),
                        min: 6,
                        max: 24,
                        divisions: 18,
                        onChanged: (value) =>
                            _save(provider, inv.copyWith(pdfMarginMm: value)),
                      ),
                      _slider(
                        context,
                        title: 'اندازهٔ فونت متن',
                        valueLabel:
                            '${FaNum.ofInt((inv.pdfFontScale * 100).round())}٪',
                        value: inv.pdfFontScale.toDouble(),
                        min: 0.85,
                        max: 1.2,
                        divisions: 35,
                        onChanged: (value) =>
                            _save(provider, inv.copyWith(pdfFontScale: value)),
                      ),
                    ],
                  ),
                ),
                const SectionTitle('رنگ و نشانه‌ها'),
                BizCard(
                  child: Material(
                    type: MaterialType.transparency,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'رنگ تأکید قالب',
                          style: vazir(
                            13.5,
                            pal.textPrimary,
                            weight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 10,
                          runSpacing: 10,
                          children: [
                            for (final accent in PdfAccent.values)
                              InkWell(
                                onTap: () => _save(
                                  provider,
                                  inv.copyWith(pdfAccent: accent),
                                ),
                                borderRadius: BorderRadius.circular(99),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 9,
                                  ),
                                  decoration: BoxDecoration(
                                    color: pal.surface,
                                    borderRadius: BorderRadius.circular(99),
                                    border: Border.all(
                                      color: inv.pdfAccent == accent
                                          ? Color(accent.colorValue)
                                          : pal.border,
                                      width: inv.pdfAccent == accent ? 2 : 1,
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Container(
                                        width: 18,
                                        height: 18,
                                        decoration: BoxDecoration(
                                          color: Color(accent.colorValue),
                                          shape: BoxShape.circle,
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Text(
                                        accent.label,
                                        style: vazir(
                                          12.5,
                                          pal.textPrimary,
                                          weight: FontWeight.w700,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        SwitchListTile.adaptive(
                          contentPadding: EdgeInsets.zero,
                          title: Text(
                            'شمارهٔ صفحه در پایین PDF',
                            style: vazir(
                              13.5,
                              pal.textPrimary,
                              weight: FontWeight.w800,
                            ),
                          ),
                          subtitle: Text(
                            'نام کسب‌وکار و «صفحه X از Y» در فوتر چاپ می‌شود.',
                            style: vazir(12, pal.textSecondary),
                          ),
                          value: inv.pdfShowPageNumber,
                          activeThumbColor: BizColors.limeDeep,
                          onChanged: (value) => _save(
                            provider,
                            inv.copyWith(pdfShowPageNumber: value),
                          ),
                        ),
                        BizTextField(
                          controller: _watermark,
                          label: 'واترمارک وسط صفحه (اختیاری)',
                          hint: 'مثلاً: پرداخت شد',
                        ),
                        _slider(
                          context,
                          title: 'شفافیت واترمارک',
                          valueLabel:
                              '${FaNum.ofInt((inv.pdfWatermarkOpacity * 100).round())}٪',
                          value: inv.pdfWatermarkOpacity.toDouble(),
                          min: 0.03,
                          max: 0.2,
                          divisions: 17,
                          onChanged: (value) => _save(
                            provider,
                            inv.copyWith(pdfWatermarkOpacity: value),
                          ),
                        ),
                        BizButton(
                          label: 'ذخیره واترمارک',
                          icon: HugeIcons.strokeRoundedTick02,
                          expand: true,
                          onPressed: () async {
                            await _save(
                              provider,
                              inv.copyWith(
                                pdfWatermarkText: _watermark.text.trim(),
                              ),
                            );
                            if (context.mounted) {
                              showBizSnack(
                                context,
                                'واترمارک قالب PDF ذخیره شد.',
                              );
                            }
                          },
                        ),
                      ],
                    ),
                  ),
                ),
                const SectionTitle('سربرگ و چاپ'),
                BizCard(
                  glass: true,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'سربرگ فعلی: ${provider.profile.defaultLetterhead.label} • '
                        'قالب چاپ: ${inv.printTemplate.label}',
                        style: vazir(
                          13,
                          pal.textPrimary,
                          weight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'لوگو، مهر، امضا و سربرگ پیش‌فرض در پروفایل کسب‌وکار تنظیم می‌شود؛ '
                        'سوییچ‌های چاپ هم در تنظیمات فاکتور است.',
                        style: vazir(12.5, pal.textSecondary, height: 1.8),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: BizButton(
                              label: 'پروفایل و سربرگ',
                              icon: HugeIcons.strokeRoundedInvoice01,
                              expand: true,
                              onPressed: () =>
                                  context.push('/business-profile'),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: BizButton(
                              label: _busy
                                  ? 'در حال ساخت…'
                                  : 'خروجی نمونهٔ قالب',
                              icon: HugeIcons.strokeRoundedPdf01,
                              dark: true,
                              expand: true,
                              onPressed: _busy
                                  ? null
                                  : () => _shareTemplateSpecimen(provider),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
    );
  }

  Widget _preview(
    BuildContext context,
    BusinessSuiteProvider provider,
    InvoiceSettings inv,
  ) {
    final pal = context.pal;
    final accent = Color(inv.pdfAccent.colorValue);
    final landscape = inv.pdfOrientation == PdfOrientation.landscape;
    return BlackGlassContainer(
      radius: 26,
      padding: const EdgeInsets.all(18),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('پیش‌نمایش قالب', style: lalezar(21, Colors.white)),
                const SizedBox(height: 6),
                Text(
                  '${inv.pdfPageSize.label} ${inv.pdfOrientation.label} • '
                  'حاشیه ${FaNum.ofInt(inv.pdfMarginMm.round())} میلی‌متر • '
                  'فونت ${FaNum.ofInt((inv.pdfFontScale * 100).round())}٪',
                  style: vazir(
                    12.5,
                    Colors.white.withValues(alpha: .75),
                    height: 1.8,
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    BizChip(
                      label: inv.pdfAccent.label,
                      color: BizColors.limeDeep,
                      selected: true,
                    ),
                    BizChip(
                      label: inv.pdfShowPageNumber
                          ? 'شماره صفحه روشن'
                          : 'بدون شماره صفحه',
                      color: BizColors.limeDeep,
                      selected: inv.pdfShowPageNumber,
                    ),
                    if (inv.pdfWatermarkText.trim().isNotEmpty)
                      BizChip(
                        label: 'واترمارک: ${inv.pdfWatermarkText.trim()}',
                        color: BizColors.limeDeep,
                        selected: true,
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 14),
          AnimatedContainer(
            duration: const Duration(milliseconds: 350),
            curve: Curves.easeOutCubic,
            width: landscape ? 132 : 96,
            height: landscape ? 96 : 132,
            padding: EdgeInsets.all(inv.pdfMarginMm.toDouble() * 0.7),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              boxShadow: [
                BoxShadow(
                  color: accent.withValues(alpha: .35),
                  blurRadius: 22,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Stack(
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Container(
                      height: 18,
                      decoration: BoxDecoration(
                        color: BizColors.black,
                        borderRadius: BorderRadius.circular(5),
                        border: Border(
                          bottom: BorderSide(color: accent, width: 3),
                        ),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        provider.profile.name.isEmpty
                            ? 'دیتادیت'
                            : provider.profile.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: vazir(9, Colors.white, weight: FontWeight.w800),
                      ),
                    ),
                    const SizedBox(height: 8),
                    for (var i = 0; i < 4; i++)
                      Container(
                        height: 5,
                        margin: const EdgeInsets.only(bottom: 6),
                        decoration: BoxDecoration(
                          color: i == 0
                              ? accent.withValues(alpha: .75)
                              : pal.border,
                          borderRadius: BorderRadius.circular(99),
                        ),
                      ),
                    const Spacer(),
                    if (inv.pdfShowPageNumber)
                      Text(
                        'صفحه ۱ از ۱',
                        textAlign: TextAlign.center,
                        style: vazir(8, pal.textMuted),
                      ),
                  ],
                ),
                if (inv.pdfWatermarkText.trim().isNotEmpty)
                  Center(
                    child: Transform.rotate(
                      angle: -0.55,
                      child: Opacity(
                        opacity: inv.pdfWatermarkOpacity.toDouble() + .12,
                        child: Text(
                          inv.pdfWatermarkText.trim(),
                          maxLines: 1,
                          style: lalezar(20, accent),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _slider(
    BuildContext context, {
    required String title,
    required String valueLabel,
    required double value,
    required double min,
    required double max,
    required int divisions,
    required ValueChanged<double> onChanged,
  }) {
    final pal = context.pal;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: Text(
                title,
                style: vazir(13.5, pal.textPrimary, weight: FontWeight.w800),
              ),
            ),
            Text(valueLabel, style: vazir(12, pal.textSecondary)),
          ],
        ),
        Slider(
          value: value.clamp(min, max),
          min: min,
          max: max,
          divisions: divisions,
          activeColor: BizColors.limeDeep,
          onChanged: onChanged,
        ),
      ],
    );
  }
}
