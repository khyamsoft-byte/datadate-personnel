import 'dart:async';
import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:provider/provider.dart';
import '../../core/widgets/animated_search_border.dart';

import '../../app/theme/app_palette.dart';
import '../../core/utils/fa_num.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/jalali.dart';
import 'business_models.dart';
import 'business_provider.dart';
import 'customers_page.dart' show showCustomerFormDialog;
import 'invoice_letterhead.dart';
import 'invoice_pdf.dart';
import '../../core/widgets/jalali_picker.dart';
import 'widgets.dart';

Color quotationStatusColor(BuildContext context, QuotationStatus status) {
  final pal = context.pal;
  return switch (status) {
    QuotationStatus.draft => pal.textMuted,
    QuotationStatus.sent => pal.warning,
    QuotationStatus.accepted => pal.success,
    QuotationStatus.rejected => pal.danger,
    QuotationStatus.expired => pal.danger,
  };
}

/// پیش‌فاکتورها: جستجو/فیلتر، تبدیل یک‌ضربه‌ای به فاکتور.
class QuotationsPage extends StatefulWidget {
  const QuotationsPage({super.key, this.autoAdd = false});
  final bool autoAdd;

  @override
  State<QuotationsPage> createState() => _QuotationsPageState();
}

class _QuotationsPageState extends State<QuotationsPage> {
  @override
  void initState() {
    super.initState();
    if (widget.autoAdd)
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => Navigator.of(
          context,
        ).push(MaterialPageRoute(builder: (_) => const QuotationFormPage())),
      );
  }

  String _query = '';

  Timer? _searchDebounce;

  void _onQueryChanged(String value) {
    _searchDebounce?.cancel();
    final query = value.trim();
    if (query.isEmpty) {
      if (_query.isNotEmpty) setState(() => _query = '');
      return;
    }
    _searchDebounce = Timer(const Duration(milliseconds: 250), () {
      if (mounted) setState(() => _query = query);
    });
  }

  QuotationStatus? _status;

  @override
  void dispose() {
    _searchDebounce?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final provider = context.watch<BusinessSuiteProvider>();
    final visible = provider.quotations.where((q) {
      if (_status != null && q.effectiveStatus != _status) return false;
      if (_query.isEmpty) return true;
      return q.customerName.contains(_query) || q.number.contains(_query);
    }).toList();
    final total = visible.fold<num>(0, (s, q) => s + q.grandTotal);

    return BizScaffold(
      title: 'پیش‌فاکتورها',
      body: !provider.loaded
          ? const BizSkeletonList()
          : CustomScrollView(
              slivers: [
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                  sliver: SliverList.list(
                    children: [
                      BizHero(
                        title: '${FaNum.ofInt(visible.length)} پیش‌فاکتور',
                        subtitle: 'جمع مبالغ: ${Fmt.money(total)}',
                        trailing: const Biz3dIcon('invoice', size: 80),
                      ),
                      const SizedBox(height: 14),
                      AnimatedSearchBottomBorder(
                        child: TextField(
                          onChanged: _onQueryChanged,
                          style: vazir(14, pal.textPrimary),
                          decoration: InputDecoration(
                            hintText: 'جستجو: مشتری یا شماره پیش‌فاکتور',
                            hintStyle: vazir(13, pal.textMuted),
                            prefixIcon: HugeIcon(
                              icon: HugeIcons.strokeRoundedSearch01,
                              color: pal.textMuted,
                              size: 20,
                            ),
                            filled: true,
                            fillColor: pal.surface,
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          BizChip(
                            label: 'همه',
                            color: pal.textSecondary,
                            selected: _status == null,
                            onTap: () => setState(() => _status = null),
                          ),
                          for (final s in QuotationStatus.values)
                            BizChip(
                              label: s.label,
                              color: quotationStatusColor(context, s),
                              selected: _status == s,
                              onTap: () => setState(() => _status = s),
                            ),
                        ],
                      ),
                      const SizedBox(height: 14),
                    ],
                  ),
                ),
                if (visible.isEmpty)
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 96),
                    sliver: SliverToBoxAdapter(
                      child: BizEmptyState(
                        icon3d: 'invoice',
                        title: provider.quotations.isEmpty
                            ? 'هنوز پیش‌فاکتوری ثبت نشده'
                            : 'پیش‌فاکتوری پیدا نشد',
                        message: provider.quotations.isEmpty
                            ? 'برای مشتری پیش‌فاکتور صادر کنید و با یک ضربه به فاکتور تبدیلش کنید.'
                            : 'فیلتر یا جستجو را تغییر دهید.',
                        actionLabel: provider.quotations.isEmpty
                            ? 'صدور پیش‌فاکتور'
                            : null,
                        onAction: provider.quotations.isEmpty
                            ? () => Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => const QuotationFormPage(),
                                ),
                              )
                            : null,
                      ),
                    ),
                  )
                else
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 96),
                    sliver: SliverList.builder(
                      itemCount: visible.length,
                      itemBuilder: (context, i) => Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: StaggeredEntrance(
                          index: i,
                          child: _card(visible[i], provider),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
    );
  }

  Widget _card(Quotation q, BusinessSuiteProvider provider) {
    final pal = context.pal;
    final status = q.effectiveStatus;
    return PressableScale(
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => QuotationFormPage(quotationId: q.id)),
      ),
      child: BizCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        q.customerName,
                        style: vazir(
                          15,
                          pal.textPrimary,
                          weight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        'شماره ${FaNum.convert(q.number)} | صدور ${JalaliDate.fromDateTime(q.issuedAt).numeric}'
                        '${q.validUntil == null ? '' : ' | اعتبار تا ${JalaliDate.fromDateTime(q.validUntil!).numeric}'}',
                        style: vazir(12, pal.textSecondary),
                      ),
                    ],
                  ),
                ),
                BizChip(
                  label: status.label,
                  color: quotationStatusColor(context, status),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(Fmt.money(q.grandTotal), style: lalezar(17, pal.textPrimary)),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (q.convertedInvoiceId == null)
                  BizButton(
                    label: 'تبدیل به فاکتور',
                    icon: HugeIcons.strokeRoundedInvoice,
                    onPressed: () async {
                      final invoice = await provider.convertQuotationToInvoice(
                        q.id,
                      );
                      if (mounted) {
                        showBizSnack(
                          context,
                          'فاکتور ${FaNum.convert(invoice.number)} برای ${q.customerName} ساخته شد.',
                        );
                      }
                    },
                  ),
                BizChip(
                  label: 'اشتراک PDF',
                  color: BizColors.limeDeep,
                  onTap: () => shareInvoicePdf(
                    q.toInvoiceView(),
                    provider.profile,
                    settings: provider.appSettings,
                    customerBalance: provider.customerBalanceForInvoice(
                      q.toInvoiceView(),
                    ),
                    itemBarcodes: provider.itemBarcodesFor(q.toInvoiceView()),
                  ),
                ),
                BizChip(
                  label: 'چاپ',
                  color: BizColors.limeDeep,
                  onTap: () => printInvoicePdf(
                    q.toInvoiceView(),
                    provider.profile,
                    settings: provider.appSettings,
                    customerBalance: provider.customerBalanceForInvoice(
                      q.toInvoiceView(),
                    ),
                    itemBarcodes: provider.itemBarcodesFor(q.toInvoiceView()),
                  ),
                ),
                BizChip(
                  label: 'حذف',
                  color: pal.danger,
                  onTap: () => provider.deleteQuotation(q.id),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _QItemDraft {
  _QItemDraft([InvoiceItem? item])
    : id = item?.id ?? BusinessSuiteProvider.newId(),
      inventoryItemId = item?.inventoryItemId,
      name = TextEditingController(text: item?.name ?? ''),
      qty = TextEditingController(text: amountText(item?.qty ?? 1)),
      unit = TextEditingController(text: item?.unit ?? 'عدد'),
      price = TextEditingController(text: amountText(item?.unitPrice ?? 0)),
      discount = TextEditingController(
        text: amountText(item?.discountPercent ?? 0),
      ),
      tax = TextEditingController(text: amountText(item?.taxPercent ?? 0));

  final String id;
  String? inventoryItemId;
  final TextEditingController name, qty, unit, price, discount, tax;

  InvoiceItem toItem() => InvoiceItem(
    id: id,
    name: name.text.trim(),
    qty: parseAmount(qty.text).toDouble(),
    unit: unit.text.trim().isEmpty ? 'عدد' : unit.text.trim(),
    unitPrice: parseAmount(price.text),
    discountPercent: parseAmount(discount.text),
    taxPercent: parseAmount(tax.text),
    inventoryItemId: inventoryItemId,
  );

  void dispose() {
    for (final c in [name, qty, unit, price, discount, tax]) {
      c.dispose();
    }
  }
}

/// ساخت/ویرایش پیش‌فاکتور با همان سربرگ‌های فاکتور و پیش‌نمایش زنده.
class QuotationFormPage extends StatefulWidget {
  const QuotationFormPage({
    super.key,
    this.quotationId,
    this.initialCustomerId,
  });

  final String? quotationId;
  final String? initialCustomerId;

  @override
  State<QuotationFormPage> createState() => _QuotationFormPageState();
}

class _QuotationFormPageState extends State<QuotationFormPage> {
  final _number = TextEditingController();
  final _notes = TextEditingController();
  final _totalDiscount = TextEditingController(text: '0');
  final List<_QItemDraft> _items = [];
  String? _customerId;
  QuotationStatus _status = QuotationStatus.draft;
  LetterheadTemplate _letterhead = LetterheadTemplate.minimal;
  DateTime _issuedAt = DateTime.now();
  DateTime? _validUntil;
  bool _init = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_init) return;
    _init = true;
    final provider = context.read<BusinessSuiteProvider>();
    final src = widget.quotationId == null
        ? null
        : provider.quotationById(widget.quotationId!);
    _letterhead = src?.letterhead ?? provider.profile.defaultLetterhead;
    if (src == null) {
      _number.text = provider.nextQuotationNumber();
      _customerId = widget.initialCustomerId;
      _validUntil = DateTime.now().add(const Duration(days: 14));
      _items.add(_QItemDraft());
    } else {
      _number.text = src.number;
      _notes.text = src.notes;
      _totalDiscount.text = amountText(src.totalDiscount);
      _customerId = src.customerId.isEmpty ? null : src.customerId;
      _status = src.status;
      _issuedAt = src.issuedAt;
      _validUntil = src.validUntil;
      _items.addAll(src.items.map(_QItemDraft.new));
      if (_items.isEmpty) _items.add(_QItemDraft());
    }
  }

  @override
  void dispose() {
    _number.dispose();
    _notes.dispose();
    _totalDiscount.dispose();
    for (final item in _items) {
      item.dispose();
    }
    super.dispose();
  }

  Quotation _draft(BusinessSuiteProvider provider) {
    final customer = provider.customerById(_customerId);
    final existing = widget.quotationId == null
        ? null
        : provider.quotationById(widget.quotationId!);
    return Quotation(
      id: existing?.id ?? BusinessSuiteProvider.newId(),
      number: _number.text.trim(),
      customerId: _customerId ?? '',
      customerName: customer?.name ?? existing?.customerName ?? '',
      customerPhone: customer?.phone ?? '',
      customerAddress: customer?.address ?? '',
      items: _items
          .map(
            (i) => i.toItem().copyWith(
              discountPercent: provider.invoiceSettings.enableRowDiscount
                  ? i.toItem().discountPercent
                  : 0,
              taxPercent: provider.invoiceSettings.enableRowTax
                  ? i.toItem().taxPercent
                  : 0,
            ),
          )
          .toList(),
      totalDiscount: parseAmount(_totalDiscount.text),
      notes: _notes.text.trim(),
      status: _status,
      issuedAt: _issuedAt,
      validUntil: _validUntil,
      letterhead: _letterhead,
      convertedInvoiceId: existing?.convertedInvoiceId,
      createdAt: existing?.createdAt,
    );
  }

  Future<Quotation?> _save() async {
    final provider = context.read<BusinessSuiteProvider>();
    final draft = _draft(provider);
    String? error;
    if (draft.customerId.isEmpty) {
      error = 'ابتدا مشتری را انتخاب کنید یا مشتری جدید بسازید.';
    } else if (draft.number.isEmpty) {
      error = 'شماره پیش‌فاکتور را وارد کنید.';
    } else if (draft.items.isEmpty ||
        draft.items.any((i) => i.name.isEmpty || i.qty <= 0)) {
      error = 'همه ردیف‌ها باید نام و تعداد معتبر داشته باشند.';
    } else if (draft.validUntil != null &&
        draft.validUntil!.isBefore(draft.issuedAt)) {
      error = 'تاریخ اعتبار نمی‌تواند قبل از صدور باشد.';
    }
    if (error != null) {
      showBizSnack(context, error, error: true);
      return null;
    }
    await provider.updateQuotation(draft);
    if (mounted) showBizSnack(context, 'پیش‌فاکتور ذخیره شد.');
    return draft;
  }

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final provider = context.watch<BusinessSuiteProvider>();
    final draft = _draft(provider);

    return BizScaffold(
      title: widget.quotationId == null
          ? 'پیش‌فاکتور جدید'
          : 'ویرایش پیش‌فاکتور',
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
        children: [
          BizHero(
            title: 'مبلغ پیش‌فاکتور',
            subtitle: moneyInWords(draft.grandTotal),
            trailing: const Biz3dIcon('invoice', size: 72),
            child: CounterText(
              value: draft.grandTotal,
              money: true,
              style: lalezar(28, BizColors.lime),
            ),
          ),
          const SectionTitle('مشتری و مشخصات'),
          DropdownButtonFormField<String?>(
            initialValue: _customerId,
            decoration: _decoration('انتخاب مشتری (الزامی)'),
            style: vazir(14, pal.textPrimary),
            items: [
              const DropdownMenuItem<String?>(
                value: null,
                child: Text('— انتخاب مشتری —'),
              ),
              for (final c in provider.customers)
                DropdownMenuItem<String?>(
                  value: c.id,
                  child: Text(
                    c.phone.isEmpty ? c.name : '${c.name} — ${c.phone}',
                  ),
                ),
            ],
            onChanged: (v) => setState(() => _customerId = v),
          ),
          const SizedBox(height: 10),
          BizButton(
            label: 'ساخت سریع مشتری جدید',
            icon: HugeIcons.strokeRoundedUserAdd01,
            dark: true,
            expand: true,
            onPressed: () async {
              final customer = await showCustomerFormDialog(context);
              if (customer != null && mounted) {
                setState(() => _customerId = customer.id);
              }
            },
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: BizTextField(
                  controller: _number,
                  label: 'شماره پیش‌فاکتور',
                  onChanged: (_) => setState(() {}),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: BizButton(
                  label: _validUntil == null
                      ? 'اعتبار تا: تعیین نشده'
                      : 'اعتبار تا ${JalaliDate.fromDateTime(_validUntil!).long}',
                  icon: HugeIcons.strokeRoundedCalendar03,
                  expand: true,
                  onPressed: () async {
                    final picked = await showJalaliDateTimePicker(
                      context,
                      initial:
                          _validUntil ??
                          DateTime.now().add(const Duration(days: 14)),
                      first: DateTime(2020),
                      last: DateTime(2100),
                      title: 'تاریخ اعتبار پیش‌فاکتور',
                    );
                    if (picked != null && mounted) {
                      setState(() => _validUntil = picked);
                    }
                  },
                ),
              ),
            ],
          ),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final s in QuotationStatus.values)
                BizChip(
                  label: s.label,
                  color: quotationStatusColor(context, s),
                  selected: _status == s,
                  onTap: () => setState(() => _status = s),
                ),
            ],
          ),
          SectionTitle(
            'اقلام',
            action: BizButton(
              label: 'افزودن ردیف',
              icon: HugeIcons.strokeRoundedAdd01,
              onPressed: () => setState(() => _items.add(_QItemDraft())),
            ),
          ),
          for (var i = 0; i < _items.length; i++) _itemCard(i, provider),
          BizTextField(
            controller: _totalDiscount,
            label: 'تخفیف کلی',
            suffix: 'تومان',
            keyboardType: TextInputType.number,
            onChanged: (_) => setState(() {}),
          ),
          BizTextField(
            controller: _notes,
            label: 'توضیحات',
            maxLines: 2,
            onChanged: (_) => setState(() {}),
          ),
          const SectionTitle('سربرگ و پیش‌نمایش'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final t in LetterheadTemplate.values)
                BizChip(
                  label: t.label,
                  color: BizColors.limeDeep,
                  selected: _letterhead == t,
                  onTap: () => setState(() => _letterhead = t),
                ),
            ],
          ),
          const SizedBox(height: 14),
          InvoicePreview(
            invoice: draft.toInvoiceView(),
            profile: provider.profile,
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: BizButton(
                  label: 'ذخیره پیش‌فاکتور',
                  icon: HugeIcons.strokeRoundedTick02,
                  expand: true,
                  onPressed: () async {
                    final saved = await _save();
                    if (saved != null && mounted) Navigator.of(context).pop();
                  },
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: BizButton(
                  label: 'PDF و اشتراک',
                  icon: HugeIcons.strokeRoundedPdf01,
                  dark: true,
                  expand: true,
                  onPressed: () async {
                    final saved = await _save();
                    if (saved != null) {
                      await shareInvoicePdf(
                        saved.toInvoiceView(),
                        provider.profile,
                        settings: provider.appSettings,
                        customerBalance: provider.customerBalanceForInvoice(
                          saved.toInvoiceView(),
                        ),
                        itemBarcodes: provider.itemBarcodesFor(
                          saved.toInvoiceView(),
                        ),
                      );
                    }
                  },
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  InputDecoration _decoration(String label) {
    final pal = context.pal;
    return InputDecoration(
      labelText: label,
      labelStyle: vazir(13, pal.textSecondary),
      filled: true,
      fillColor: pal.surface,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: pal.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: pal.border),
      ),
    );
  }

  Widget _itemCard(int index, BusinessSuiteProvider provider) {
    final pal = context.pal;
    final item = _items[index];
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: BizCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'ردیف ${FaNum.ofInt(index + 1)}',
                    style: lalezar(15, pal.textPrimary),
                  ),
                ),
                Text(
                  Fmt.money(item.toItem().total),
                  style: vazir(13, BizColors.limeDeep, weight: FontWeight.w900),
                ),
                if (_items.length > 1)
                  IconButton(
                    tooltip: 'حذف ردیف',
                    onPressed: () => setState(() {
                      _items.removeAt(index).dispose();
                    }),
                    icon: HugeIcon(
                      icon: HugeIcons.strokeRoundedDelete02,
                      color: pal.danger,
                      size: 19,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            BizTextField(
              controller: item.name,
              label: 'نام کالا/خدمت *',
              onChanged: (_) => setState(() {}),
            ),
            if (provider.inventory.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: DropdownButtonFormField<String?>(
                  initialValue: item.inventoryItemId,
                  decoration: _decoration('کالای انبار مرتبط (اختیاری)'),
                  style: vazir(13.5, pal.textPrimary),
                  items: [
                    const DropdownMenuItem<String?>(
                      value: null,
                      child: Text('بدون ارتباط با انبار'),
                    ),
                    for (final stock in provider.inventory)
                      DropdownMenuItem<String?>(
                        value: stock.id,
                        child: Text(stock.name),
                      ),
                  ],
                  onChanged: (v) => setState(() => item.inventoryItemId = v),
                ),
              ),
            Row(
              children: [
                Expanded(
                  child: BizTextField(
                    controller: item.qty,
                    label: 'تعداد',
                    keyboardType: TextInputType.number,
                    onChanged: (_) => setState(() {}),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: BizTextField(
                    controller: item.unit,
                    label: 'واحد',
                    onChanged: (_) => setState(() {}),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 2,
                  child: BizTextField(
                    controller: item.price,
                    label: 'قیمت واحد',
                    suffix: 'تومان',
                    keyboardType: TextInputType.number,
                    onChanged: (_) => setState(() {}),
                  ),
                ),
              ],
            ),
            if (provider.invoiceSettings.enableRowDiscount ||
                provider.invoiceSettings.enableRowTax)
              Row(
                children: [
                  if (provider.invoiceSettings.enableRowDiscount)
                    Expanded(
                      child: BizTextField(
                        controller: item.discount,
                        label: 'تخفیف',
                        suffix: '٪',
                        keyboardType: TextInputType.number,
                        onChanged: (_) => setState(() {}),
                      ),
                    ),
                  if (provider.invoiceSettings.enableRowDiscount &&
                      provider.invoiceSettings.enableRowTax)
                    const SizedBox(width: 10),
                  if (provider.invoiceSettings.enableRowTax)
                    Expanded(
                      child: BizTextField(
                        controller: item.tax,
                        label: 'مالیات',
                        suffix: '٪',
                        keyboardType: TextInputType.number,
                        onChanged: (_) => setState(() {}),
                      ),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
