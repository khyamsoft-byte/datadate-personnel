import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../core/utils/fa_num.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/jalali.dart';
import 'business_models.dart';
import 'widgets.dart';

/// پیش‌نمایش زنده فاکتور با سربرگ انتخابی:
/// رسمی ساده، رسمی با QR، مینیمال مشکی/لایم، کلاسیک رسمی، مدرن شیشه‌ای، فشرده.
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
      LetterheadTemplate.clean => _cleanSheet(),
      LetterheadTemplate.formalQr => _formalQrSheet(),
      LetterheadTemplate.general => _generalSheet(color: false),
      LetterheadTemplate.colorful => _generalSheet(color: true),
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

  /// قالب «رسمی ساده»: برگه سفید مینیمال، عنوان و شماره/تاریخ بالا،
  /// دو باکس اطلاعات فروشنده و خریدار، جدول روشن ردیف‌ها، باکس جمع
  /// سمت چپ و خط نام و امضای فروشنده و خریدار پایین برگه.
  Widget _cleanSheet() {
    const navy = Color(0xFF16324A);
    const ink = Color(0xFF1F2937);
    const grey = Color(0xFF6B7280);
    const line = Color(0xFFD7DEE6);
    const headBg = Color(0xFFEEF3F8);
    final issued = JalaliDate.fromDateTime(invoice.issuedAt);
    final due = invoice.dueAt == null
        ? null
        : JalaliDate.fromDateTime(invoice.dueAt!);
    final logo = bizImageProvider(profile.logoDataUrl);
    final stamp = bizImageProvider(profile.stampDataUrl);
    final signature = bizImageProvider(profile.signatureDataUrl);

    Widget infoBox(String title, List<String> lines) => Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: vazir(13, navy, weight: FontWeight.w900)),
          const SizedBox(height: 6),
          for (final l in lines)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(l, style: vazir(11.5, ink)),
            ),
        ],
      ),
    );

    Widget cell(
      String text, {
      bool head = false,
      bool bold = false,
      TextAlign align = TextAlign.center,
    }) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      child: Text(
        text,
        style: vazir(
          11.5,
          head ? navy : ink,
          weight: head || bold ? FontWeight.w800 : FontWeight.w400,
        ),
        textAlign: align,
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
              grand ? 13 : 12,
              ink,
              weight: grand ? FontWeight.w900 : FontWeight.w500,
            ),
          ),
          Text(
            Fmt.money(value),
            style: vazir(grand ? 13.5 : 12, ink, weight: FontWeight.w900),
          ),
        ],
      ),
    );

    Widget signBox(String label, {bool seller = false}) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: 56,
          child: seller
              ? Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (signature != null)
                      Image(image: signature, height: 48, fit: BoxFit.contain),
                    if (signature != null && stamp != null)
                      const SizedBox(width: 12),
                    if (stamp != null)
                      Image(image: stamp, height: 56, fit: BoxFit.contain),
                  ],
                )
              : null,
        ),
        const Divider(color: line, height: 1),
        const SizedBox(height: 8),
        Text(label, style: vazir(11.5, grey), textAlign: TextAlign.center),
      ],
    );

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: line),
        boxShadow: const [
          BoxShadow(
            color: Color(0x14000000),
            blurRadius: 18,
            offset: Offset(0, 6),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        invoice.title.trim().isEmpty
                            ? 'فاکتور فروش'
                            : invoice.title.trim(),
                        style: vazir(22, navy, weight: FontWeight.w900),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'شماره: ${FaNum.convert(invoice.number)} | تاریخ: ${issued.numeric}'
                        '${due == null ? '' : ' | سررسید: ${due.numeric}'}',
                        style: vazir(11.5, grey),
                      ),
                    ],
                  ),
                ),
                if (logo != null)
                  Image(
                    image: logo,
                    width: 52,
                    height: 52,
                    fit: BoxFit.contain,
                  ),
              ],
            ),
            const SizedBox(height: 12),
            const Divider(color: navy, thickness: 2, height: 2),
            const SizedBox(height: 16),
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: infoBox('اطلاعات فروشنده', [
                      'نام: ${profile.name.isEmpty ? '—' : profile.name}',
                      if (profile.phone.isNotEmpty)
                        'تلفن: ${Fmt.phone(profile.phone)}',
                      if (profile.economicCode.isNotEmpty)
                        'کد اقتصادی: ${FaNum.convert(profile.economicCode)}',
                      if (profile.nationalId.isNotEmpty)
                        'شناسه ملی: ${FaNum.convert(profile.nationalId)}',
                      if (profile.address.isNotEmpty)
                        'نشانی: ${profile.address}',
                    ]),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: infoBox('اطلاعات خریدار', [
                      'نام: ${invoice.customerName.isEmpty ? '—' : invoice.customerName}',
                      if (invoice.customerPhone.isNotEmpty)
                        'تلفن: ${Fmt.phone(invoice.customerPhone)}',
                      if (invoice.customerNationalId.isNotEmpty)
                        'کد ملی: ${FaNum.convert(invoice.customerNationalId)}',
                      if (invoice.customerAddress.isNotEmpty)
                        'نشانی: ${invoice.customerAddress}',
                      if (invoice.staffName.isNotEmpty)
                        'پرسنل: ${invoice.staffName}',
                    ]),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Table(
              border: TableBorder.all(color: line, width: .7),
              columnWidths: const {
                0: FlexColumnWidth(.7),
                1: FlexColumnWidth(3.4),
                2: FlexColumnWidth(1),
                3: FlexColumnWidth(1.6),
                4: FlexColumnWidth(1.6),
              },
              children: [
                TableRow(
                  decoration: const BoxDecoration(color: headBg),
                  children: [
                    cell('ردیف', head: true),
                    cell(
                      'شرح کالا / خدمات',
                      head: true,
                      align: TextAlign.start,
                    ),
                    cell('تعداد', head: true),
                    cell('فی (تومان)', head: true),
                    cell('مبلغ (تومان)', head: true),
                  ],
                ),
                for (var i = 0; i < invoice.items.length; i++)
                  TableRow(
                    children: [
                      cell(FaNum.ofInt(i + 1)),
                      cell(
                        '${invoice.items[i].name} · ${invoice.items[i].unit}',
                        align: TextAlign.start,
                      ),
                      cell(FaNum.convert(amountText(invoice.items[i].qty))),
                      cell(
                        Fmt.money(invoice.items[i].unitPrice, withUnit: false),
                      ),
                      cell(
                        Fmt.money(invoice.items[i].total, withUnit: false),
                        bold: true,
                      ),
                    ],
                  ),
                if (invoice.items.isEmpty)
                  TableRow(
                    children: [
                      cell('—'),
                      cell('ردیفی ثبت نشده است', align: TextAlign.start),
                      cell('—'),
                      cell('—'),
                      cell('—'),
                    ],
                  ),
              ],
            ),
            const SizedBox(height: 16),
            Align(
              alignment: Alignment.centerLeft,
              child: FractionallySizedBox(
                widthFactor: .58,
                child: Container(
                  padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: line),
                  ),
                  child: Column(
                    children: [
                      totalRow('جمع اقلام', invoice.subtotal),
                      if (invoice.itemsDiscount > 0)
                        totalRow('تخفیف اقلام', -invoice.itemsDiscount),
                      if (invoice.totalDiscount > 0)
                        totalRow('تخفیف کلی', -invoice.totalDiscount),
                      if (invoice.itemsTax > 0)
                        totalRow('مالیات اقلام', invoice.itemsTax),
                      if (invoice.invoiceTax > 0)
                        totalRow('مالیات', invoice.invoiceTax),
                      if (invoice.shippingCost > 0)
                        totalRow('هزینه ارسال', invoice.shippingCost),
                      if (invoice.roundingAmount != 0)
                        totalRow('رند شدن', invoice.roundingAmount),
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
              ),
            ),
            const SizedBox(height: 10),
            Text(
              'مبلغ به حروف: ${moneyInWords(invoice.grandTotal)}',
              style: vazir(11.5, ink, weight: FontWeight.w700),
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
                      style: vazir(11, grey),
                    ),
                    if (profile.iban.isNotEmpty) ...[
                      Text('شبا:', style: vazir(11, grey)),
                      LtrText(
                        FaNum.convert(profile.iban),
                        style: vazir(11, grey),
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
                  style: vazir(11, grey),
                ),
              ),
            if (invoice.notes.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  'توضیحات: ${invoice.notes}',
                  style: vazir(11, grey),
                ),
              ),
            const SizedBox(height: 28),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: signBox('نام و امضای فروشنده', seller: true)),
                const SizedBox(width: 28),
                Expanded(child: signBox('نام و امضای خریدار')),
              ],
            ),
            const SizedBox(height: 28),
            const Divider(color: line, height: 1),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(profile.name, style: vazir(10.5, grey)),
                Text(
                  'صفحه ${FaNum.ofInt(1)} از ${FaNum.ofInt(1)}',
                  style: vazir(10.5, grey),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// قالب «رسمی با QR»: لوگو راست، عنوان و نام کسب‌وکار وسط،
  /// تاریخ/سررسید/شماره چپ، خط نارنجی، نوار خاکستری خریدار، جدول
  /// هفت‌ستونه، جدول جمع‌ها سمت چپ، QR فاکتور و QR پرداخت (با شبا)
  /// کنار مبلغ به حروف و امضای فروشنده/خریدار پایین برگه.
  Widget _formalQrSheet() {
    const ink = Color(0xFF222222);
    const grey = Color(0xFF6B7280);
    const line = Color(0xFFD9DEE3);
    const headBg = Color(0xFFF3F4F6);
    const orange = Color(0xFFE9A05B);
    final issued = JalaliDate.fromDateTime(invoice.issuedAt);
    final due = invoice.dueAt == null
        ? null
        : JalaliDate.fromDateTime(invoice.dueAt!);
    final logo = bizImageProvider(profile.logoDataUrl);
    final stamp = bizImageProvider(profile.stampDataUrl);
    final signature = bizImageProvider(profile.signatureDataUrl);
    final vat = invoice.itemsTax + invoice.invoiceTax;
    final discount = invoice.itemsDiscount + invoice.totalDiscount;

    Widget cell(
      String text, {
      bool head = false,
      bool bold = false,
      TextAlign align = TextAlign.center,
    }) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 8),
      child: Text(
        text,
        style: vazir(
          11,
          ink,
          weight: head || bold ? FontWeight.w800 : FontWeight.w400,
        ),
        textAlign: align,
      ),
    );

    Widget qrBox(String data, String caption) => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: line),
          ),
          child: QrImageView(
            data: data,
            size: 72,
            backgroundColor: Colors.white,
          ),
        ),
        const SizedBox(height: 4),
        Text(caption, style: vazir(10.5, grey, weight: FontWeight.w700)),
      ],
    );

    TableRow totalRow(String label, String value, {bool grand = false}) =>
        TableRow(
          decoration: grand ? const BoxDecoration(color: headBg) : null,
          children: [
            cell('$label:', bold: grand),
            cell(value, bold: grand),
          ],
        );

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: line),
        boxShadow: const [
          BoxShadow(
            color: Color(0x14000000),
            blurRadius: 18,
            offset: Offset(0, 6),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 72,
                  height: 72,
                  child: logo != null
                      ? Image(image: logo, fit: BoxFit.contain)
                      : Container(
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(color: line, width: 1.4),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            profile.name.isEmpty
                                ? 'د'
                                : String.fromCharCode(profile.name.runes.first),
                            style: lalezar(28, ink),
                          ),
                        ),
                ),
                Expanded(
                  child: Column(
                    children: [
                      const SizedBox(height: 6),
                      Text(
                        invoice.title.trim().isEmpty
                            ? 'فاکتور فروش'
                            : invoice.title.trim(),
                        style: vazir(20, ink, weight: FontWeight.w900),
                        textAlign: TextAlign.center,
                      ),
                      if (profile.name.isNotEmpty)
                        Text(
                          profile.name,
                          style: vazir(16, ink, weight: FontWeight.w800),
                          textAlign: TextAlign.center,
                        ),
                      if (profile.phone.isNotEmpty ||
                          profile.address.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Text(
                            [
                              if (profile.phone.isNotEmpty)
                                'تلفن: ${Fmt.phone(profile.phone)}',
                              if (profile.address.isNotEmpty) profile.address,
                            ].join(' | '),
                            style: vazir(10.5, grey),
                            textAlign: TextAlign.center,
                          ),
                        ),
                    ],
                  ),
                ),
                SizedBox(
                  width: 150,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'تاریخ ثبت: ${issued.numeric}',
                        style: vazir(11.5, ink, weight: FontWeight.w700),
                      ),
                      Text(
                        'تاریخ سررسید: ${due?.numeric ?? '—'}',
                        style: vazir(11.5, ink, weight: FontWeight.w700),
                      ),
                      Text(
                        'شماره فاکتور: ${FaNum.convert(invoice.number)}',
                        style: vazir(11.5, ink, weight: FontWeight.w700),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            const Divider(color: orange, thickness: 3, height: 3),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: headBg,
                border: Border.all(color: line),
              ),
              child: Wrap(
                spacing: 22,
                runSpacing: 6,
                children: [
                  Text(
                    'خریدار: ${invoice.customerName.isEmpty ? '—' : invoice.customerName}',
                    style: vazir(12, ink, weight: FontWeight.w900),
                  ),
                  if (invoice.customerPhone.isNotEmpty)
                    Text(
                      'موبایل/تلفن: ${Fmt.phone(invoice.customerPhone)}',
                      style: vazir(11.5, ink, weight: FontWeight.w700),
                    ),
                  if (invoice.customerNationalId.isNotEmpty)
                    Text(
                      'کد ملی: ${FaNum.convert(invoice.customerNationalId)}',
                      style: vazir(11.5, ink, weight: FontWeight.w700),
                    ),
                  Text(
                    'آدرس: ${invoice.customerAddress.isEmpty ? '—' : invoice.customerAddress}',
                    style: vazir(11.5, ink, weight: FontWeight.w700),
                  ),
                  if (invoice.staffName.isNotEmpty)
                    Text(
                      'پرسنل: ${invoice.staffName}',
                      style: vazir(11.5, ink, weight: FontWeight.w700),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Table(
              border: TableBorder.all(color: line, width: .7),
              columnWidths: const {
                0: FlexColumnWidth(.6),
                1: FlexColumnWidth(2.6),
                2: FlexColumnWidth(.8),
                3: FlexColumnWidth(1.2),
                4: FlexColumnWidth(1.5),
                5: FlexColumnWidth(1.6),
                6: FlexColumnWidth(1.6),
              },
              children: [
                TableRow(
                  decoration: const BoxDecoration(color: headBg),
                  children: [
                    cell('ردیف', head: true),
                    cell('نام کالا/خدمات', head: true),
                    cell('تعداد', head: true),
                    cell('تخفیف (تومان)', head: true),
                    cell('قیمت واحد (تومان)', head: true),
                    cell('جمع بدون تخفیف (تومان)', head: true),
                    cell('جمع کل (تومان)', head: true),
                  ],
                ),
                for (var i = 0; i < invoice.items.length; i++)
                  TableRow(
                    children: [
                      cell(FaNum.ofInt(i + 1)),
                      cell(
                        invoice.items[i].unit.isEmpty ||
                                invoice.items[i].unit == 'عدد'
                            ? invoice.items[i].name
                            : '${invoice.items[i].name} · ${invoice.items[i].unit}',
                      ),
                      cell(FaNum.convert(amountText(invoice.items[i].qty))),
                      cell(
                        Fmt.money(
                          invoice.items[i].discountAmount,
                          withUnit: false,
                        ),
                      ),
                      cell(
                        Fmt.money(invoice.items[i].unitPrice, withUnit: false),
                      ),
                      cell(Fmt.money(invoice.items[i].gross, withUnit: false)),
                      cell(
                        Fmt.money(invoice.items[i].total, withUnit: false),
                        bold: true,
                      ),
                    ],
                  ),
                if (invoice.items.isEmpty)
                  TableRow(
                    children: [
                      cell('—'),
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
            const SizedBox(height: 16),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  flex: 5,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'مبلغ به حروف: ${moneyInWords(invoice.grandTotal)}',
                        style: vazir(11.5, ink, weight: FontWeight.w700),
                      ),
                      if (profile.bankName.isNotEmpty ||
                          profile.iban.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Wrap(
                            spacing: 6,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(
                                'پرداخت به: ${profile.bankName}',
                                style: vazir(11, grey),
                              ),
                              if (profile.iban.isNotEmpty) ...[
                                Text('شبا:', style: vazir(11, grey)),
                                LtrText(
                                  FaNum.convert(profile.iban),
                                  style: vazir(11, grey),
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
                            style: vazir(11, grey),
                          ),
                        ),
                      if (invoice.notes.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(
                            'توضیحات: ${invoice.notes}',
                            style: vazir(11, grey),
                          ),
                        ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 14,
                        runSpacing: 10,
                        children: [
                          qrBox(invoice.qrData, 'QR فاکتور'),
                          if (profile.iban.isNotEmpty)
                            qrBox(
                              'شبا: ${profile.iban}'
                                  '${profile.bankName.isEmpty ? '' : ' | ${profile.bankName}'}'
                                  '${profile.name.isEmpty ? '' : ' | ${profile.name}'}',
                              'QR پرداخت',
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  flex: 5,
                  child: Table(
                    border: TableBorder.all(color: line, width: .7),
                    columnWidths: const {
                      0: FlexColumnWidth(1.2),
                      1: FlexColumnWidth(1.6),
                    },
                    children: [
                      totalRow(
                        'مجموع',
                        Fmt.money(invoice.subtotal, withUnit: false),
                      ),
                      totalRow('ارزش افزوده', Fmt.money(vat, withUnit: false)),
                      totalRow('تخفیف', Fmt.money(discount, withUnit: false)),
                      if (invoice.shippingCost > 0)
                        totalRow(
                          'هزینه ارسال',
                          Fmt.money(invoice.shippingCost, withUnit: false),
                        ),
                      if (invoice.roundingAmount != 0)
                        totalRow(
                          'رند شدن',
                          Fmt.money(invoice.roundingAmount, withUnit: false),
                        ),
                      totalRow(
                        'مبلغ نهایی',
                        Fmt.money(invoice.grandTotal),
                        grand: true,
                      ),
                      if (invoice.paidAmount > 0)
                        totalRow(
                          'پرداخت‌شده',
                          Fmt.money(invoice.paidAmount, withUnit: false),
                        ),
                      if (invoice.remaining > 0 && invoice.paidAmount > 0)
                        totalRow(
                          'مانده',
                          Fmt.money(invoice.remaining, withUnit: false),
                        ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 28),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    children: [
                      SizedBox(
                        height: 76,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            if (signature != null)
                              Image(
                                image: signature,
                                height: 56,
                                fit: BoxFit.contain,
                              ),
                            if (signature != null && stamp != null)
                              const SizedBox(width: 12),
                            if (stamp != null)
                              Image(
                                image: stamp,
                                height: 76,
                                fit: BoxFit.contain,
                              ),
                          ],
                        ),
                      ),
                      Text(
                        'امضای فروشنده',
                        style: vazir(11.5, ink, weight: FontWeight.w700),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 28),
                Expanded(
                  child: Column(
                    children: [
                      const SizedBox(height: 76),
                      Text(
                        'امضای خریدار',
                        style: vazir(11.5, ink, weight: FontWeight.w700),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 36),
            const Divider(color: ink, height: 1),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(profile.name, style: vazir(10.5, grey)),
                Text(
                  'صفحه ${FaNum.ofInt(1)} از ${FaNum.ofInt(1)}',
                  style: vazir(10.5, grey),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// قالب‌های «عمومی» و «رنگی»: نام کسب‌وکار و مشخصات فاکتور بالا،
  /// باکس فروشنده/خریدار، جدول ردیف‌ها با زیرخط محاسبه، پرداخت‌ها و
  /// اطلاعات پرداخت و مانده و توضیحات و QR سمت راست، جمع‌ها سمت چپ،
  /// امضای فروشنده و مهر فروشگاه و پیام تشکر پایین برگه.
  /// نسخهٔ رنگی سربرگ و سرجدول سبزآبی و ردیف‌های یکی‌درمیان روشن دارد.
  Widget _generalSheet({required bool color}) {
    const ink = Color(0xFF222222);
    const grey = Color(0xFF6B7280);
    const line = Color(0xFFD9DEE3);
    const teal = Color(0xFF0E7569);
    const tealSoft = Color(0xFFE7F2F0);
    final accent = color ? teal : ink;
    final issued = JalaliDate.fromDateTime(invoice.issuedAt);
    final due = invoice.dueAt == null
        ? null
        : JalaliDate.fromDateTime(invoice.dueAt!);
    final logo = bizImageProvider(profile.logoDataUrl);
    final stamp = bizImageProvider(profile.stampDataUrl);
    final signature = bizImageProvider(profile.signatureDataUrl);
    final vat = invoice.itemsTax + invoice.invoiceTax;
    final discount = invoice.itemsDiscount + invoice.totalDiscount;
    final afterTax = invoice.grandTotal - invoice.shippingCost;

    Widget cell(
      String text, {
      bool head = false,
      bool bold = false,
      TextAlign align = TextAlign.center,
    }) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
      child: Text(
        text,
        style: vazir(
          11.5,
          head && color ? Colors.white : ink,
          weight: head || bold ? FontWeight.w800 : FontWeight.w400,
        ),
        textAlign: align,
      ),
    );

    Widget partyBox(String label, String name, List<String> lines) => Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: color ? tealSoft : Colors.white,
        border: Border.all(color: line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: vazir(10.5, grey)),
          const SizedBox(height: 2),
          Text(
            name.isEmpty ? '—' : name,
            style: vazir(13.5, ink, weight: FontWeight.w900),
          ),
          for (final l in lines)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(l, style: vazir(11.5, ink)),
            ),
        ],
      ),
    );

    Widget totalRow(String label, num value, {bool grand = false}) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: grand && color ? teal : null,
        border: Border(
          bottom: BorderSide(
            color: grand ? ink : line,
            width: grand ? 1.4 : .7,
          ),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: vazir(
                grand ? 12.5 : 11.5,
                grand && color ? Colors.white : ink,
                weight: grand ? FontWeight.w900 : FontWeight.w500,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              Fmt.money(value),
              style: vazir(
                grand ? 12.5 : 11.5,
                grand && color ? Colors.white : ink,
                weight: FontWeight.w900,
              ),
              textAlign: TextAlign.end,
            ),
          ),
        ],
      ),
    );

    Widget sideTitle(String text) => Padding(
      padding: const EdgeInsets.only(top: 14, bottom: 4),
      child: Text(text, style: vazir(12, ink, weight: FontWeight.w900)),
    );

    final header = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (logo != null) ...[
          Image(image: logo, width: 48, height: 48, fit: BoxFit.contain),
          const SizedBox(width: 12),
        ],
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                profile.name.isEmpty ? 'نام کسب‌وکار' : profile.name,
                style: vazir(
                  19,
                  color ? Colors.white : ink,
                  weight: FontWeight.w900,
                ),
              ),
              if (profile.address.isNotEmpty)
                Text(
                  profile.address,
                  style: vazir(
                    11.5,
                    color ? Colors.white.withValues(alpha: .85) : grey,
                  ),
                ),
            ],
          ),
        ),
        SizedBox(
          width: 190,
          child: Column(
            children: [
              for (final (label, value) in [
                ('شماره فاکتور', FaNum.convert(invoice.number)),
                ('تاریخ', issued.long),
                (
                  'تسویه',
                  due == null
                      ? '—'
                      : (invoice.settlementDays != null
                            ? '${FaNum.ofInt(invoice.settlementDays!)} روز'
                            : due.long),
                ),
              ])
                Padding(
                  padding: const EdgeInsets.only(bottom: 3),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        label,
                        style: vazir(
                          11,
                          color ? Colors.white.withValues(alpha: .8) : grey,
                        ),
                      ),
                      Text(
                        value,
                        style: vazir(
                          11.5,
                          color ? Colors.white : ink,
                          weight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: line),
        boxShadow: const [
          BoxShadow(
            color: Color(0x14000000),
            blurRadius: 18,
            offset: Offset(0, 6),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (color)
              Container(
                padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
                decoration: BoxDecoration(
                  color: teal,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: header,
              )
            else
              header,
            const SizedBox(height: 16),
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: partyBox('فروشنده', profile.name, [
                      if (profile.address.isNotEmpty)
                        'آدرس: ${profile.address}',
                      if (profile.phone.isNotEmpty)
                        'تلفن: ${Fmt.phone(profile.phone)}',
                      if (profile.economicCode.isNotEmpty)
                        'کد اقتصادی: ${FaNum.convert(profile.economicCode)}',
                      if (profile.nationalId.isNotEmpty)
                        'شناسه ملی: ${FaNum.convert(profile.nationalId)}',
                    ]),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: partyBox('خریدار', invoice.customerName, [
                      if (invoice.customerPhone.isNotEmpty)
                        'تلفن: ${Fmt.phone(invoice.customerPhone)}',
                      if (invoice.customerNationalId.isNotEmpty)
                        'کد ملی: ${FaNum.convert(invoice.customerNationalId)}',
                      if (invoice.customerAddress.isNotEmpty)
                        'آدرس: ${invoice.customerAddress}',
                      if (invoice.staffName.isNotEmpty)
                        'پرسنل: ${invoice.staffName}',
                    ]),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Table(
              border: TableBorder.all(color: line, width: .7),
              columnWidths: const {
                0: FlexColumnWidth(.6),
                1: FlexColumnWidth(3.2),
                2: FlexColumnWidth(1.1),
                3: FlexColumnWidth(1.6),
                4: FlexColumnWidth(1.2),
                5: FlexColumnWidth(1.5),
              },
              children: [
                TableRow(
                  decoration: BoxDecoration(
                    color: color ? teal : Colors.white,
                    border: Border(
                      bottom: BorderSide(color: accent, width: 1.6),
                    ),
                  ),
                  children: [
                    cell('ردیف', head: true),
                    cell('شرح کالا', head: true, align: TextAlign.start),
                    cell('تعداد', head: true),
                    cell('قیمت واحد (تومان)', head: true),
                    cell('تخفیف', head: true),
                    cell('مبلغ', head: true),
                  ],
                ),
                for (var i = 0; i < invoice.items.length; i++)
                  TableRow(
                    decoration: color && i.isOdd
                        ? const BoxDecoration(color: tealSoft)
                        : null,
                    children: [
                      cell(FaNum.ofInt(i + 1)),
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 7,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              invoice.items[i].name,
                              style: vazir(12, ink, weight: FontWeight.w700),
                            ),
                            Text(
                              '${FaNum.convert(amountText(invoice.items[i].qty))} ${invoice.items[i].unit} × ${Fmt.money(invoice.items[i].unitPrice, withUnit: false)}',
                              style: vazir(10.5, grey),
                            ),
                          ],
                        ),
                      ),
                      cell(
                        '${FaNum.convert(amountText(invoice.items[i].qty))} ${invoice.items[i].unit}',
                      ),
                      cell(
                        Fmt.money(invoice.items[i].unitPrice, withUnit: false),
                      ),
                      cell(
                        invoice.items[i].discountAmount > 0
                            ? Fmt.money(
                                invoice.items[i].discountAmount,
                                withUnit: false,
                              )
                            : '—',
                      ),
                      cell(
                        Fmt.money(invoice.items[i].taxable, withUnit: false),
                        bold: true,
                      ),
                    ],
                  ),
                if (invoice.items.isEmpty)
                  TableRow(
                    children: [
                      cell('—'),
                      cell('ردیفی ثبت نشده است', align: TextAlign.start),
                      cell('—'),
                      cell('—'),
                      cell('—'),
                      cell('—'),
                    ],
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  flex: 5,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (invoice.payments.isNotEmpty) ...[
                        sideTitle('پرداخت‌ها'),
                        Table(
                          border: TableBorder.all(color: line, width: .7),
                          columnWidths: const {
                            0: FlexColumnWidth(1.4),
                            1: FlexColumnWidth(1.2),
                            2: FlexColumnWidth(1.6),
                          },
                          children: [
                            for (final p in invoice.payments)
                              TableRow(
                                children: [
                                  cell(JalaliDate.fromDateTime(p.date).long),
                                  cell(p.method),
                                  cell(Fmt.money(p.amount)),
                                ],
                              ),
                          ],
                        ),
                      ],
                      if (profile.bankName.isNotEmpty ||
                          profile.iban.isNotEmpty) ...[
                        sideTitle('اطلاعات پرداخت'),
                        if (profile.bankName.isNotEmpty)
                          Text(profile.bankName, style: vazir(11.5, ink)),
                        if (profile.iban.isNotEmpty)
                          Wrap(
                            spacing: 6,
                            children: [
                              Text('شبا:', style: vazir(11.5, ink)),
                              LtrText(
                                FaNum.convert(profile.iban),
                                style: vazir(11.5, ink),
                              ),
                            ],
                          ),
                      ],
                      sideTitle('مانده حساب مشتری'),
                      Text(
                        Fmt.money(invoice.remaining),
                        style: vazir(11.5, ink),
                      ),
                      if (invoice.notes.isNotEmpty ||
                          invoice.paymentTerms.isNotEmpty) ...[
                        sideTitle('توضیحات'),
                        if (invoice.notes.isNotEmpty)
                          Text(invoice.notes, style: vazir(11.5, grey)),
                        if (invoice.paymentTerms.isNotEmpty)
                          Text(
                            'شرایط پرداخت: ${invoice.paymentTerms}',
                            style: vazir(11.5, grey),
                          ),
                      ],
                      const SizedBox(height: 14),
                      Align(
                        alignment: Alignment.centerRight,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              padding: const EdgeInsets.all(6),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: line),
                              ),
                              child: QrImageView(
                                data: invoice.qrData,
                                size: 72,
                                backgroundColor: Colors.white,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'QR فاکتور',
                              style: vazir(10.5, grey, weight: FontWeight.w700),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 20),
                Expanded(
                  flex: 5,
                  child: Column(
                    children: [
                      totalRow('جمع اقلام', invoice.subtotal),
                      totalRow('تخفیف اقلام', -discount),
                      totalRow('مالیات', vat),
                      totalRow('جمع پس از مالیات', afterTax),
                      if (invoice.shippingCost > 0)
                        totalRow('هزینه ارسال', invoice.shippingCost),
                      if (invoice.roundingAmount != 0)
                        totalRow('رند شدن', invoice.roundingAmount),
                      totalRow(
                        'مبلغ قابل پرداخت',
                        invoice.grandTotal,
                        grand: true,
                      ),
                      totalRow('پرداخت‌شده', invoice.paidAmount),
                      totalRow('مانده', invoice.remaining),
                      Padding(
                        padding: const EdgeInsets.only(top: 10),
                        child: Text(
                          'مبلغ به حروف: ${moneyInWords(invoice.grandTotal)}',
                          style: vazir(11, ink, weight: FontWeight.w700),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 36),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    children: [
                      SizedBox(
                        height: 64,
                        child: signature == null
                            ? null
                            : Image(
                                image: signature,
                                height: 56,
                                fit: BoxFit.contain,
                              ),
                      ),
                      const Divider(color: line, height: 1),
                      const SizedBox(height: 8),
                      Text('امضای فروشنده', style: vazir(11, grey)),
                    ],
                  ),
                ),
                const SizedBox(width: 28),
                Expanded(
                  child: Column(
                    children: [
                      SizedBox(
                        height: 64,
                        child: stamp == null
                            ? null
                            : Image(
                                image: stamp,
                                height: 64,
                                fit: BoxFit.contain,
                              ),
                      ),
                      const Divider(color: line, height: 1),
                      const SizedBox(height: 8),
                      Text('مهر فروشگاه', style: vazir(11, grey)),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 28),
            Text(
              'از خرید شما سپاسگزاریم',
              style: vazir(11.5, grey),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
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
