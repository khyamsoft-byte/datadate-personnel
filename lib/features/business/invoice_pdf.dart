import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/utils/fa_num.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/jalali.dart';
import 'business_models.dart';
import 'settings_models.dart';
import 'widgets.dart' show bizImageBytes;

const _black = PdfColor.fromInt(0xFF141416);
const _lime = PdfColor.fromInt(0xFFBFE35C);
const _ink = PdfColor.fromInt(0xFF1C1C1E);
const _grey = PdfColor.fromInt(0xFF6B7280);

Future<pw.Font> _font(String asset) async {
  final data = await rootBundle.load(asset);
  return pw.Font.ttf(data);
}

pw.MemoryImage? _image(String? source) {
  final bytes = bizImageBytes(source);
  return bytes == null ? null : pw.MemoryImage(bytes);
}

/// کد قابل چاپ بارکد ردیف: بارکد انبار اگر باشد، وگرنه کد ساخته‌شده از
/// شناسهٔ ردیف (فقط نویسه‌های ASCII تا بارکد Code128 ساخته شود).
String _barcodeData(InvoiceItem item, Map<String, String> itemBarcodes) {
  String sanitize(String raw) =>
      raw.replaceAll(RegExp(r'[^A-Za-z0-9\-._]'), '');
  final fromInventory = item.inventoryItemId == null
      ? ''
      : sanitize(itemBarcodes[item.inventoryItemId] ?? '');
  if (fromInventory.isNotEmpty) return fromInventory;
  final fromId = sanitize(item.id);
  if (fromId.length >= 4) return fromId;
  return 'ITM${item.name.hashCode.abs() % 100000000}';
}

/// ساخت PDF فاکتور با سربرگ انتخابی، لوگو، مهر، امضا و QR.
/// [settings] تنظیمات مرحلهٔ ۶ است: سوییچ‌های چاپ، قالب چاپ
/// (سیاه‌وسفید/رنگی برند/انگلیسی LTR میلادی)، متن‌های سفارشی و
/// ارقام/واحد پول عمومی. [customerBalance] ماندهٔ کل حساب مشتری و
/// [itemBarcodes] بارکد انبار هر ردیف (کلید: شناسهٔ کالای انبار) است.
Future<Uint8List> buildInvoicePdf(
  Invoice invoice,
  BusinessProfile profile, {
  AppSettings settings = const AppSettings(),
  num? customerBalance,
  Map<String, String> itemBarcodes = const {},
}) async {
  final vazir = await _font('assets/fonts/Vazirmatn-Regular.ttf');
  pw.Font lalezar;
  try {
    lalezar = await _font('assets/fonts/Lalezar-Regular.ttf');
  } catch (_) {
    lalezar = vazir;
  }
  final inv = settings.invoice;
  final general = settings.general;
  final en = inv.printTemplate == InvoicePrintTemplate.englishLtr;
  final bw = inv.printTemplate == InvoicePrintTemplate.bwLowInk;
  final t = invoice.letterhead;
  final clean = t == LetterheadTemplate.clean;
  final classic = !en && !bw && t == LetterheadTemplate.classic;
  final compact = t == LetterheadTemplate.compact;
  final glassy = !en && !bw && t == LetterheadTemplate.modernGlass;
  const navy = PdfColor.fromInt(0xFF16324A);
  const cleanLine = PdfColor.fromInt(0xFFD7DEE6);
  final headerBg = (classic || bw || clean)
      ? PdfColors.white
      : (glassy ? const PdfColor.fromInt(0xFF1D2410) : _black);
  final headerFg = clean ? navy : ((classic || bw) ? _ink : PdfColors.white);
  final accent = bw
      ? const PdfColor.fromInt(0xFF9CA3AF)
      : (clean ? navy : PdfColor.fromInt(inv.pdfAccent.colorValue));
  final tableHeadBg = clean
      ? const PdfColor.fromInt(0xFFEEF3F8)
      : ((classic || bw) ? const PdfColor.fromInt(0xFFF3F4F6) : accent);
  final tableBorder = clean
      ? cleanLine
      : ((classic || bw)
            ? const PdfColor.fromInt(0xFF9CA3AF)
            : const PdfColor.fromInt(0xFFE5E7EB));
  final fs = (compact ? 9.0 : 10.5) * inv.pdfFontScale.toDouble();

  String l(String fa, String english) => en ? english : fa;

  /// ارقام طبق تنظیم عمومی (در قالب انگلیسی همیشه لاتین).
  String digits(String input) =>
      en ? FaNum.toLatin(input) : general.convertDigits(input);

  String money(num value, {bool withUnit = true}) {
    if (en) {
      final converted = (value * general.currency.factorFromToman).round();
      final raw = converted.abs().toString();
      final buffer = StringBuffer(converted < 0 ? '-' : '');
      for (var i = 0; i < raw.length; i++) {
        if (i > 0 && (raw.length - i) % 3 == 0) buffer.write(',');
        buffer.write(raw[i]);
      }
      final unit = general.currency == CurrencyUnit.rial ? 'Rial' : 'Toman';
      return withUnit ? '$buffer $unit' : '$buffer';
    }
    final text = general.formatMoney(value, withUnit: withUnit);
    // محصور کردن بخش عددی در نشانگر LTR تا ترتیب ارقام حفظ شود.
    final split = text.lastIndexOf(' ');
    if (!withUnit || split < 0) return Fmt.ltr(text);
    return '${Fmt.ltr(text.substring(0, split))} ${text.substring(split + 1)}';
  }

  String percent(num value) {
    final trimmed = value == value.roundToDouble()
        ? '${value.round()}'
        : '$value';
    return en ? '$trimmed%' : '${Fmt.ltr(digits(trimmed))}٪';
  }

  String dateText(DateTime date) {
    if (en) {
      return '${date.year}/${date.month.toString().padLeft(2, '0')}/'
          '${date.day.toString().padLeft(2, '0')}';
    }
    return digits(FaNum.toLatin(JalaliDate.fromDateTime(date).numeric));
  }

  pw.TextStyle st(
    double size, {
    PdfColor color = _ink,
    bool bold = false,
    bool display = false,
  }) => pw.TextStyle(
    font: display && !en ? lalezar : vazir,
    fontSize: size,
    color: color,
    fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
  );

  final logo = _image(profile.logoDataUrl);
  final stamp = inv.showStamp ? _image(profile.stampDataUrl) : null;
  final signature = inv.showSellerSignature
      ? _image(profile.signatureDataUrl)
      : null;
  final sellerAddress = inv.sellerAddress.trim().isNotEmpty
      ? inv.sellerAddress.trim()
      : profile.address;
  final headerTitle = inv.headerTitle.trim().isNotEmpty
      ? inv.headerTitle.trim()
      : l('فاکتور فروش', 'Sales Invoice');
  final balance = customerBalance ?? invoice.remaining;

  pw.Widget cell(
    String text, {
    bool head = false,
    bool bold = false,
    pw.TextAlign align = pw.TextAlign.center,
  }) => pw.Padding(
    padding: pw.EdgeInsets.symmetric(
      horizontal: clean ? 7 : 4,
      vertical: compact ? 3 : (clean ? 7 : 5),
    ),
    child: pw.Text(
      text,
      textAlign: align,
      style: st(fs, color: head && clean ? navy : _ink, bold: head || bold),
    ),
  );

  pw.Widget nameCell(InvoiceItem item) {
    final children = <pw.Widget>[
      pw.Text(
        en || clean ? item.name : '${item.name} (${item.unit})',
        textAlign: clean ? pw.TextAlign.start : pw.TextAlign.center,
        style: st(fs),
      ),
    ];
    if (inv.showItemBarcode) {
      final code = _barcodeData(item, itemBarcodes);
      children.addAll([
        pw.SizedBox(height: 3),
        pw.Center(
          child: pw.BarcodeWidget(
            barcode: pw.Barcode.code128(),
            data: code,
            width: 92,
            height: 24,
            drawText: false,
          ),
        ),
        pw.Text(
          digits(code),
          textAlign: pw.TextAlign.center,
          style: st(fs - 2.5, color: _grey),
        ),
      ]);
    }
    return pw.Padding(
      padding: pw.EdgeInsets.symmetric(
        horizontal: 4,
        vertical: compact ? 3 : 5,
      ),
      child: pw.Column(
        crossAxisAlignment: clean
            ? pw.CrossAxisAlignment.start
            : pw.CrossAxisAlignment.center,
        children: children,
      ),
    );
  }

  pw.Widget totalRow(String label, num value, {bool grand = false}) =>
      pw.Padding(
        padding: const pw.EdgeInsets.symmetric(vertical: 2),
        child: pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text(label, style: st(grand ? 12 : fs, bold: grand)),
            pw.Text(money(value), style: st(grand ? 12.5 : fs, bold: true)),
          ],
        ),
      );

  // ستون‌های جدول طبق سوییچ‌های چاپ ساخته می‌شوند؛ قالب رسمی ساده
  // جدول روشن پنج‌ستونه دارد: ردیف، شرح، تعداد، فی و مبلغ.
  final unitLabel = en
      ? (general.currency == CurrencyUnit.rial ? 'Rial' : 'Toman')
      : general.currency.label;
  final headers = clean
      ? <String>[
          l('ردیف', '#'),
          l('شرح کالا / خدمات', 'Item / Service'),
          l('تعداد', 'Qty'),
          '${l('فی', 'Unit Price')} ($unitLabel)',
          '${l('مبلغ', 'Amount')} ($unitLabel)',
        ]
      : <String>[
          l('شرح کالا/خدمت', 'Item / Service'),
          l('تعداد', 'Qty'),
          l('قیمت واحد', 'Unit Price'),
          if (inv.showUnitCalculation) l('محاسبه واحد', 'Qty x Price'),
          if (inv.showDiscount) l('تخفیف٪', 'Discount %'),
          if (inv.showTaxBreakdown) l('مالیات٪', 'Tax %'),
          l('مبلغ کل', 'Total'),
        ];
  final flexes = clean
      ? <double>[0.7, 3.4, 1, 1.6, 1.6]
      : <double>[
          3.2,
          1,
          1.7,
          if (inv.showUnitCalculation) 2.1,
          if (inv.showDiscount) 1.1,
          if (inv.showTaxBreakdown) 1.1,
          1.9,
        ];

  List<pw.Widget> itemCells(InvoiceItem item, [int index = 0]) {
    final qtyText = digits(
      item.qty == item.qty.roundToDouble()
          ? '${item.qty.round()}'
          : '${item.qty}',
    );
    if (clean) {
      return [
        cell(digits('${index + 1}')),
        nameCell(item),
        cell(qtyText),
        cell(money(item.unitPrice, withUnit: false)),
        cell(money(item.total, withUnit: false), bold: true),
      ];
    }
    return [
      nameCell(item),
      cell(qtyText),
      cell(money(item.unitPrice, withUnit: false)),
      if (inv.showUnitCalculation)
        cell('$qtyText × ${money(item.unitPrice, withUnit: false)}'),
      if (inv.showDiscount) cell(percent(item.discountPercent)),
      if (inv.showTaxBreakdown) cell(percent(item.taxPercent)),
      cell(money(item.total, withUnit: false), bold: true),
    ];
  }

  pw.Widget cleanInfoBox(String title, List<String> lines) => pw.Container(
    padding: const pw.EdgeInsets.fromLTRB(12, 10, 12, 10),
    decoration: pw.BoxDecoration(
      color: PdfColors.white,
      borderRadius: pw.BorderRadius.circular(8),
      border: pw.Border.all(color: cleanLine, width: .8),
    ),
    child: pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text(title, style: st(fs + 1.5, color: navy, bold: true)),
        pw.SizedBox(height: 5),
        for (final line in lines)
          pw.Padding(
            padding: const pw.EdgeInsets.only(top: 2),
            child: pw.Text(line, style: st(fs)),
          ),
      ],
    ),
  );

  final doc = pw.Document(
    theme: pw.ThemeData.withFont(base: vazir, bold: vazir),
  );
  final baseFormat = switch (inv.pdfPageSize) {
    PdfPageSize.a4 => PdfPageFormat.a4,
    PdfPageSize.a5 => PdfPageFormat.a5,
    PdfPageSize.letter => PdfPageFormat.letter,
  };
  final pageFormat = inv.pdfOrientation == PdfOrientation.landscape
      ? baseFormat.landscape
      : baseFormat;
  final marginPt = inv.pdfMarginMm.toDouble() * PdfPageFormat.mm;
  doc.addPage(
    pw.MultiPage(
      pageTheme: pw.PageTheme(
        pageFormat: pageFormat,
        margin: pw.EdgeInsets.all(marginPt),
        buildBackground: inv.pdfWatermarkText.trim().isEmpty
            ? null
            : (context) => pw.Center(
                child: pw.Transform.rotate(
                  angle: -0.55,
                  child: pw.Opacity(
                    opacity: inv.pdfWatermarkOpacity.toDouble(),
                    child: pw.Text(
                      inv.pdfWatermarkText.trim(),
                      style: pw.TextStyle(
                        font: lalezar,
                        fontSize: 54,
                        color: accent,
                      ),
                    ),
                  ),
                ),
              ),
      ),
      footer: inv.pdfShowPageNumber
          ? (context) => pw.Padding(
              padding: const pw.EdgeInsets.only(top: 8),
              child: pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Text(profile.name, style: st(fs - 2, color: _grey)),
                  pw.Text(
                    en
                        ? 'Page ${context.pageNumber} of ${context.pagesCount}'
                        : 'صفحه ${digits('${context.pageNumber}')} از ${digits('${context.pagesCount}')}',
                    style: st(fs - 2, color: _grey),
                  ),
                ],
              ),
            )
          : null,
      build: (context) => [
        pw.Directionality(
          textDirection: en ? pw.TextDirection.ltr : pw.TextDirection.rtl,
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.stretch,
            children: [
              // سربرگ
              pw.Container(
                padding: pw.EdgeInsets.all(clean ? 0 : (compact ? 10 : 14)),
                decoration: pw.BoxDecoration(
                  color: headerBg,
                  border: clean
                      ? const pw.Border(
                          bottom: pw.BorderSide(color: navy, width: 2),
                        )
                      : (classic || bw)
                      ? pw.Border.all(color: _ink, width: 1.2)
                      : pw.Border(
                          bottom: pw.BorderSide(color: accent, width: 3),
                        ),
                ),
                child: clean
                    ? pw.Padding(
                        padding: const pw.EdgeInsets.only(bottom: 12),
                        child: pw.Row(
                          crossAxisAlignment: pw.CrossAxisAlignment.start,
                          children: [
                            pw.Expanded(
                              child: pw.Column(
                                crossAxisAlignment: pw.CrossAxisAlignment.start,
                                children: [
                                  pw.Text(
                                    headerTitle,
                                    style: st(21, color: navy, bold: true),
                                  ),
                                  pw.SizedBox(height: 4),
                                  pw.Text(
                                    '${l('شماره', 'Number')}: ${digits(invoice.number)} | '
                                    '${l('تاریخ', 'Date')}: ${dateText(invoice.issuedAt)}'
                                    '${inv.showSettlementDate && invoice.dueAt != null ? ' | ${l('سررسید', 'Due')}: ${dateText(invoice.dueAt!)}' : ''}',
                                    style: st(fs, color: _grey),
                                  ),
                                ],
                              ),
                            ),
                            if (logo != null)
                              pw.Image(logo, width: 52, height: 52),
                          ],
                        ),
                      )
                    : pw.Row(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          if (logo != null)
                            pw.Image(
                              logo,
                              width: compact ? 38 : 52,
                              height: compact ? 38 : 52,
                            ),
                          pw.SizedBox(width: 10),
                          pw.Expanded(
                            child: pw.Column(
                              crossAxisAlignment: pw.CrossAxisAlignment.start,
                              children: [
                                pw.Text(
                                  profile.name.isEmpty
                                      ? l('نام کسب‌وکار', 'Business Name')
                                      : profile.name,
                                  style: st(
                                    compact ? 16 : 20,
                                    color: headerFg,
                                    display: true,
                                  ),
                                ),
                                if (sellerAddress.isNotEmpty)
                                  pw.Text(
                                    sellerAddress,
                                    style: st(fs - 1, color: headerFg),
                                  ),
                                pw.Wrap(
                                  spacing: 10,
                                  children: [
                                    if (profile.phone.isNotEmpty)
                                      pw.Text(
                                        '${l('تلفن', 'Phone')}: ${digits(FaNum.toLatin(profile.phone))}',
                                        style: st(fs - 1, color: headerFg),
                                      ),
                                    if (profile.economicCode.isNotEmpty)
                                      pw.Text(
                                        '${l('کد اقتصادی', 'Economic Code')}: ${digits(profile.economicCode)}',
                                        style: st(fs - 1, color: headerFg),
                                      ),
                                    if (profile.nationalId.isNotEmpty)
                                      pw.Text(
                                        '${l('شناسه ملی', 'National ID')}: ${digits(profile.nationalId)}',
                                        style: st(fs - 1, color: headerFg),
                                      ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          pw.Column(
                            crossAxisAlignment: pw.CrossAxisAlignment.end,
                            children: [
                              pw.Text(
                                headerTitle,
                                style: st(
                                  compact ? 14 : 17,
                                  color: headerFg,
                                  display: true,
                                ),
                              ),
                              pw.Text(
                                '${l('شماره', 'Number')}: ${digits(invoice.number)}',
                                style: st(fs, color: headerFg),
                              ),
                              pw.Text(
                                '${l('تاریخ', 'Date')}: ${dateText(invoice.issuedAt)}',
                                style: st(fs, color: headerFg),
                              ),
                              if (inv.showSettlementDate &&
                                  invoice.dueAt != null)
                                pw.Text(
                                  '${l('تاریخ تسویه', 'Settlement Date')}: ${dateText(invoice.dueAt!)}',
                                  style: st(fs, color: headerFg),
                                ),
                            ],
                          ),
                        ],
                      ),
              ),
              pw.SizedBox(height: compact ? 8 : 14),
              if (clean)
                pw.Row(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Expanded(
                      child: cleanInfoBox(l('اطلاعات فروشنده', 'Seller'), [
                        '${l('نام', 'Name')}: ${profile.name.isEmpty ? '—' : profile.name}',
                        if (profile.phone.isNotEmpty)
                          '${l('تلفن', 'Phone')}: ${digits(FaNum.toLatin(profile.phone))}',
                        if (profile.economicCode.isNotEmpty)
                          '${l('کد اقتصادی', 'Economic Code')}: ${digits(profile.economicCode)}',
                        if (profile.nationalId.isNotEmpty)
                          '${l('شناسه ملی', 'National ID')}: ${digits(profile.nationalId)}',
                        if (sellerAddress.isNotEmpty)
                          '${l('نشانی', 'Address')}: $sellerAddress',
                      ]),
                    ),
                    pw.SizedBox(width: 14),
                    pw.Expanded(
                      child: cleanInfoBox(l('اطلاعات خریدار', 'Buyer'), [
                        '${l('نام', 'Name')}: ${invoice.customerName.isEmpty ? '—' : invoice.customerName}',
                        if (invoice.customerPhone.isNotEmpty)
                          '${l('تلفن', 'Phone')}: ${digits(FaNum.toLatin(invoice.customerPhone))}',
                        if (invoice.customerNationalId.isNotEmpty)
                          '${l('کد ملی', 'National ID')}: ${digits(invoice.customerNationalId)}',
                        if (invoice.customerAddress.isNotEmpty)
                          '${l('نشانی', 'Address')}: ${invoice.customerAddress}',
                        if (invoice.staffName.isNotEmpty)
                          '${l('پرسنل', 'Staff')}: ${invoice.staffName}',
                      ]),
                    ),
                  ],
                )
              else
                pw.Wrap(
                  spacing: 14,
                  runSpacing: 3,
                  children: [
                    pw.Text(
                      '${l('خریدار', 'Buyer')}: ${invoice.customerName}',
                      style: st(fs + 1, bold: true),
                    ),
                    if (invoice.customerPhone.isNotEmpty)
                      pw.Text(
                        '${l('تلفن', 'Phone')}: ${digits(FaNum.toLatin(invoice.customerPhone))}',
                        style: st(fs, color: _grey),
                      ),
                    if (invoice.customerNationalId.isNotEmpty)
                      pw.Text(
                        '${l('کد ملی', 'National ID')}: ${digits(invoice.customerNationalId)}',
                        style: st(fs, color: _grey),
                      ),
                    if (invoice.staffName.isNotEmpty)
                      pw.Text(
                        '${l('پرسنل', 'Staff')}: ${invoice.staffName}',
                        style: st(fs, color: _grey),
                      ),
                  ],
                ),
              if (!clean && invoice.customerAddress.isNotEmpty)
                pw.Padding(
                  padding: const pw.EdgeInsets.only(top: 3),
                  child: pw.Text(
                    '${l('نشانی خریدار', 'Buyer Address')}: ${invoice.customerAddress}',
                    style: st(fs, color: _grey),
                  ),
                ),
              pw.SizedBox(height: compact ? 8 : 14),
              pw.Table(
                border: pw.TableBorder.all(color: tableBorder, width: .6),
                columnWidths: {
                  for (var i = 0; i < flexes.length; i++)
                    i: pw.FlexColumnWidth(flexes[i]),
                },
                children: [
                  pw.TableRow(
                    decoration: pw.BoxDecoration(color: tableHeadBg),
                    children: [for (final h in headers) cell(h, head: true)],
                  ),
                  for (var i = 0; i < invoice.items.length; i++)
                    pw.TableRow(children: itemCells(invoice.items[i], i)),
                ],
              ),
              pw.SizedBox(height: compact ? 8 : 14),
              pw.Row(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  if (clean) pw.Spacer(flex: 4),
                  if (!clean) ...[
                    pw.BarcodeWidget(
                      barcode: pw.Barcode.qrCode(),
                      data: invoice.qrData,
                      drawText: false,
                      width: compact ? 62 : 80,
                      height: compact ? 62 : 80,
                    ),
                    pw.SizedBox(width: 14),
                  ],
                  pw.Expanded(
                    flex: clean ? 6 : 1,
                    child: pw.Container(
                      padding: clean
                          ? const pw.EdgeInsets.fromLTRB(12, 8, 12, 8)
                          : pw.EdgeInsets.zero,
                      decoration: clean
                          ? pw.BoxDecoration(
                              color: PdfColors.white,
                              borderRadius: pw.BorderRadius.circular(8),
                              border: pw.Border.all(
                                color: cleanLine,
                                width: .8,
                              ),
                            )
                          : null,
                      child: pw.Column(
                        children: [
                          totalRow(
                            l('جمع اقلام', 'Subtotal'),
                            invoice.subtotal,
                          ),
                          if ((clean || inv.showDiscount) &&
                              invoice.itemsDiscount > 0)
                            totalRow(
                              l('تخفیف اقلام', 'Items Discount'),
                              -invoice.itemsDiscount,
                            ),
                          if ((clean || inv.showDiscount) &&
                              invoice.totalDiscount > 0)
                            totalRow(
                              l('تخفیف کلی', 'Total Discount'),
                              -invoice.totalDiscount,
                            ),
                          if ((clean || inv.showTaxBreakdown) &&
                              invoice.itemsTax > 0)
                            totalRow(
                              l('مالیات اقلام', 'Items Tax'),
                              invoice.itemsTax,
                            ),
                          if ((clean || inv.showTaxBreakdown) &&
                              invoice.invoiceTax > 0)
                            totalRow(
                              en
                                  ? 'Tax (${percent(invoice.taxPercent)})'
                                  : 'مالیات (${percent(invoice.taxPercent)})',
                              invoice.invoiceTax,
                            ),
                          if (invoice.shippingCost > 0)
                            totalRow(
                              l('هزینه ارسال', 'Shipping'),
                              invoice.shippingCost,
                            ),
                          if (invoice.roundingAmount != 0)
                            totalRow(
                              l('رند شدن', 'Rounding'),
                              invoice.roundingAmount,
                            ),
                          if (!clean) pw.Divider(height: 12),
                          totalRow(
                            l('مبلغ قابل پرداخت', 'Amount Payable'),
                            invoice.grandTotal,
                            grand: true,
                          ),
                          if (invoice.paidAmount > 0)
                            totalRow(
                              l('پرداخت‌شده', 'Paid'),
                              invoice.paidAmount,
                            ),
                          if (invoice.remaining > 0 && invoice.paidAmount > 0)
                            totalRow(
                              l('مانده این فاکتور', 'Invoice Remaining'),
                              invoice.remaining,
                            ),
                          if (!clean && inv.showCustomerBalance)
                            totalRow(
                              l('مانده حساب مشتری', 'Customer Balance'),
                              balance,
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              pw.SizedBox(height: 8),
              pw.Text(
                en
                    ? 'Amount payable: ${money(invoice.grandTotal)}'
                    : 'مبلغ به حروف: ${moneyInWords(invoice.grandTotal * general.currency.factorFromToman, unit: general.currency.label)}',
                style: st(fs + .5, bold: true),
              ),
              if (inv.showPaymentDetails &&
                  (profile.bankName.isNotEmpty || profile.iban.isNotEmpty))
                pw.Padding(
                  padding: const pw.EdgeInsets.only(top: 4),
                  child: pw.Text(
                    '${l('پرداخت به', 'Pay to')}: ${profile.bankName}'
                    '${profile.iban.isNotEmpty ? ' | ${l('شبا', 'IBAN')}: ${digits(profile.iban)}' : ''}',
                    style: st(fs, color: _grey),
                  ),
                ),
              if (inv.showPaymentDetails &&
                  inv.paymentInfoLine1.trim().isNotEmpty)
                pw.Padding(
                  padding: const pw.EdgeInsets.only(top: 4),
                  child: pw.Text(
                    inv.paymentInfoLine1.trim(),
                    style: st(fs, color: _grey),
                  ),
                ),
              if (inv.showPaymentDetails &&
                  inv.paymentInfoLine2.trim().isNotEmpty)
                pw.Padding(
                  padding: const pw.EdgeInsets.only(top: 4),
                  child: pw.Text(
                    inv.paymentInfoLine2.trim(),
                    style: st(fs, color: _grey),
                  ),
                ),
              if (invoice.paymentTerms.isNotEmpty)
                pw.Padding(
                  padding: const pw.EdgeInsets.only(top: 4),
                  child: pw.Text(
                    '${l('شرایط پرداخت', 'Payment Terms')}: ${invoice.paymentTerms}',
                    style: st(fs, color: _grey),
                  ),
                ),
              if (invoice.notes.isNotEmpty)
                pw.Padding(
                  padding: const pw.EdgeInsets.only(top: 4),
                  child: pw.Text(
                    '${l('توضیحات', 'Notes')}: ${invoice.notes}',
                    style: st(fs, color: _grey),
                  ),
                ),
              if (invoice.payments.isNotEmpty) ...[
                pw.SizedBox(height: 12),
                pw.Text(
                  l('تاریخچه پرداخت', 'Payment History'),
                  style: st(fs + 1, bold: true, display: true),
                ),
                for (final p in invoice.payments)
                  pw.Padding(
                    padding: const pw.EdgeInsets.only(top: 3),
                    child: pw.Text(
                      '${dateText(p.date)} | ${p.method} | '
                      '${money(p.amount)}${p.note.isEmpty ? '' : ' | ${p.note}'}',
                      style: st(fs, color: _grey),
                    ),
                  ),
              ],
              if (clean) ...[
                pw.SizedBox(height: 36),
                pw.Row(
                  crossAxisAlignment: pw.CrossAxisAlignment.end,
                  children: [
                    pw.Expanded(
                      child: pw.Column(
                        children: [
                          pw.Row(
                            mainAxisAlignment: pw.MainAxisAlignment.center,
                            children: [
                              if (inv.showSellerSignature && signature != null)
                                pw.Image(signature, height: 50),
                              if (inv.showSellerSignature &&
                                  signature != null &&
                                  inv.showStamp &&
                                  stamp != null)
                                pw.SizedBox(width: 12),
                              if (inv.showStamp && stamp != null)
                                pw.Image(stamp, height: 62),
                            ],
                          ),
                          pw.Divider(color: cleanLine),
                          pw.Text(
                            l('نام و امضای فروشنده', 'Seller Name & Signature'),
                            style: st(fs, color: _grey),
                          ),
                        ],
                      ),
                    ),
                    pw.SizedBox(width: 28),
                    pw.Expanded(
                      child: pw.Column(
                        children: [
                          pw.SizedBox(height: 62),
                          pw.Divider(color: cleanLine),
                          pw.Text(
                            l('نام و امضای خریدار', 'Buyer Name & Signature'),
                            style: st(fs, color: _grey),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ] else if (inv.showSellerSignature || inv.showStamp) ...[
                pw.SizedBox(height: compact ? 14 : 26),
                pw.Row(
                  crossAxisAlignment: pw.CrossAxisAlignment.end,
                  children: [
                    if (inv.showSellerSignature)
                      pw.Expanded(
                        child: pw.Column(
                          children: [
                            if (signature != null)
                              pw.Image(signature, height: compact ? 34 : 50),
                            pw.Divider(),
                            pw.Text(
                              l('امضای فروشنده', 'Seller Signature'),
                              style: st(fs, color: _grey),
                            ),
                          ],
                        ),
                      ),
                    if (inv.showSellerSignature && inv.showStamp)
                      pw.SizedBox(width: 28),
                    if (inv.showStamp)
                      pw.Expanded(
                        child: pw.Column(
                          children: [
                            if (stamp != null)
                              pw.Image(stamp, height: compact ? 42 : 62),
                            pw.Divider(),
                            pw.Text(
                              l('مهر فروشنده', 'Seller Stamp'),
                              style: st(fs, color: _grey),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ],
              if (inv.footerTitle.trim().isNotEmpty) ...[
                pw.SizedBox(height: 18),
                pw.Text(
                  inv.footerTitle.trim(),
                  textAlign: pw.TextAlign.center,
                  style: st(fs + 1, bold: true, display: true),
                ),
              ],
            ],
          ),
        ),
      ],
    ),
  );
  return doc.save();
}

Future<void> printInvoicePdf(
  Invoice invoice,
  BusinessProfile profile, {
  AppSettings settings = const AppSettings(),
  num? customerBalance,
  Map<String, String> itemBarcodes = const {},
}) async {
  final bytes = await buildInvoicePdf(
    invoice,
    profile,
    settings: settings,
    customerBalance: customerBalance,
    itemBarcodes: itemBarcodes,
  );
  await Printing.layoutPdf(
    onLayout: (_) async => bytes,
    name: 'invoice-${invoice.number}',
  );
}

Future<void> shareInvoicePdf(
  Invoice invoice,
  BusinessProfile profile, {
  AppSettings settings = const AppSettings(),
  num? customerBalance,
  Map<String, String> itemBarcodes = const {},
}) async {
  final bytes = await buildInvoicePdf(
    invoice,
    profile,
    settings: settings,
    customerBalance: customerBalance,
    itemBarcodes: itemBarcodes,
  );
  await Share.shareXFiles(
    [
      XFile.fromData(
        bytes,
        name: 'invoice-${invoice.number}.pdf',
        mimeType: 'application/pdf',
      ),
    ],
    subject: 'فاکتور ${invoice.number}',
    text: 'فاکتور ${invoice.number} به مبلغ ${Fmt.money(invoice.grandTotal)}',
  );
}

/// فیش حقوقی PDF ساده با همان هویت مشکی/لایم.
Future<Uint8List> buildPayslipPdf({
  required String employeeName,
  required String businessName,
  required PayrollResult result,
  required num commissionRatePercent,
}) async {
  final vazir = await _font('assets/fonts/Vazirmatn-Regular.ttf');
  pw.Font lalezar;
  try {
    lalezar = await _font('assets/fonts/Lalezar-Regular.ttf');
  } catch (_) {
    lalezar = vazir;
  }
  pw.TextStyle st(
    double size, {
    PdfColor color = _ink,
    bool bold = false,
    bool display = false,
  }) => pw.TextStyle(
    font: display ? lalezar : vazir,
    fontSize: size,
    color: color,
    fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
  );
  pw.Widget row(String label, num value, {bool grand = false}) => pw.Padding(
    padding: const pw.EdgeInsets.symmetric(vertical: 4),
    child: pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
      children: [
        pw.Text(label, style: st(grand ? 13 : 11, bold: grand)),
        pw.Text(Fmt.money(value), style: st(grand ? 13 : 11, bold: true)),
      ],
    ),
  );

  final doc = pw.Document(
    theme: pw.ThemeData.withFont(base: vazir, bold: vazir),
  );
  doc.addPage(
    pw.Page(
      pageFormat: PdfPageFormat.a5,
      margin: const pw.EdgeInsets.all(28),
      build: (context) => pw.Directionality(
        textDirection: pw.TextDirection.rtl,
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.stretch,
          children: [
            pw.Container(
              padding: const pw.EdgeInsets.all(14),
              decoration: const pw.BoxDecoration(
                color: _black,
                border: pw.Border(
                  bottom: pw.BorderSide(color: _lime, width: 3),
                ),
              ),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    'فیش حقوقی',
                    style: st(20, color: PdfColors.white, display: true),
                  ),
                  pw.Text(
                    '${businessName.isEmpty ? '' : '$businessName | '}$employeeName | '
                    '${JalaliDate.today().long}',
                    style: st(10.5, color: PdfColors.white),
                  ),
                ],
              ),
            ),
            pw.SizedBox(height: 16),
            row('حقوق پایه', result.baseSalary),
            row('فروش پرداخت‌شده', result.sales),
            row(
              'پورسانت (${Fmt.percent(commissionRatePercent)})',
              result.commission,
            ),
            row('پاداش', result.bonus),
            row('کسورات', -result.deductions),
            pw.Divider(height: 18),
            row('خالص پرداختی', result.net, grand: true),
            pw.SizedBox(height: 10),
            pw.Text(
              'مبلغ به حروف: ${moneyInWords(result.net)}',
              style: st(11, bold: true),
            ),
          ],
        ),
      ),
    ),
  );
  return doc.save();
}

Future<void> sharePayslipPdf({
  required String employeeName,
  required String businessName,
  required PayrollResult result,
  required num commissionRatePercent,
}) async {
  final bytes = await buildPayslipPdf(
    employeeName: employeeName,
    businessName: businessName,
    result: result,
    commissionRatePercent: commissionRatePercent,
  );
  await Share.shareXFiles([
    XFile.fromData(bytes, name: 'payslip.pdf', mimeType: 'application/pdf'),
  ], subject: 'فیش حقوقی $employeeName');
}

/// اشتراک‌گذاری فایل متنی (CSV/JSON) از روی بایت‌ها.
Future<void> shareTextFile(
  String fileName,
  String content, {
  String mimeType = 'text/csv',
  String? subject,
}) async {
  await Share.shareXFiles([
    XFile.fromData(
      Uint8List.fromList(utf8.encode(content)),
      name: fileName,
      mimeType: mimeType,
    ),
  ], subject: subject ?? fileName);
}

/// اشتراک‌گذاری فایل بایتی (Excel و مانند آن) با نوع MIME درست.
Future<void> shareBytesFile(
  String fileName,
  Uint8List bytes, {
  required String mimeType,
  String? subject,
}) async {
  await Share.shareXFiles([
    XFile.fromData(bytes, name: fileName, mimeType: mimeType),
  ], subject: subject ?? fileName);
}

Future<void> sharePdfBytes(
  String fileName,
  Uint8List bytes,
  String subject,
) async {
  await Share.shareXFiles([
    XFile.fromData(bytes, name: fileName, mimeType: 'application/pdf'),
  ], subject: subject);
}

/// گزارش PDF پروژه: درآمد، مواد، پرسنل، هزینه‌ها، سود و حاشیه سود.
Future<Uint8List> buildProjectReportPdf({
  required BizProject project,
  required ProjectFinance finance,
  required List<Invoice> invoices,
  required String businessName,
}) async {
  final vazir = await _font('assets/fonts/Vazirmatn-Regular.ttf');
  pw.Font lalezar;
  try {
    lalezar = await _font('assets/fonts/Lalezar-Regular.ttf');
  } catch (_) {
    lalezar = vazir;
  }
  pw.TextStyle st(
    double size, {
    PdfColor color = _ink,
    bool bold = false,
    bool display = false,
  }) => pw.TextStyle(
    font: display ? lalezar : vazir,
    fontSize: size,
    color: color,
    fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
  );
  pw.Widget row(String label, num value, {bool grand = false}) => pw.Padding(
    padding: const pw.EdgeInsets.symmetric(vertical: 3),
    child: pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
      children: [
        pw.Text(label, style: st(grand ? 12.5 : 10.5, bold: grand)),
        pw.Text(Fmt.money(value), style: st(grand ? 12.5 : 10.5, bold: true)),
      ],
    ),
  );
  pw.Widget section(String title, List<pw.Widget> rows) => pw.Column(
    crossAxisAlignment: pw.CrossAxisAlignment.stretch,
    children: [
      pw.SizedBox(height: 14),
      pw.Text(title, style: st(14, bold: true, display: true)),
      if (rows.isEmpty)
        pw.Text('موردی ثبت نشده است.', style: st(10.5, color: _grey))
      else
        ...rows,
    ],
  );

  final doc = pw.Document(
    theme: pw.ThemeData.withFont(base: vazir, bold: vazir),
  );
  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(32),
      build: (context) => [
        pw.Directionality(
          textDirection: pw.TextDirection.rtl,
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.stretch,
            children: [
              pw.Container(
                padding: const pw.EdgeInsets.all(14),
                decoration: const pw.BoxDecoration(
                  color: _black,
                  border: pw.Border(
                    bottom: pw.BorderSide(color: _lime, width: 3),
                  ),
                ),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      'گزارش پروژه ${project.name}',
                      style: st(19, color: PdfColors.white, display: true),
                    ),
                    pw.Text(
                      '${businessName.isEmpty ? '' : '$businessName | '}'
                      '${project.customerName.isEmpty ? '' : '${project.customerName} | '}'
                      '${project.status.label} | از ${JalaliDate.fromDateTime(project.startAt).long}'
                      '${project.endAt == null ? '' : ' تا ${JalaliDate.fromDateTime(project.endAt!).long}'}',
                      style: st(10.5, color: PdfColors.white),
                    ),
                  ],
                ),
              ),
              section('درآمد (فاکتورهای متصل)', [
                for (final inv in invoices)
                  row(
                    'فاکتور ${inv.number} — ${inv.customerName}',
                    inv.grandTotal,
                  ),
                row('جمع درآمد', finance.income, grand: true),
                row('دریافت‌شده', finance.collected),
              ]),
              section('مواد اولیه', [
                for (final m in project.materials)
                  row(
                    '${m.name} (${m.qty} ${m.unit}${m.supplier.isEmpty ? '' : ' | ${m.supplier}'})',
                    m.totalCost,
                  ),
                row('جمع مواد', project.materialsCost, grand: true),
              ]),
              section('هزینه پرسنل', [
                for (final c in project.staffCosts)
                  row(c.staffName, c.totalCost),
                row('جمع پرسنل', project.personnelCost, grand: true),
              ]),
              section('هزینه‌های دیگر', [
                for (final e in project.expenses) row(e.title, e.amount),
                row('جمع دیگر', project.otherCost, grand: true),
              ]),
              pw.SizedBox(height: 16),
              pw.Divider(height: 2),
              row('جمع هزینه‌ها', project.totalCost, grand: true),
              row('سود پروژه', finance.profit, grand: true),
              pw.Text(
                'حاشیه سود: ${Fmt.percent(finance.marginPercent)} | سود به حروف: ${moneyInWords(finance.profit)}',
                style: st(11, bold: true),
              ),
            ],
          ),
        ),
      ],
    ),
  );
  return doc.save();
}
