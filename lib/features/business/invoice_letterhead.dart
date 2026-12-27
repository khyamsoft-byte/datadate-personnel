import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../core/utils/fa_num.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/jalali.dart';
import 'business_models.dart';
import 'widgets.dart';

/// پیش‌نمایش زنده فاکتور با یکی از ۴ سربرگ:
/// مینیمال مشکی/لایم، کلاسیک رسمی، مدرن شیشه‌ای، فشرده.
class InvoicePreview extends StatelessWidget {
  const InvoicePreview({
    super.key,
    required this.invoice,
    required this.profile,
    this.template,
  });

  final Invoice invoice;
  final BusinessProfile profile;
  final LetterheadTemplate? template;

  @override
  Widget build(BuildContext context) {
    final t = template ?? invoice.letterhead;
    return switch (t) {
      LetterheadTemplate.minimal => _sheet(
        headerBg: BizColors.black,
        headerFg: Colors.white,
        accent: BizColors.lime,
        radius: 18,
        dense: false,
      ),
      LetterheadTemplate.classic => _sheet(
        headerBg: Colors.white,
        headerFg: const Color(0xFF222222),
        accent: const Color(0xFF444444),
        radius: 4,
        dense: false,
        classic: true,
      ),
      LetterheadTemplate.modernGlass => _sheet(
        headerBg: const Color(0xFF1D2410),
        headerFg: Colors.white,
        accent: BizColors.lime,
        radius: 26,
        dense: false,
        glassy: true,
      ),
      LetterheadTemplate.compact => _sheet(
        headerBg: BizColors.black,
        headerFg: Colors.white,
        accent: BizColors.lime,
        radius: 10,
        dense: true,
      ),
    };
  }

  Widget _sheet({
    required Color headerBg,
    required Color headerFg,
    required Color accent,
    required double radius,
    required bool dense,
    bool classic = false,
    bool glassy = false,
  }) {
    final pad = dense ? 12.0 : 18.0;
    final logo = bizImageProvider(profile.logoDataUrl);
    final stamp = bizImageProvider(profile.stampDataUrl);
    final signature = bizImageProvider(profile.signatureDataUrl);
    final issued = JalaliDate.fromDateTime(invoice.issuedAt);
    final due = invoice.dueAt == null
        ? null
        : JalaliDate.fromDateTime(invoice.dueAt!);
    const ink = Color(0xFF1C1C1E);
    const grey = Color(0xFF6B7280);

    Widget header() {
      final info = Column(
        crossAxisAlignment: classic
            ? CrossAxisAlignment.center
            : CrossAxisAlignment.start,
        children: [
          Text(
            profile.name.isEmpty ? 'نام کسب‌وکار' : profile.name,
            style: lalezar(dense ? 17 : 21, headerFg),
            textAlign: classic ? TextAlign.center : TextAlign.start,
          ),
          if (profile.address.isNotEmpty)
            Text(
              profile.address,
              style: vazir(dense ? 10 : 11.5, headerFg.withValues(alpha: .75)),
            ),
          Wrap(
            spacing: 12,
            children: [
              if (profile.phone.isNotEmpty)
                Text(
                  'تلفن: ${Fmt.phone(profile.phone)}',
                  style: vazir(10.5, headerFg.withValues(alpha: .75)),
                ),
              if (profile.economicCode.isNotEmpty)
                Text(
                  'کد اقتصادی: ${FaNum.convert(profile.economicCode)}',
                  style: vazir(10.5, headerFg.withValues(alpha: .75)),
                ),
              if (profile.nationalId.isNotEmpty)
                Text(
                  'شناسه ملی: ${FaNum.convert(profile.nationalId)}',
                  style: vazir(10.5, headerFg.withValues(alpha: .75)),
                ),
            ],
          ),
        ],
      );
      final logoBox = logo == null
          ? Container(
              width: dense ? 40 : 54,
              height: dense ? 40 : 54,
              decoration: BoxDecoration(
                color: accent.withValues(alpha: .18),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: accent.withValues(alpha: .5)),
              ),
              alignment: Alignment.center,
              child: Text(
                profile.name.isEmpty
                    ? 'د'
                    : String.fromCharCode(profile.name.runes.first),
                style: lalezar(22, classic ? ink : accent),
              ),
            )
          : ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Image(
                image: logo,
                width: dense ? 40 : 54,
                height: dense ? 40 : 54,
                fit: BoxFit.contain,
              ),
            );
      final meta = Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text('فاکتور فروش', style: lalezar(dense ? 15 : 18, headerFg)),
          Text(
            'شماره: ${FaNum.convert(invoice.number)}',
            style: vazir(11, headerFg.withValues(alpha: .8)),
          ),
          Text(
            'تاریخ: ${issued.numeric}',
            style: vazir(11, headerFg.withValues(alpha: .8)),
          ),
          if (due != null)
            Text(
              'سررسید: ${due.numeric}',
              style: vazir(11, headerFg.withValues(alpha: .8)),
            ),
        ],
      );
      return Container(
        padding: EdgeInsets.all(pad),
        decoration: BoxDecoration(
          color: headerBg,
          gradient: glassy
              ? const LinearGradient(
                  colors: [Color(0xFF141416), Color(0xFF2A3517)],
                  begin: Alignment.centerRight,
                  end: Alignment.centerLeft,
                )
              : null,
          border: classic
              ? Border.all(color: ink, width: 1.4)
              : Border(bottom: BorderSide(color: accent, width: 3)),
        ),
        child: classic
            ? Column(
                children: [
                  logoBox,
                  const SizedBox(height: 6),
                  info,
                  const Divider(height: 18),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'شماره: ${FaNum.convert(invoice.number)}',
                        style: vazir(11.5, ink, weight: FontWeight.w700),
                      ),
                      Text('فاکتور فروش', style: lalezar(17, ink)),
                      Text('تاریخ: ${issued.numeric}', style: vazir(11.5, ink)),
                    ],
                  ),
                ],
              )
            : Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  logoBox,
                  const SizedBox(width: 12),
                  Expanded(child: info),
                  const SizedBox(width: 8),
                  meta,
                ],
              ),
      );
    }

    Widget cell(String text, {bool head = false, bool bold = false}) => Padding(
      padding: EdgeInsets.symmetric(horizontal: 6, vertical: dense ? 4 : 7),
      child: Text(
        text,
        style: vazir(
          dense ? 10.5 : 12,
          head ? (classic ? ink : BizColors.onLime) : ink,
          weight: head || bold ? FontWeight.w800 : FontWeight.w400,
        ),
        textAlign: TextAlign.center,
      ),
    );

    Widget totalRow(String label, num value, {bool grand = false}) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: vazir(
              grand ? 14 : 12,
              ink,
              weight: grand ? FontWeight.w900 : FontWeight.w500,
            ),
          ),
          Text(
            Fmt.money(value),
            style: vazir(
              grand ? 15 : 12.5,
              grand ? BizColors.limeDeep : ink,
              weight: FontWeight.w900,
            ),
          ),
        ],
      ),
    );

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(
          color: classic ? ink : const Color(0xFFE5E7EB),
          width: classic ? 1.6 : 1,
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x1A000000),
            blurRadius: 18,
            offset: Offset(0, 6),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          header(),
          Padding(
            padding: EdgeInsets.all(pad),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  spacing: 16,
                  runSpacing: 4,
                  children: [
                    Text(
                      'خریدار: ${invoice.customerName.isEmpty ? '—' : invoice.customerName}',
                      style: vazir(12.5, ink, weight: FontWeight.w800),
                    ),
                    if (invoice.customerPhone.isNotEmpty)
                      Text(
                        'تلفن: ${Fmt.phone(invoice.customerPhone)}',
                        style: vazir(11.5, grey),
                      ),
                    if (invoice.customerNationalId.isNotEmpty)
                      Text(
                        'کد ملی: ${FaNum.convert(invoice.customerNationalId)}',
                        style: vazir(11.5, grey),
                      ),
                    if (invoice.staffName.isNotEmpty)
                      Text(
                        'پرسنل: ${invoice.staffName}',
                        style: vazir(11.5, grey),
                      ),
                  ],
                ),
                if (invoice.customerAddress.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 3),
                    child: Text(
                      'نشانی خریدار: ${invoice.customerAddress}',
                      style: vazir(11.5, grey),
                    ),
                  ),
                SizedBox(height: dense ? 8 : 14),
                Table(
                  border: TableBorder.all(
                    color: classic ? ink : const Color(0xFFE5E7EB),
                    width: classic ? .8 : .6,
                  ),
                  columnWidths: const {
                    0: FlexColumnWidth(3.2),
                    1: FlexColumnWidth(1),
                    2: FlexColumnWidth(1.7),
                    3: FlexColumnWidth(1.1),
                    4: FlexColumnWidth(1.1),
                    5: FlexColumnWidth(1.9),
                  },
                  children: [
                    TableRow(
                      decoration: BoxDecoration(
                        color: classic
                            ? const Color(0xFFF3F4F6)
                            : BizColors.lime,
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
                      TableRow(
                        children: [
                          cell('${item.name} (${item.unit})'),
                          cell(FaNum.convert(amountText(item.qty))),
                          cell(Fmt.money(item.unitPrice, withUnit: false)),
                          cell(Fmt.percent(item.discountPercent)),
                          cell(Fmt.percent(item.taxPercent)),
                          cell(
                            Fmt.money(item.total, withUnit: false),
                            bold: true,
                          ),
                        ],
                      ),
                    if (invoice.items.isEmpty)
                      TableRow(
                        children: [
                          cell('ردیفی ثبت نشده است'),
                          cell('—'),
                          cell('—'),
                          cell('—'),
                          cell('—'),
                          cell('—'),
                        ],
                      ),
                  ],
                ),
                SizedBox(height: dense ? 8 : 14),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    QrImageView(
                      data: invoice.qrData,
                      size: dense ? 64 : 84,
                      backgroundColor: Colors.white,
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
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
                          const Divider(height: 14),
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
                const SizedBox(height: 8),
                Text(
                  'مبلغ به حروف: ${moneyInWords(invoice.grandTotal)}',
                  style: vazir(12, ink, weight: FontWeight.w700),
                ),
                if (profile.bankName.isNotEmpty || profile.iban.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Wrap(
                      spacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          'پرداخت به: ${profile.bankName}',
                          style: vazir(11.5, grey),
                        ),
                        if (profile.iban.isNotEmpty) ...[
                          Text('شبا:', style: vazir(11.5, grey)),
                          LtrText(
                            FaNum.convert(profile.iban),
                            style: vazir(11.5, grey),
                          ),
                        ],
                      ],
                    ),
                  ),
                if (invoice.paymentTerms.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      'شرایط پرداخت: ${invoice.paymentTerms}',
                      style: vazir(11.5, grey),
                    ),
                  ),
                if (invoice.notes.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      'توضیحات: ${invoice.notes}',
                      style: vazir(11.5, grey),
                    ),
                  ),
                SizedBox(height: dense ? 10 : 20),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: Column(
                        children: [
                          if (signature != null)
                            Image(
                              image: signature,
                              height: dense ? 36 : 52,
                              fit: BoxFit.contain,
                            ),
                          const Divider(),
                          Text('امضای فروشنده', style: vazir(11, grey)),
                        ],
                      ),
                    ),
                    const SizedBox(width: 24),
                    Expanded(
                      child: Column(
                        children: [
                          if (stamp != null)
                            Image(
                              image: stamp,
                              height: dense ? 44 : 64,
                              fit: BoxFit.contain,
                            ),
                          const Divider(),
                          Text('مهر فروشنده', style: vazir(11, grey)),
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
  }
}
