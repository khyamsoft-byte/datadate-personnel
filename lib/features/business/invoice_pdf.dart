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

/// ساخت PDF فاکتور با سربرگ انتخابی، لوگو، مهر، امضا و QR.
Future<Uint8List> buildInvoicePdf(
  Invoice invoice,
  BusinessProfile profile,
) async {
  final vazir = await _font('assets/fonts/Vazirmatn-Regular.ttf');
  pw.Font lalezar;
  try {
    lalezar = await _font('assets/fonts/Lalezar-Regular.ttf');
  } catch (_) {
    lalezar = vazir;
  }
  final t = invoice.letterhead;
  final classic = t == LetterheadTemplate.classic;
  final compact = t == LetterheadTemplate.compact;
  final glassy = t == LetterheadTemplate.modernGlass;
  final headerBg = classic
      ? PdfColors.white
      : (glassy ? const PdfColor.fromInt(0xFF1D2410) : _black);
  final headerFg = classic ? _ink : PdfColors.white;
  final fs = compact ? 9.0 : 10.5;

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

  final logo = _image(profile.logoDataUrl);
  final stamp = _image(profile.stampDataUrl);
  final signature = _image(profile.signatureDataUrl);
  final issued = JalaliDate.fromDateTime(invoice.issuedAt);
  final due = invoice.dueAt == null
      ? null
      : JalaliDate.fromDateTime(invoice.dueAt!);

  pw.Widget cell(String text, {bool head = false, bool bold = false}) =>
      pw.Padding(
        padding: pw.EdgeInsets.symmetric(
          horizontal: 4,
          vertical: compact ? 3 : 5,
        ),
        child: pw.Text(
          text,
          textAlign: pw.TextAlign.center,
          style: st(
            fs,
            color: head ? (classic ? _ink : _black) : _ink,
            bold: head || bold,
          ),
        ),
      );

  pw.Widget totalRow(String label, num value, {bool grand = false}) =>
      pw.Padding(
        padding: const pw.EdgeInsets.symmetric(vertical: 2),
        child: pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text(label, style: st(grand ? 12 : fs, bold: grand)),
            pw.Text(Fmt.money(value), style: st(grand ? 12.5 : fs, bold: true)),
          ],
        ),
      );

  final doc = pw.Document(
    theme: pw.ThemeData.withFont(base: vazir, bold: vazir),
  );
  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: pw.EdgeInsets.all(compact ? 24 : 32),
      build: (context) => [
        pw.Directionality(
          textDirection: pw.TextDirection.rtl,
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.stretch,
            children: [
              // سربرگ
              pw.Container(
                padding: pw.EdgeInsets.all(compact ? 10 : 14),
                decoration: pw.BoxDecoration(
                  color: headerBg,
                  border: classic
                      ? pw.Border.all(color: _ink, width: 1.2)
                      : const pw.Border(
                          bottom: pw.BorderSide(color: _lime, width: 3),
                        ),
                ),
                child: pw.Row(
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
                                ? 'نام کسب‌وکار'
                                : profile.name,
                            style: st(
                              compact ? 16 : 20,
                              color: headerFg,
                              display: true,
                            ),
                          ),
                          if (profile.address.isNotEmpty)
                            pw.Text(
                              profile.address,
                              style: st(fs - 1, color: headerFg),
                            ),
                          pw.Wrap(
                            spacing: 10,
                            children: [
                              if (profile.phone.isNotEmpty)
                                pw.Text(
                                  'تلفن: ${Fmt.phone(profile.phone)}',
                                  style: st(fs - 1, color: headerFg),
                                ),
                              if (profile.economicCode.isNotEmpty)
                                pw.Text(
                                  'کد اقتصادی: ${FaNum.convert(profile.economicCode)}',
                                  style: st(fs - 1, color: headerFg),
                                ),
                              if (profile.nationalId.isNotEmpty)
                                pw.Text(
                                  'شناسه ملی: ${FaNum.convert(profile.nationalId)}',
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
                          'فاکتور فروش',
                          style: st(
                            compact ? 14 : 17,
                            color: headerFg,
                            display: true,
                          ),
                        ),
                        pw.Text(
                          'شماره: ${FaNum.convert(invoice.number)}',
                          style: st(fs, color: headerFg),
                        ),
                        pw.Text(
                          'تاریخ: ${issued.numeric}',
                          style: st(fs, color: headerFg),
                        ),
                        if (due != null)
                          pw.Text(
                            'سررسید: ${due.numeric}',
                            style: st(fs, color: headerFg),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              pw.SizedBox(height: compact ? 8 : 14),
              pw.Wrap(
                spacing: 14,
                runSpacing: 3,
                children: [
                  pw.Text(
                    'خریدار: ${invoice.customerName}',
                    style: st(fs + 1, bold: true),
                  ),
                  if (invoice.customerPhone.isNotEmpty)
                    pw.Text(
                      'تلفن: ${Fmt.phone(invoice.customerPhone)}',
                      style: st(fs, color: _grey),
                    ),
                  if (invoice.customerNationalId.isNotEmpty)
                    pw.Text(
                      'کد ملی: ${FaNum.convert(invoice.customerNationalId)}',
                      style: st(fs, color: _grey),
                    ),
                  if (invoice.staffName.isNotEmpty)
                    pw.Text(
                      'پرسنل: ${invoice.staffName}',
                      style: st(fs, color: _grey),
                    ),
                ],
              ),
              if (invoice.customerAddress.isNotEmpty)
                pw.Padding(
                  padding: const pw.EdgeInsets.only(top: 3),
                  child: pw.Text(
                    'نشانی خریدار: ${invoice.customerAddress}',
                    style: st(fs, color: _grey),
                  ),
                ),
              pw.SizedBox(height: compact ? 8 : 14),
              pw.Table(
                border: pw.TableBorder.all(
                  color: classic ? _ink : const PdfColor.fromInt(0xFFE5E7EB),
                  width: .6,
                ),
                columnWidths: const {
                  0: pw.FlexColumnWidth(3.2),
                  1: pw.FlexColumnWidth(1),
                  2: pw.FlexColumnWidth(1.7),
                  3: pw.FlexColumnWidth(1.1),
                  4: pw.FlexColumnWidth(1.1),
                  5: pw.FlexColumnWidth(1.9),
                },
                children: [
                  pw.TableRow(
                    decoration: pw.BoxDecoration(
                      color: classic
                          ? const PdfColor.fromInt(0xFFF3F4F6)
                          : _lime,
                    ),
                    children: [
                      cell('شرح کالا/خدمت', head: true),
                      cell('تعداد', head: true),
                      cell('قیمت واحد', head: true),
                      cell('تخفیف٪', head: true),
                      cell('مالیات٪', head: true),
                      cell('مبلغ کل', head: true),
                    ],
                  ),
                  for (final item in invoice.items)
                    pw.TableRow(
                      children: [
                        cell('${item.name} (${item.unit})'),
                        cell(
                          FaNum.convert(
                            item.qty == item.qty.roundToDouble()
                                ? '${item.qty.round()}'
                                : '${item.qty}',
                          ),
                        ),
                        cell(Fmt.money(item.unitPrice, withUnit: false)),
                        cell(Fmt.percent(item.discountPercent)),
                        cell(Fmt.percent(item.taxPercent)),
                        cell(
                          Fmt.money(item.total, withUnit: false),
                          bold: true,
                        ),
                      ],
                    ),
                ],
              ),
              pw.SizedBox(height: compact ? 8 : 14),
              pw.Row(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.BarcodeWidget(
                    barcode: pw.Barcode.qrCode(),
                    data: invoice.qrData,
                    width: compact ? 62 : 80,
                    height: compact ? 62 : 80,
                  ),
                  pw.SizedBox(width: 14),
                  pw.Expanded(
                    child: pw.Column(
                      children: [
                        totalRow('جمع اقلام', invoice.subtotal),
                        if (invoice.itemsDiscount > 0)
                          totalRow('تخفیف اقلام', -invoice.itemsDiscount),
                        if (invoice.totalDiscount > 0)
                          totalRow('تخفیف کلی', -invoice.totalDiscount),
                        if (invoice.itemsTax > 0)
                          totalRow('مالیات', invoice.itemsTax),
                        if (invoice.shippingCost > 0)
                          totalRow('هزینه ارسال', invoice.shippingCost),
                        pw.Divider(height: 12),
                        totalRow(
                          'مبلغ قابل پرداخت',
                          invoice.grandTotal,
                          grand: true,
                        ),
                        if (invoice.paidAmount > 0)
                          totalRow('پرداخت‌شده', invoice.paidAmount),
                        if (invoice.remaining > 0 && invoice.paidAmount > 0)
                          totalRow('مانده', invoice.remaining),
                      ],
                    ),
                  ),
                ],
              ),
              pw.SizedBox(height: 8),
              pw.Text(
                'مبلغ به حروف: ${moneyInWords(invoice.grandTotal)}',
                style: st(fs + .5, bold: true),
              ),
              if (profile.bankName.isNotEmpty || profile.iban.isNotEmpty)
                pw.Padding(
                  padding: const pw.EdgeInsets.only(top: 4),
                  child: pw.Text(
                    'پرداخت به: ${profile.bankName}'
                    '${profile.iban.isNotEmpty ? ' | شبا: ${FaNum.convert(profile.iban)}' : ''}',
                    style: st(fs, color: _grey),
                  ),
                ),
              if (invoice.paymentTerms.isNotEmpty)
                pw.Padding(
                  padding: const pw.EdgeInsets.only(top: 4),
                  child: pw.Text(
                    'شرایط پرداخت: ${invoice.paymentTerms}',
                    style: st(fs, color: _grey),
                  ),
                ),
              if (invoice.notes.isNotEmpty)
                pw.Padding(
                  padding: const pw.EdgeInsets.only(top: 4),
                  child: pw.Text(
                    'توضیحات: ${invoice.notes}',
                    style: st(fs, color: _grey),
                  ),
                ),
              if (invoice.payments.isNotEmpty) ...[
                pw.SizedBox(height: 12),
                pw.Text(
                  'تاریخچه پرداخت',
                  style: st(fs + 1, bold: true, display: true),
                ),
                for (final p in invoice.payments)
                  pw.Padding(
                    padding: const pw.EdgeInsets.only(top: 3),
                    child: pw.Text(
                      '${JalaliDate.fromDateTime(p.date).numeric} | ${p.method} | '
                      '${Fmt.money(p.amount)}${p.note.isEmpty ? '' : ' | ${p.note}'}',
                      style: st(fs, color: _grey),
                    ),
                  ),
              ],
              pw.SizedBox(height: compact ? 14 : 26),
              pw.Row(
                crossAxisAlignment: pw.CrossAxisAlignment.end,
                children: [
                  pw.Expanded(
                    child: pw.Column(
                      children: [
                        if (signature != null)
                          pw.Image(signature, height: compact ? 34 : 50),
                        pw.Divider(),
                        pw.Text('امضای فروشنده', style: st(fs, color: _grey)),
                      ],
                    ),
                  ),
                  pw.SizedBox(width: 28),
                  pw.Expanded(
                    child: pw.Column(
                      children: [
                        if (stamp != null)
                          pw.Image(stamp, height: compact ? 42 : 62),
                        pw.Divider(),
                        pw.Text('مهر فروشنده', style: st(fs, color: _grey)),
                      ],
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
  return doc.save();
}

Future<void> printInvoicePdf(Invoice invoice, BusinessProfile profile) async {
  final bytes = await buildInvoicePdf(invoice, profile);
  await Printing.layoutPdf(
    onLayout: (_) async => bytes,
    name: 'invoice-${invoice.number}',
  );
}

Future<void> shareInvoicePdf(Invoice invoice, BusinessProfile profile) async {
  final bytes = await buildInvoicePdf(invoice, profile);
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
