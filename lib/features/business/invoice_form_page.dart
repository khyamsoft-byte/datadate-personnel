import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:provider/provider.dart';

import '../../app/theme/app_palette.dart';
import '../../core/utils/fa_num.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/jalali.dart';
import '../../data/mock/app_database.dart';
import 'business_models.dart';
import 'business_provider.dart';
import 'invoice_letterhead.dart';
import 'invoice_pdf.dart';
import 'invoices_page.dart' show invoiceStatusColor;
import 'widgets.dart';

class _ItemDraft {
  _ItemDraft([InvoiceItem? item])
    : id = item?.id ?? BusinessSuiteProvider.newId(),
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
  );

  void dispose() {
    for (final c in [name, qty, unit, price, discount, tax]) {
      c.dispose();
    }
  }
}

/// ساخت/ویرایش فاکتور با پیش‌نمایش زنده سربرگ، PDF، چاپ و تاریخچه پرداخت.
class InvoiceFormPage extends StatefulWidget {
  const InvoiceFormPage({
    super.key,
    this.invoiceId,
    this.initial,
    this.initialCustomerId,
  });

  final String? invoiceId;

  /// پیش‌نویس آماده (مثلاً ساخته‌شده توسط دستیار هوش مصنوعی).
  final Invoice? initial;

  /// مشتری از پیش انتخاب‌شده (از صفحه مشتری).
  final String? initialCustomerId;

  @override
  State<InvoiceFormPage> createState() => _InvoiceFormPageState();
}

class _InvoiceFormPageState extends State<InvoiceFormPage> {
  final _number = TextEditingController();
  final _customer = TextEditingController();
  final _phone = TextEditingController();
  final _address = TextEditingController();
  final _national = TextEditingController();
  final _totalDiscount = TextEditingController(text: '0');
  final _shipping = TextEditingController(text: '0');
  final _notes = TextEditingController();
  final _terms = TextEditingController();
  final List<_ItemDraft> _items = [];
  String? _staffId;
  String? _customerId;
  String? _projectId;
  InvoiceStatus _status = InvoiceStatus.unpaid;
  LetterheadTemplate _letterhead = LetterheadTemplate.minimal;
  DateTime _issuedAt = DateTime.now();
  DateTime? _dueAt;
  bool _showPreview = true;
  bool _init = false;
  String? _savedId;

  Invoice? get _existing {
    final id = _savedId ?? widget.invoiceId;
    if (id == null) return null;
    return context.read<BusinessSuiteProvider>().invoiceById(id);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_init) return;
    _init = true;
    final provider = context.read<BusinessSuiteProvider>();
    final src =
        widget.initial ??
        (widget.invoiceId == null
            ? null
            : provider.invoiceById(widget.invoiceId!));
    _letterhead = src?.letterhead ?? provider.profile.defaultLetterhead;
    if (src == null) {
      _number.text = provider.nextInvoiceNumber();
      _items.add(_ItemDraft());
      final preset = provider.customerById(widget.initialCustomerId);
      if (preset != null) {
        _customerId = preset.id;
        _customer.text = preset.name;
        _phone.text = preset.phone;
        _address.text = preset.address;
        _national.text = preset.nationalId;
      }
    } else {
      _number.text = src.number;
      _customer.text = src.customerName;
      _phone.text = src.customerPhone;
      _address.text = src.customerAddress;
      _national.text = src.customerNationalId;
      _totalDiscount.text = amountText(src.totalDiscount);
      _shipping.text = amountText(src.shippingCost);
      _notes.text = src.notes;
      _terms.text = src.paymentTerms;
      _staffId = src.staffId;
      _customerId = src.customerId.isEmpty
          ? widget.initialCustomerId
          : src.customerId;
      _projectId = src.projectId;
      _status = src.status;
      _issuedAt = src.issuedAt;
      _dueAt = src.dueAt;
      _items.addAll(src.items.map(_ItemDraft.new));
      if (_items.isEmpty) _items.add(_ItemDraft());
    }
  }

  @override
  void dispose() {
    for (final c in [
      _number,
      _customer,
      _phone,
      _address,
      _national,
      _totalDiscount,
      _shipping,
      _notes,
      _terms,
    ]) {
      c.dispose();
    }
    for (final item in _items) {
      item.dispose();
    }
    super.dispose();
  }

  Invoice _draft(AppDatabase db) {
    final staff = db.employees.where((e) => e.id == _staffId).firstOrNull;
    final existing = _existing;
    return Invoice(
      id: existing?.id ?? widget.initial?.id ?? BusinessSuiteProvider.newId(),
      number: _number.text.trim(),
      customerName: _customer.text.trim(),
      customerPhone: _phone.text.trim(),
      customerAddress: _address.text.trim(),
      customerNationalId: _national.text.trim(),
      staffId: _staffId,
      customerId: _customerId ?? '',
      projectId: _projectId,
      staffName: staff?.fullName ?? existing?.staffName ?? '',
      items: _items.map((i) => i.toItem()).toList(),
      totalDiscount: parseAmount(_totalDiscount.text),
      shippingCost: parseAmount(_shipping.text),
      notes: _notes.text.trim(),
      paymentTerms: _terms.text.trim(),
      status: _status,
      issuedAt: _issuedAt,
      dueAt: _dueAt,
      letterhead: _letterhead,
      payments: existing?.payments ?? widget.initial?.payments ?? const [],
      createdAt: existing?.createdAt,
    );
  }

  String? _validate(Invoice draft) {
    if (draft.number.isEmpty) return 'شماره فاکتور را وارد کنید.';
    if (draft.customerId.isEmpty) {
      return 'ابتدا مشتری را انتخاب کنید یا مشتری جدید بسازید؛ فاکتور بدون مشتری ذخیره نمی‌شود.';
    }
    if (draft.customerName.isEmpty) return 'نام خریدار الزامی است.';
    if (draft.items.isEmpty || draft.items.every((i) => i.name.isEmpty)) {
      return 'حداقل یک ردیف کالا یا خدمت اضافه کنید.';
    }
    for (final item in draft.items) {
      if (item.name.isEmpty) return 'نام همه ردیف‌ها را کامل کنید.';
      if (item.qty <= 0) return 'تعداد «${item.name}» باید بیشتر از صفر باشد.';
      if (item.unitPrice < 0) return 'قیمت «${item.name}» معتبر نیست.';
      if (item.discountPercent < 0 || item.discountPercent > 100) {
        return 'درصد تخفیف «${item.name}» باید بین صفر تا صد باشد.';
      }
      if (item.taxPercent < 0 || item.taxPercent > 100) {
        return 'درصد مالیات «${item.name}» باید بین صفر تا صد باشد.';
      }
    }
    if (draft.dueAt != null && draft.dueAt!.isBefore(draft.issuedAt)) {
      return 'تاریخ سررسید نمی‌تواند قبل از تاریخ صدور باشد.';
    }
    return null;
  }

  Future<Invoice?> _save() async {
    final db = context.read<AppDatabase>();
    final provider = context.read<BusinessSuiteProvider>();
    final draft = _draft(db);
    final error = _validate(draft);
    if (error != null) {
      showBizSnack(context, error, error: true);
      return null;
    }
    await provider.updateInvoice(draft);
    _savedId = draft.id;
    if (mounted) {
      setState(() {});
      showBizSnack(context, 'فاکتور ${FaNum.convert(draft.number)} ذخیره شد.');
    }
    return draft;
  }

  Future<void> _pickDate({required bool due}) async {
    final initial = due
        ? (_dueAt ?? DateTime.now().add(const Duration(days: 7)))
        : _issuedAt;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
      helpText: due ? 'تاریخ سررسید' : 'تاریخ صدور',
      cancelText: 'لغو',
      confirmText: 'تأیید',
    );
    if (picked != null && mounted) {
      setState(() {
        if (due) {
          _dueAt = picked;
        } else {
          _issuedAt = picked;
        }
      });
    }
  }

  Future<void> _recordPayment(Invoice invoice) async {
    final amount = TextEditingController(text: amountText(invoice.remaining));
    final note = TextEditingController();
    var method = 'کارت‌به‌کارت';
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: Text('ثبت پرداخت', style: lalezar(18, ctx.pal.textPrimary)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'مانده: ${Fmt.money(invoice.remaining)}',
                style: vazir(13, ctx.pal.textSecondary),
              ),
              const SizedBox(height: 10),
              BizTextField(
                controller: amount,
                label: 'مبلغ پرداختی',
                suffix: 'تومان',
                keyboardType: TextInputType.number,
              ),
              Wrap(
                spacing: 6,
                children: [
                  for (final m in [
                    'کارت‌به‌کارت',
                    'نقدی',
                    'کارت‌خوان',
                    'انتقال بانکی',
                  ])
                    BizChip(
                      label: m,
                      color: BizColors.limeDeep,
                      selected: method == m,
                      onTap: () => setLocal(() => method = m),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              BizTextField(controller: note, label: 'توضیح (اختیاری)'),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text('لغو', style: vazir(13, ctx.pal.textSecondary)),
            ),
            BizButton(label: 'ثبت', onPressed: () => Navigator.pop(ctx, true)),
          ],
        ),
      ),
    );
    if (ok != true || !mounted) return;
    final value = parseAmount(amount.text);
    if (value <= 0) {
      showBizSnack(context, 'مبلغ پرداخت باید بیشتر از صفر باشد.', error: true);
      return;
    }
    await context.read<BusinessSuiteProvider>().addPayment(
      invoice.id,
      InvoicePayment(
        id: BusinessSuiteProvider.newId(),
        amount: value,
        date: DateTime.now(),
        method: method,
        note: note.text.trim(),
      ),
    );
    if (mounted) setState(() {});
  }

  Future<void> _quickCreateCustomer() async {
    final name = TextEditingController(text: _customer.text);
    final phone = TextEditingController(text: _phone.text);
    final address = TextEditingController(text: _address.text);
    final national = TextEditingController(text: _national.text);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('مشتری جدید', style: lalezar(18, ctx.pal.textPrimary)),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              BizTextField(controller: name, label: 'نام مشتری *'),
              BizTextField(
                controller: phone,
                label: 'تلفن',
                keyboardType: TextInputType.phone,
              ),
              BizTextField(controller: address, label: 'نشانی', maxLines: 2),
              BizTextField(
                controller: national,
                label: 'کد ملی/شناسه',
                keyboardType: TextInputType.number,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text('لغو', style: vazir(13, ctx.pal.textSecondary)),
          ),
          BizButton(
            label: 'ساخت و انتخاب',
            onPressed: () => Navigator.pop(ctx, true),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    if (name.text.trim().isEmpty) {
      showBizSnack(context, 'نام مشتری الزامی است.', error: true);
      return;
    }
    final customer = BizCustomer(
      id: BusinessSuiteProvider.newId(),
      name: name.text.trim(),
      phone: phone.text.trim(),
      address: address.text.trim(),
      nationalId: national.text.trim(),
    );
    await context.read<BusinessSuiteProvider>().addCustomer(customer);
    if (!mounted) return;
    setState(() {
      _customerId = customer.id;
      _customer.text = customer.name;
      _phone.text = customer.phone;
      _address.text = customer.address;
      _national.text = customer.nationalId;
    });
    showBizSnack(context, 'مشتری «${customer.name}» ساخته و انتخاب شد.');
  }

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final provider = context.watch<BusinessSuiteProvider>();
    final db = context.watch<AppDatabase>();
    final draft = _draft(db);
    final existing = _existing;
    final employees = db.employees.where((e) => e.isActive).toList();

    return BizScaffold(
      title: existing == null && widget.invoiceId == null
          ? 'فاکتور جدید'
          : 'ویرایش فاکتور',
      actions: [
        IconButton(
          tooltip: 'چاپ PDF',
          onPressed: () async {
            final saved = await _save();
            if (saved != null) await printInvoicePdf(saved, provider.profile);
          },
          icon: HugeIcon(
            icon: HugeIcons.strokeRoundedPrinter,
            color: pal.textPrimary,
            size: 22,
          ),
        ),
        IconButton(
          tooltip: 'اشتراک‌گذاری PDF',
          onPressed: () async {
            final saved = await _save();
            if (saved != null) await shareInvoicePdf(saved, provider.profile);
          },
          icon: HugeIcon(
            icon: HugeIcons.strokeRoundedShare08,
            color: pal.textPrimary,
            size: 22,
          ),
        ),
      ],
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
        children: [
          BizHero(
            title: 'مبلغ قابل پرداخت',
            subtitle: moneyInWords(draft.grandTotal),
            trailing: const Biz3dIcon('invoice', size: 72),
            child: CounterText(
              value: draft.grandTotal,
              money: true,
              style: lalezar(30, BizColors.lime),
            ),
          ),
          const SectionTitle('مشخصات فاکتور'),
          Row(
            children: [
              Expanded(
                child: BizTextField(
                  controller: _number,
                  label: 'شماره فاکتور',
                  onChanged: (_) => setState(() {}),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _dateField(
                  label: 'تاریخ صدور (شمسی)',
                  value: JalaliDate.fromDateTime(_issuedAt).long,
                  onTap: () => _pickDate(due: false),
                ),
              ),
            ],
          ),
          Row(
            children: [
              Expanded(
                child: _dateField(
                  label: 'سررسید (شمسی)',
                  value: _dueAt == null
                      ? 'بدون سررسید'
                      : JalaliDate.fromDateTime(_dueAt!).long,
                  onTap: () => _pickDate(due: true),
                  onClear: _dueAt == null
                      ? null
                      : () => setState(() => _dueAt = null),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: DropdownButtonFormField<String?>(
                    initialValue: _staffId,
                    decoration: _dropdownDecoration('پرسنل مرتبط (پورسانت)'),
                    style: vazir(14, pal.textPrimary),
                    items: [
                      const DropdownMenuItem<String?>(
                        value: null,
                        child: Text('بدون پرسنل'),
                      ),
                      for (final e in employees)
                        DropdownMenuItem<String?>(
                          value: e.id,
                          child: Text(
                            e.title.isEmpty
                                ? e.fullName
                                : '${e.fullName} — ${e.title}',
                          ),
                        ),
                    ],
                    onChanged: (v) => setState(() => _staffId = v),
                  ),
                ),
              ),
            ],
          ),
          if (provider.projects.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: DropdownButtonFormField<String?>(
                initialValue: _projectId,
                decoration: _dropdownDecoration('پروژه مرتبط (اختیاری)'),
                style: vazir(14, pal.textPrimary),
                items: [
                  const DropdownMenuItem<String?>(
                    value: null,
                    child: Text('بدون پروژه'),
                  ),
                  for (final project in provider.projects)
                    DropdownMenuItem<String?>(
                      value: project.id,
                      child: Text(project.name),
                    ),
                ],
                onChanged: (v) => setState(() => _projectId = v),
              ),
            ),
          Wrap(
            spacing: 8,
            children: [
              for (final s in InvoiceStatus.values)
                BizChip(
                  label: s.label,
                  color: invoiceStatusColor(context, s),
                  selected: _status == s,
                  onTap: () => setState(() => _status = s),
                ),
            ],
          ),
          const SectionTitle('خریدار'),
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: DropdownButtonFormField<String?>(
              initialValue: _customerId,
              decoration: _dropdownDecoration('انتخاب از مشتریان ثبت‌شده'),
              style: vazir(14, pal.textPrimary),
              items: [
                const DropdownMenuItem<String?>(
                  value: null,
                  child: Text('— انتخاب مشتری (الزامی) —'),
                ),
                for (final c in provider.customers)
                  DropdownMenuItem<String?>(
                    value: c.id,
                    child: Text(
                      c.phone.isEmpty ? c.name : '${c.name} — ${c.phone}',
                    ),
                  ),
              ],
              onChanged: (id) {
                setState(() {
                  _customerId = id;
                  final c = provider.customerById(id);
                  if (c != null) {
                    _customer.text = c.name;
                    _phone.text = c.phone;
                    _address.text = c.address;
                    _national.text = c.nationalId;
                  }
                });
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: BizButton(
              label: 'ساخت سریع مشتری جدید',
              icon: HugeIcons.strokeRoundedUserAdd01,
              dark: true,
              expand: true,
              onPressed: _quickCreateCustomer,
            ),
          ),
          BizTextField(
            controller: _customer,
            label: 'نام خریدار *',
            onChanged: (_) => setState(() {}),
          ),
          Row(
            children: [
              Expanded(
                child: BizTextField(
                  controller: _phone,
                  label: 'تلفن خریدار',
                  keyboardType: TextInputType.phone,
                  onChanged: (_) => setState(() {}),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: BizTextField(
                  controller: _national,
                  label: 'کد ملی/شناسه',
                  keyboardType: TextInputType.number,
                  onChanged: (_) => setState(() {}),
                ),
              ),
            ],
          ),
          BizTextField(
            controller: _address,
            label: 'نشانی خریدار',
            maxLines: 2,
            onChanged: (_) => setState(() {}),
          ),
          SectionTitle(
            'اقلام فاکتور',
            action: BizButton(
              label: 'افزودن ردیف',
              icon: HugeIcons.strokeRoundedAdd01,
              onPressed: () => setState(() => _items.add(_ItemDraft())),
            ),
          ),
          for (var i = 0; i < _items.length; i++) _itemCard(i),
          const SectionTitle('جمع‌بندی'),
          Row(
            children: [
              Expanded(
                child: BizTextField(
                  controller: _totalDiscount,
                  label: 'تخفیف کلی',
                  suffix: 'تومان',
                  keyboardType: TextInputType.number,
                  onChanged: (_) => setState(() {}),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: BizTextField(
                  controller: _shipping,
                  label: 'هزینه ارسال',
                  suffix: 'تومان',
                  keyboardType: TextInputType.number,
                  onChanged: (_) => setState(() {}),
                ),
              ),
            ],
          ),
          BizCard(
            child: Column(
              children: [
                _sumRow('جمع اقلام', draft.subtotal),
                if (draft.itemsDiscount > 0)
                  _sumRow('تخفیف اقلام', -draft.itemsDiscount),
                if (draft.totalDiscount > 0)
                  _sumRow('تخفیف کلی', -draft.totalDiscount),
                if (draft.itemsTax > 0) _sumRow('مالیات', draft.itemsTax),
                if (draft.shippingCost > 0)
                  _sumRow('ارسال', draft.shippingCost),
                const Divider(height: 18),
                _sumRow('مبلغ قابل پرداخت', draft.grandTotal, grand: true),
                const SizedBox(height: 6),
                Align(
                  alignment: Alignment.centerRight,
                  child: Text(
                    'به حروف: ${moneyInWords(draft.grandTotal)}',
                    style: vazir(
                      12.5,
                      pal.textSecondary,
                      weight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SectionTitle('توضیحات و شرایط'),
          BizTextField(
            controller: _terms,
            label: 'شرایط پرداخت',
            hint: 'مثلاً: ۵۰٪ پیش‌پرداخت، مابقی هنگام تحویل',
            onChanged: (_) => setState(() {}),
          ),
          BizTextField(
            controller: _notes,
            label: 'توضیحات',
            maxLines: 2,
            onChanged: (_) => setState(() {}),
          ),
          const SectionTitle('سربرگ فاکتور'),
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
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'پیش‌نمایش زنده',
                    style: vazir(
                      13.5,
                      pal.textPrimary,
                      weight: FontWeight.w800,
                    ),
                  ),
                ),
                Switch(
                  value: _showPreview,
                  activeThumbColor: BizColors.limeDeep,
                  onChanged: (v) => setState(() => _showPreview = v),
                ),
              ],
            ),
          ),
          if (_showPreview)
            InvoicePreview(invoice: draft, profile: provider.profile),
          if (existing != null) ...[
            SectionTitle(
              'تاریخچه پرداخت',
              action: existing.remaining > 0
                  ? BizButton(
                      label: 'ثبت پرداخت',
                      icon: HugeIcons.strokeRoundedCash01,
                      onPressed: () => _recordPayment(existing),
                    )
                  : null,
            ),
            if (existing.payments.isEmpty)
              const BizEmptyState(
                icon3d: 'invoice',
                title: 'پرداختی ثبت نشده',
                message: 'پرداخت‌های جزئی این فاکتور اینجا نمایش داده می‌شود.',
              )
            else
              for (final p in existing.payments)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: BizCard(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    child: Row(
                      children: [
                        HugeIcon(
                          icon: HugeIcons.strokeRoundedCheckmarkCircle02,
                          color: pal.success,
                          size: 20,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            '${p.method} | ${JalaliDate.fromDateTime(p.date).numeric}'
                            '${p.note.isEmpty ? '' : ' | ${p.note}'}',
                            style: vazir(13, pal.textPrimary),
                          ),
                        ),
                        Text(
                          Fmt.money(p.amount),
                          style: vazir(
                            13,
                            pal.textPrimary,
                            weight: FontWeight.w800,
                          ),
                        ),
                        IconButton(
                          tooltip: 'حذف پرداخت',
                          onPressed: () async {
                            await provider.removePayment(existing.id, p.id);
                            if (mounted) setState(() {});
                          },
                          icon: HugeIcon(
                            icon: HugeIcons.strokeRoundedDelete02,
                            color: pal.danger,
                            size: 19,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            if (existing.remaining > 0)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  'مانده قابل پرداخت: ${Fmt.money(existing.remaining)}',
                  style: vazir(14, pal.danger, weight: FontWeight.w900),
                ),
              ),
          ],
          const SizedBox(height: 22),
          Row(
            children: [
              Expanded(
                child: BizButton(
                  label: 'ذخیره فاکتور',
                  icon: HugeIcons.strokeRoundedTick02,
                  expand: true,
                  onPressed: () async {
                    final saved = await _save();
                    if (saved != null && mounted && context.canPop())
                      context.pop();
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
                    if (saved != null)
                      await shareInvoicePdf(saved, provider.profile);
                  },
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  InputDecoration _dropdownDecoration(String label) {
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

  Widget _dateField({
    required String label,
    required String value,
    required VoidCallback onTap,
    VoidCallback? onClear,
  }) {
    final pal = context.pal;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: pal.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: pal.border),
          ),
          child: Row(
            children: [
              HugeIcon(
                icon: HugeIcons.strokeRoundedCalendar03,
                color: pal.textMuted,
                size: 19,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label, style: vazir(11, pal.textMuted)),
                    Text(
                      value,
                      style: vazir(
                        13.5,
                        pal.textPrimary,
                        weight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              if (onClear != null)
                IconButton(
                  onPressed: onClear,
                  icon: HugeIcon(
                    icon: HugeIcons.strokeRoundedCancel01,
                    color: pal.textMuted,
                    size: 17,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _itemCard(int index) {
    final pal = context.pal;
    final item = _items[index];
    final total = item.toItem().total;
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
                  Fmt.money(total),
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
                    hint: 'عدد/ساعت/جلسه',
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
            Row(
              children: [
                Expanded(
                  child: BizTextField(
                    controller: item.discount,
                    label: 'تخفیف ردیف',
                    suffix: '٪',
                    keyboardType: TextInputType.number,
                    onChanged: (_) => setState(() {}),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: BizTextField(
                    controller: item.tax,
                    label: 'مالیات ردیف',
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

  Widget _sumRow(String label, num value, {bool grand = false}) {
    final pal = context.pal;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: vazir(
              grand ? 15 : 13,
              pal.textPrimary,
              weight: grand ? FontWeight.w900 : FontWeight.w500,
            ),
          ),
          Text(
            Fmt.money(value),
            style: grand
                ? lalezar(18, BizColors.limeDeep)
                : vazir(13, pal.textPrimary, weight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}
