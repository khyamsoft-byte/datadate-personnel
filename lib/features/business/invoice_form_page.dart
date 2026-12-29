import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'package:go_router/go_router.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:provider/provider.dart';
import '../../core/widgets/glass_search_bar.dart';

import '../../app/theme/app_palette.dart';
import '../../core/utils/fa_num.dart';
import '../../core/utils/formatters.dart';
import '../../core/responsive/app_shell.dart' show ShellNavVisibility;
import '../../core/utils/jalali.dart';
import '../../data/local/app_database.dart';
import 'ai_service.dart';
import 'business_models.dart';
import 'business_provider.dart';
import 'settings_models.dart';
import 'invoice_issued_snack.dart';
import 'jalali_wheel_picker.dart';
import 'invoice_letterhead.dart';
import 'invoices_page.dart' show invoiceStatusColor;
import 'voice_invoice_panel.dart';
import 'widgets.dart';

class _ItemDraft {
  _ItemDraft([InvoiceItem? item, String defaultUnit = 'عدد'])
    : id = item?.id ?? BusinessSuiteProvider.newId(),
      inventoryItemId = item?.inventoryItemId,
      unit = item?.unit ?? defaultUnit,
      name = TextEditingController(text: item?.name ?? ''),
      qty = TextEditingController(text: amountText(item?.qty ?? 1)),
      price = TextEditingController(text: amountText(item?.unitPrice ?? 0)),
      discount = TextEditingController(
        text: amountText(item?.discountPercent ?? 0),
      ),
      tax = TextEditingController(text: amountText(item?.taxPercent ?? 0));

  factory _ItemDraft.fromInventory(InventoryItem item) {
    final draft = _ItemDraft();
    draft.inventoryItemId = item.id;
    draft.name.text = item.name;
    draft.unit = item.unit;
    draft.price.text = amountText(item.salePrice);
    return draft;
  }

  final String id;
  final nameFocus = FocusNode();
  final qtyFocus = FocusNode();
  final priceFocus = FocusNode();
  String? inventoryItemId;
  String unit;
  final TextEditingController name, qty, price, discount, tax;

  InvoiceItem toItem() => InvoiceItem(
    id: id,
    name: name.text.trim(),
    qty: parseAmount(qty.text).toDouble(),
    unit: unit.trim().isEmpty ? 'عدد' : unit.trim(),
    unitPrice: parseAmount(price.text),
    discountPercent: parseAmount(discount.text),
    taxPercent: parseAmount(tax.text),
    inventoryItemId: inventoryItemId,
  );

  bool get isBlank => name.text.trim().isEmpty && parseAmount(price.text) == 0;
  bool get isComplete => name.text.trim().isNotEmpty;

  void dispose() {
    for (final c in [name, qty, price, discount, tax]) {
      c.dispose();
    }
    nameFocus.dispose();
    qtyFocus.dispose();
    priceFocus.dispose();
  }
}

/// ساخت/ویرایش فاکتور: چهار بخش جمع‌شوندهٔ شماره‌دار مطابق کانسپت مرحلهٔ ۲،
/// با پیش‌نمایش سربرگ، PDF/چاپ/اشتراک و تاریخچهٔ پرداخت جزئی.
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
  final _title = TextEditingController(text: 'فروش');
  final _number = TextEditingController();
  final _customer = TextEditingController();
  final _phone = TextEditingController();
  final _address = TextEditingController();
  final _national = TextEditingController();
  final _totalDiscount = TextEditingController(text: '0');
  final _taxPercent = TextEditingController(text: '0');
  final _shipping = TextEditingController(text: '0');
  final _settlementDays = TextEditingController();
  final _notes = TextEditingController();
  final _terms = TextEditingController();
  final List<_ItemDraft> _items = [];
  final List<bool> _expanded = [true, true, true, true];
  String? _staffId;
  String? _customerId;
  String? _projectId;
  bool _isCashSale = false;
  bool _discountIsPercent = false;
  bool _settlementByDays = true;
  InvoiceTag _tag = InvoiceTag.none;
  num _roundingUnit = 0;
  InvoiceStatus _status = InvoiceStatus.unpaid;
  LetterheadTemplate _letterhead = LetterheadTemplate.minimal;
  DateTime _issuedAt = DateTime.now();
  DateTime? _dueAt;
  bool _showPreview = false;
  final _scroll = ScrollController();
  final Map<String, GlobalKey> _itemKeys = {};
  bool _scrolled = false;
  bool _hideAppBar = false;
  double _lastOffset = 0;
  bool _aiTab = false;
  bool _init = false;
  String? _savedId;

  /// کلید دکمهٔ صدور؛ موج اعوجاجی از همین دکمه باز می‌شود.
  final _issueButtonKey = GlobalKey();
  final _formCaptureKey = GlobalKey();

  Invoice? get _existing {
    final id = _savedId ?? widget.invoiceId;
    if (id == null) return null;
    return context.read<BusinessSuiteProvider>().invoiceById(id);
  }

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
  }

  /// هنگام اسکرول فرم اکسپند می‌شود و ناوبری پایین غیب می‌شود؛
  /// برگشت به بالا یا اسکرول رو به بالا ناوبری را برمی‌گرداند.
  void _onScroll() {
    if (!_scroll.hasClients) return;
    final offset = _scroll.offset;
    final scrolled = offset > 24;
    if (scrolled != _scrolled) setState(() => _scrolled = scrolled);
    if (offset <= 24) {
      ShellNavVisibility.hidden.value = false;
      if (_hideAppBar) setState(() => _hideAppBar = false);
    } else if (offset > _lastOffset + 6) {
      ShellNavVisibility.hidden.value = true;
      if (!_hideAppBar) setState(() => _hideAppBar = true);
    } else if (offset < _lastOffset - 6) {
      ShellNavVisibility.hidden.value = false;
      if (_hideAppBar) setState(() => _hideAppBar = false);
    }
    _lastOffset = offset;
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
      // پیش‌فرض‌های تنظیمات فاکتور (مرحلهٔ ۶): مالیات، رند و تسویه.
      final invSettings = provider.invoiceSettings;
      _taxPercent.text = amountText(invSettings.defaultTaxPercent);
      _roundingUnit = invSettings.defaultRoundingUnit;
      _settlementByDays =
          invSettings.settlementMethod == SettlementMethod.byDays;
      final days = invSettings.defaultSettlementDays;
      if (days > 0) {
        _settlementDays.text = '$days';
        _dueAt = DateTime(
          _issuedAt.year,
          _issuedAt.month,
          _issuedAt.day,
        ).add(Duration(days: days));
      }
      final preset = provider.customerById(widget.initialCustomerId);
      if (preset != null) {
        _customerId = preset.id;
        _customer.text = preset.name;
        _phone.text = preset.phone;
        _address.text = preset.address;
        _national.text = preset.nationalId;
      }
      // شروع سریع: یک ردیف خالی آمادهٔ نوشتن.
      _items.add(_ItemDraft(null, provider.defaultUnit));
    } else {
      _title.text = src.title.isEmpty ? 'فروش' : src.title;
      _number.text = src.number;
      _customer.text = src.customerName;
      _phone.text = src.customerPhone;
      _address.text = src.customerAddress;
      _national.text = src.customerNationalId;
      _discountIsPercent = src.totalDiscountPercent > 0;
      _totalDiscount.text = amountText(
        _discountIsPercent ? src.totalDiscountPercent : src.totalDiscount,
      );
      _taxPercent.text = amountText(src.taxPercent);
      _shipping.text = amountText(src.shippingCost);
      _notes.text = src.notes;
      _terms.text = src.paymentTerms;
      _staffId = src.staffId;
      _customerId = src.customerId.isEmpty
          ? widget.initialCustomerId
          : src.customerId;
      _projectId = src.projectId;
      _isCashSale = src.isCashSale;
      _tag = src.tag;
      _roundingUnit = src.roundingUnit;
      _status = src.status;
      _issuedAt = src.issuedAt;
      _dueAt = src.dueAt;
      if (src.settlementDays != null) {
        _settlementDays.text = '${src.settlementDays}';
      }
      _items.addAll(src.items.map(_ItemDraft.new));
    }
  }

  @override
  void dispose() {
    for (final c in [
      _title,
      _number,
      _customer,
      _phone,
      _address,
      _national,
      _totalDiscount,
      _taxPercent,
      _shipping,
      _settlementDays,
      _notes,
      _terms,
    ]) {
      c.dispose();
    }
    for (final item in _items) {
      item.dispose();
    }
    ShellNavVisibility.hidden.value = false;
    _scroll.removeListener(_onScroll);
    _scroll.dispose();
    super.dispose();
  }

  Invoice _draft(AppDatabase db, {InvoiceStatus? status}) {
    final staff = db.employees.where((e) => e.id == _staffId).firstOrNull;
    final existing = _existing;
    final invSettings = context.read<BusinessSuiteProvider>().invoiceSettings;
    final items = _items
        .where((i) => !i.isBlank)
        .map(
          (i) => i.toItem().copyWith(
            discountPercent: invSettings.enableRowDiscount
                ? i.toItem().discountPercent
                : 0,
            taxPercent: invSettings.enableRowTax ? i.toItem().taxPercent : 0,
          ),
        )
        .toList();
    final subtotal = items.fold<num>(0, (s, i) => s + i.gross);
    final itemsDiscount = items.fold<num>(0, (s, i) => s + i.discountAmount);
    final discountValue = parseAmount(_totalDiscount.text);
    final totalDiscount = _discountIsPercent
        ? (subtotal - itemsDiscount) * discountValue / 100
        : discountValue;
    return Invoice(
      id: existing?.id ?? widget.initial?.id ?? BusinessSuiteProvider.newId(),
      number: _number.text.trim(),
      customerName: _customer.text.trim().isEmpty && _isCashSale
          ? 'فروش نقدی'
          : _customer.text.trim(),
      customerPhone: _phone.text.trim(),
      customerAddress: _address.text.trim(),
      customerNationalId: _national.text.trim(),
      staffId: _staffId,
      customerId: _isCashSale ? '' : (_customerId ?? ''),
      projectId: _projectId,
      staffName: staff?.fullName ?? existing?.staffName ?? '',
      items: items,
      totalDiscount: totalDiscount < 0 ? 0 : totalDiscount,
      shippingCost: parseAmount(_shipping.text),
      notes: _notes.text.trim(),
      paymentTerms: _terms.text.trim(),
      status: status ?? _status,
      issuedAt: _issuedAt,
      dueAt: _dueAt,
      letterhead: _letterhead,
      payments: existing?.payments ?? widget.initial?.payments ?? const [],
      title: _title.text.trim(),
      tag: _tag,
      taxPercent: parseAmount(_taxPercent.text),
      roundingUnit: _roundingUnit,
      totalDiscountPercent: _discountIsPercent ? discountValue : 0,
      isCashSale: _isCashSale,
      settlementDays: _dueAt == null
          ? null
          : _dueAt!
                .difference(
                  DateTime(_issuedAt.year, _issuedAt.month, _issuedAt.day),
                )
                .inDays,
      createdAt: existing?.createdAt,
    );
  }

  String? _validate(Invoice draft, BusinessSuiteProvider provider) {
    if (draft.number.isEmpty) return 'شماره فاکتور را وارد کنید.';
    if (provider.invoiceNumberExists(draft.number, excludeId: draft.id)) {
      return 'شماره فاکتور ${FaNum.convert(draft.number)} قبلاً ثبت شده؛ شمارهٔ دیگری انتخاب کنید.';
    }
    if (!_isCashSale && draft.customerId.isEmpty) {
      return 'ابتدا مشتری را انتخاب کنید، مشتری جدید بسازید یا «فروش نقدی» را فعال کنید.';
    }
    if (draft.customerName.isEmpty) return 'نام روی فاکتور الزامی است.';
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
    if (draft.taxPercent < 0 || draft.taxPercent > 100) {
      return 'درصد مالیات کل باید بین صفر تا صد باشد.';
    }
    if (_discountIsPercent &&
        (draft.totalDiscountPercent < 0 || draft.totalDiscountPercent > 100)) {
      return 'درصد تخفیف کل باید بین صفر تا صد باشد.';
    }
    if (draft.dueAt != null &&
        draft.dueAt!.isBefore(
          DateTime(
            draft.issuedAt.year,
            draft.issuedAt.month,
            draft.issuedAt.day,
          ),
        )) {
      return 'تاریخ تسویه نمی‌تواند قبل از تاریخ صدور باشد.';
    }
    return null;
  }

  Future<Invoice?> _save({bool draft = false, bool silent = false}) async {
    final db = context.read<AppDatabase>();
    final provider = context.read<BusinessSuiteProvider>();
    final status = draft
        ? InvoiceStatus.draft
        : (_status == InvoiceStatus.draft ? InvoiceStatus.unpaid : _status);
    final invoice = _draft(db, status: status);
    final error = _validate(invoice, provider);
    if (error != null) {
      showBizSnack(context, error, error: true);
      return null;
    }
    await provider.updateInvoice(invoice);
    _savedId = invoice.id;
    _status = status;
    if (mounted) {
      setState(() {});
      if (!silent)
        showBizSnack(
          context,
          draft
              ? 'پیش‌نویس فاکتور ${FaNum.convert(invoice.number)} ذخیره شد.'
              : 'فاکتور ${FaNum.convert(invoice.number)} ذخیره شد.',
        );
    }
    return invoice;
  }

  /// اعمال پیش‌نمایش صوتی/هوش مصنوعی روی فرم؛ ذخیره فقط با تأیید کاربر.
  Future<void> _applyParsed(
    ParsedInvoiceDraft draft, {
    required bool save,
  }) async {
    final provider = context.read<BusinessSuiteProvider>();
    BizCustomer? match;
    for (final c in provider.customers) {
      if (c.name.trim() == draft.customerName.trim()) match = c;
    }
    if (save && match == null && draft.customerName.trim().isNotEmpty) {
      match = BizCustomer(
        id: BusinessSuiteProvider.newId(),
        name: draft.customerName.trim(),
      );
      await provider.addCustomer(match);
    }
    if (!mounted) return;
    setState(() {
      _aiTab = false;
      _customerId = match?.id;
      _isCashSale = draft.customerName.trim().isEmpty;
      _customer.text = _isCashSale ? 'فروش نقدی' : draft.customerName.trim();
      _phone.text = match?.phone ?? _phone.text;
      _address.text = match?.address ?? _address.text;
      for (final item in _items) {
        item.dispose();
      }
      _items
        ..clear()
        ..addAll(draft.items.map(_ItemDraft.new));
      _discountIsPercent = draft.discountAmount <= 0;
      _totalDiscount.text = amountText(
        _discountIsPercent ? draft.discountPercent : draft.discountAmount,
      );
      _taxPercent.text = amountText(draft.taxPercent);
      if (draft.settlementDays != null) {
        _settlementDays.text = '${draft.settlementDays}';
        _dueAt = DateTime(
          _issuedAt.year,
          _issuedAt.month,
          _issuedAt.day,
        ).add(Duration(days: draft.settlementDays!));
      }
    });
    if (save) {
      final saved = await _save(silent: true);
      if (saved != null && mounted) {
        showInvoiceIssuedSnack(context, invoice: saved);
        if (context.canPop()) context.pop();
      }
    }
  }

  Widget _modeTabs() {
    Widget tab(String label, bool ai) {
      final selected = _aiTab == ai;
      return Expanded(
        child: GestureDetector(
          key: ValueKey(ai ? 'invoice-tab-ai' : 'invoice-tab-manual'),
          onTap: () => setState(() => _aiTab = ai),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 320),
            curve: Curves.easeOutCubic,
            padding: const EdgeInsets.symmetric(vertical: 10),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: selected ? BizColors.lime : Colors.transparent,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (ai) ...[
                  HugeIcon(
                    icon: HugeIcons.strokeRoundedSparkles,
                    size: 15,
                    color: selected ? BizColors.onLime : Colors.white,
                  ),
                  const SizedBox(width: 5),
                ],
                Text(
                  label,
                  style: vazir(
                    13,
                    selected ? BizColors.onLime : Colors.white,
                    weight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Container(
      margin: const EdgeInsets.fromLTRB(0, 6, 0, 12),
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        color: BizColors.blackGlass,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: Colors.white.withValues(alpha: .18)),
      ),
      child: Row(children: [tab('دستی', false), tab('هوش مصنوعی', true)]),
    );
  }

  /// افزودن ردیف خدمت/کالا با فید-این، اسکرول و فوکوس روی نام.
  void _addItem([_ItemDraft? draft]) {
    final provider = context.read<BusinessSuiteProvider>();
    final item = draft ?? _ItemDraft(null, provider.defaultUnit);
    setState(() {
      _expanded[2] = true;
      _items.add(item);
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = _itemKeys[item.id]?.currentContext;
      if (ctx != null) {
        Scrollable.ensureVisible(
          ctx,
          duration: const Duration(milliseconds: 380),
          curve: Curves.easeOutCubic,
          alignment: 0.12,
        );
      }
      item.nameFocus.requestFocus();
    });
  }

  /// صدور فاکتور: ذخیره، موج اعوجاجی رنگی از دکمهٔ صدور روی کانتینر
  /// و بعد نمایش فاکتور؛ چاپ/اشتراک فقط از نمایش بعد از صدور در دسترس است.
  Future<void> _issueInvoice() async {
    // جای دکمه و عکس خود فرم را قبل از ذخیره/بستن کیبورد می‌گیریم تا
    // موج دقیقاً روی همین کانتینر فاکتور جدید پخش شود.
    Offset? sourceOffset;
    final btnBox =
        _issueButtonKey.currentContext?.findRenderObject() as RenderBox?;
    if (btnBox != null && btnBox.hasSize) {
      sourceOffset = btnBox.localToGlobal(
        Offset(btnBox.size.width / 2, btnBox.size.height / 2),
      );
    }
    Uint8List? backgroundBytes;
    try {
      final boundary =
          _formCaptureKey.currentContext?.findRenderObject()
              as RenderRepaintBoundary?;
      if (boundary != null) {
        // عکس فرم نباید صدور را معطل کند؛ روی PWA اگر گرفتن عکس گیر کرد
        // بعد ۳۰۰ میلی‌ثانیه با خلاصهٔ مشکی ادامه می‌دهیم.
        backgroundBytes = await () async {
          final image = await boundary.toImage(pixelRatio: 1.25);
          final data = await image.toByteData(format: ui.ImageByteFormat.png);
          return data?.buffer.asUint8List();
        }().timeout(const Duration(milliseconds: 300), onTimeout: () => null);
      }
    } catch (_) {
      backgroundBytes = null; // سقوط به خلاصهٔ مشکی
    }
    final saved = await _save(silent: true);
    if (saved == null || !mounted) return;
    FocusScope.of(context).unfocus();
    await showInvoiceWavePreview(
      context,
      invoice: saved,
      sourceKey: _issueButtonKey,
      sourceOffset: sourceOffset,
      backgroundBytes: backgroundBytes,
    );
    if (!mounted) return;
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/invoices');
    }
  }

  /// انتخاب تاریخ شمسی با چرخ گلس لیکوئید روز/ماه/سال.
  Future<void> _pickJalaliDate({required bool due}) async {
    final initial = JalaliDate.fromDateTime(
      due ? (_dueAt ?? _issuedAt.add(const Duration(days: 7))) : _issuedAt,
    );
    final picked = await showJalaliWheelPicker(
      context,
      initial: initial,
      title: due ? 'تاریخ تسویه (شمسی)' : 'تاریخ صدور (شمسی)',
    );
    if (picked != null && mounted) {
      setState(() {
        if (due) {
          _dueAt = picked.toDateTime();
          _settlementByDays = false;
        } else {
          _issuedAt = picked.toDateTime();
        }
      });
    }
  }

  void _setDue(DateTime date) {
    setState(() {
      _dueAt = DateTime(date.year, date.month, date.day);
      _settlementDays.text =
          '${_dueAt!.difference(DateTime(_issuedAt.year, _issuedAt.month, _issuedAt.day)).inDays}';
    });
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

  /// ساخت سریع مشتری از داخل فرم فاکتور (مشتری‌محور بودن حفظ می‌شود).
  Future<void> _quickCreateCustomer() async {
    final tagLabels = context.read<BusinessSuiteProvider>();
    final name = TextEditingController(text: _customer.text);
    final phone = TextEditingController(text: _phone.text);
    final address = TextEditingController(text: _address.text);
    final national = TextEditingController(text: _national.text);
    CustomerTag? tag;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: Text('مشتری جدید', style: lalezar(18, ctx.pal.textPrimary)),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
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
                  label: 'کد ملی/اقتصادی',
                  keyboardType: TextInputType.number,
                ),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final t in CustomerTag.values)
                      TagChip(
                        label: tagLabels.customerTagLabel(t),
                        colorValue: t.colorValue,
                        selected: tag == t,
                        onTap: () => setLocal(() => tag = t),
                      ),
                  ],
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
      ),
    );
    if (ok != true || !mounted) return;
    if (name.text.trim().isEmpty) {
      showBizSnack(context, 'نام مشتری الزامی است.', error: true);
      return;
    }
    final parts = name.text.trim().split(RegExp(r'\s+'));
    final customer = BizCustomer(
      id: BusinessSuiteProvider.newId(),
      firstName: parts.first,
      lastName: parts.skip(1).join(' '),
      phone: phone.text.trim(),
      address: address.text.trim(),
      nationalId: national.text.trim(),
      tag: tag,
    );
    await context.read<BusinessSuiteProvider>().addCustomer(customer);
    if (!mounted) return;
    setState(() {
      _isCashSale = false;
      _customerId = customer.id;
      _customer.text = customer.name;
      _phone.text = customer.phone;
      _address.text = customer.address;
      _national.text = customer.nationalId;
    });
    showBizSnack(context, 'مشتری «${customer.name}» ساخته و انتخاب شد.');
  }

  Future<void> _pickFromInventory() async {
    final provider = context.read<BusinessSuiteProvider>();
    if (provider.activeInventory.isEmpty) {
      showBizSnack(
        context,
        'کالای فعالی در انبار نیست؛ ابتدا در بخش کالا و انبارداری کالا ثبت کنید.',
        error: true,
      );
      return;
    }
    var query = '';
    final picked = await showModalBottomSheet<InventoryItem>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) {
          final visible = provider.activeInventory
              .where(
                (i) =>
                    query.isEmpty ||
                    i.name.contains(query) ||
                    FaNum.toLatin(
                      i.displayBarcode,
                    ).contains(FaNum.toLatin(query)),
              )
              .toList();
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'انتخاب کالا از انبار',
                    style: lalezar(18, ctx.pal.textPrimary),
                  ),
                  const SizedBox(height: 10),
                  DatadateInlineGlassSearch(
                    hint: 'جستجو در نام کالا یا بارکد…',
                    onChanged: (v) => setLocal(() => query = v.trim()),
                  ),
                  const SizedBox(height: 10),
                  Flexible(
                    child: visible.isEmpty
                        ? const BizEmptyState(
                            icon3d: 'invoice',
                            title: 'کالایی پیدا نشد',
                            message: 'عبارت جستجو را تغییر دهید.',
                          )
                        : ListView(
                            shrinkWrap: true,
                            children: [
                              for (final item in visible)
                                ListTile(
                                  title: Text(
                                    item.name,
                                    style: vazir(
                                      14,
                                      ctx.pal.textPrimary,
                                      weight: FontWeight.w700,
                                    ),
                                  ),
                                  subtitle: Text(
                                    'موجودی ${FaNum.convert(amountText(item.stockQty))} ${item.unit} · ${Fmt.money(item.salePrice)}',
                                    style: vazir(12, ctx.pal.textSecondary),
                                  ),
                                  trailing: HugeIcon(
                                    icon: HugeIcons.strokeRoundedAdd01,
                                    color: BizColors.limeDeep,
                                    size: 20,
                                  ),
                                  onTap: () => Navigator.pop(ctx, item),
                                ),
                            ],
                          ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
    if (picked != null && mounted) {
      _addItem(_ItemDraft.fromInventory(picked));
    }
  }

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final provider = context.watch<BusinessSuiteProvider>();
    final db = context.watch<AppDatabase>();
    final draft = _draft(db);
    final existing = _existing;
    final employees = db.employees.where((e) => e.isActive).toList();
    final issuedJalali = JalaliDate.fromDateTime(_issuedAt);

    return RepaintBoundary(
      key: _formCaptureKey,
      child: BizScaffold(
        hideAppBar: _hideAppBar,
        showBackButton: !(existing == null && widget.invoiceId == null),
        title: existing == null && widget.invoiceId == null
            ? 'فاکتور جدید'
            : 'ویرایش فاکتور',
        body: Column(
          children: [
            if (_aiTab) ...[
              if (existing == null && widget.invoiceId == null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                  child: _modeTabs(),
                ),
              Expanded(
                child: VoiceInvoicePanel(
                  onSave: (draft) => _applyParsed(draft, save: true),
                  onEditManual: (draft) => _applyParsed(draft, save: false),
                ),
              ),
            ] else ...[
              Expanded(
                child: AnimatedPadding(
                  duration: const Duration(milliseconds: 320),
                  curve: Curves.easeOutCubic,
                  padding: EdgeInsets.symmetric(horizontal: _scrolled ? 0 : 8),
                  child: ListView(
                    controller: _scroll,
                    physics: const BouncingScrollPhysics(
                      parent: AlwaysScrollableScrollPhysics(),
                    ),
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                    children: [
                      // تب دستی/هوش مصنوعی داخل خود صفحه است، نه اپ‌بار.
                      if (existing == null && widget.invoiceId == null)
                        _modeTabs(),
                      // ۱ مشخصات فاکتور
                      _section(
                        index: 0,
                        title: 'مشخصات فاکتور',
                        subtitle:
                            'عنوان ${_title.text.trim().isEmpty ? 'فروش' : _title.text.trim()} · شماره ${FaNum.convert(_number.text)} · ${issuedJalali.long}',
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: BizTextField(
                                    controller: _title,
                                    label: 'عنوان فاکتور',
                                    hint: 'فروش',
                                    onChanged: (_) => setState(() {}),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: BizTextField(
                                    controller: _number,
                                    label: 'شماره فاکتور (خودکار)',
                                    keyboardType: TextInputType.number,
                                    onChanged: (_) => setState(() {}),
                                  ),
                                ),
                              ],
                            ),
                            if (_number.text.trim().isNotEmpty &&
                                provider.invoiceNumberExists(
                                  _number.text.trim(),
                                  excludeId: draft.id,
                                ))
                              Padding(
                                padding: const EdgeInsets.only(bottom: 10),
                                child: Text(
                                  'این شماره قبلاً برای فاکتور دیگری ثبت شده است.',
                                  style: vazir(
                                    12.5,
                                    pal.danger,
                                    weight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            _dateField(
                              label: 'تاریخ صدور (شمسی)',
                              value: issuedJalali.long,
                              onTap: () => _pickJalaliDate(due: false),
                            ),
                            Text(
                              'تگ رنگی',
                              style: vazir(
                                13,
                                pal.textSecondary,
                                weight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                for (final t in InvoiceTag.values)
                                  TagChip(
                                    label: provider.invoiceTagLabel(t),
                                    colorValue: t.colorValue,
                                    selected: _tag == t,
                                    onTap: () => setState(() => _tag = t),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 14),
                            Row(
                              children: [
                                Expanded(
                                  child: DropdownButtonFormField<String?>(
                                    isExpanded: true,
                                    initialValue: _staffId,
                                    decoration: _dropdownDecoration(
                                      'پرسنل مرتبط (پورسانت)',
                                    ),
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
                                    onChanged: (v) =>
                                        setState(() => _staffId = v),
                                  ),
                                ),
                                if (provider.projects.isNotEmpty) ...[
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: DropdownButtonFormField<String?>(
                                      isExpanded: true,
                                      initialValue: _projectId,
                                      decoration: _dropdownDecoration(
                                        'پروژه مرتبط',
                                      ),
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
                                      onChanged: (v) =>
                                          setState(() => _projectId = v),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      // ۲ طرف حساب
                      _section(
                        index: 1,
                        title: 'طرف حساب',
                        subtitle: _isCashSale
                            ? 'فروش نقدی · نام روی فاکتور'
                            : '${_customer.text.trim().isEmpty ? 'مشتری انتخاب نشده' : _customer.text.trim()} · نام روی فاکتور',
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: _modeButton(
                                    label: 'انتخاب مشتری',
                                    selected: !_isCashSale,
                                    onTap: () =>
                                        setState(() => _isCashSale = false),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: _modeButton(
                                    label: 'فروش نقدی',
                                    selected: _isCashSale,
                                    onTap: () =>
                                        setState(() => _isCashSale = true),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 14),
                            if (!_isCashSale) ...[
                              DropdownButtonFormField<String?>(
                                initialValue: _customerId,
                                decoration: _dropdownDecoration(
                                  'انتخاب از مشتریان ثبت‌شده',
                                ),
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
                                        c.phone.isEmpty
                                            ? c.name
                                            : '${c.name} — ${c.phone}',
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
                              const SizedBox(height: 12),
                              BizButton(
                                label: 'ساخت سریع مشتری جدید',
                                icon: HugeIcons.strokeRoundedUserAdd01,
                                dark: true,
                                expand: true,
                                onPressed: _quickCreateCustomer,
                              ),
                              const SizedBox(height: 12),
                            ],
                            BizTextField(
                              controller: _customer,
                              label: _isCashSale
                                  ? 'نام روی فاکتور (اختیاری)'
                                  : 'نام روی فاکتور *',
                              hint: _isCashSale ? 'فروش نقدی' : null,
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
                                const SizedBox(width: 10),
                                Expanded(
                                  child: BizTextField(
                                    controller: _national,
                                    label: 'کد ملی/اقتصادی',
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
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      // ۳ آیتم‌ها
                      _section(
                        index: 2,
                        title: 'آیتم‌ها',
                        subtitle: _items.isEmpty
                            ? 'هنوز آیتمی اضافه نشده'
                            : '${FaNum.ofInt(_items.length)} ردیف · ${Fmt.money(draft.subtotal)}',
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: BizButton(
                                    label: 'افزودن از انبار',
                                    icon: HugeIcons.strokeRoundedPackage,
                                    dark: true,
                                    expand: true,
                                    onPressed: _pickFromInventory,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: BizButton(
                                    label: 'خدمت / ردیف دستی',
                                    icon: HugeIcons.strokeRoundedAdd01,
                                    expand: true,
                                    onPressed: () => _addItem(),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            if (_items.isEmpty)
                              const BizEmptyState(
                                icon3d: 'invoice',
                                title: 'آیتمی در فاکتور نیست',
                                message:
                                    'از انبار کالا انتخاب کنید یا یک خدمت/ردیف دستی اضافه کنید.',
                              )
                            else
                              for (var i = 0; i < _items.length; i++)
                                _ItemEntrance(
                                  key: ValueKey('item-${_items[i].id}'),
                                  child: _itemCard(i),
                                ),
                            const SizedBox(height: 4),
                            OutlinedButton.icon(
                              key: const ValueKey('invoice-add-next-item'),
                              onPressed: () => _addItem(),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: BizColors.limeDeep,
                                side: const BorderSide(
                                  color: BizColors.limeDeep,
                                ),
                                padding: const EdgeInsets.symmetric(
                                  vertical: 14,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(16),
                                ),
                              ),
                              icon: const HugeIcon(
                                icon: HugeIcons.strokeRoundedAdd01,
                                color: BizColors.limeDeep,
                                size: 18,
                              ),
                              label: Text(
                                'خدمت / کالای جدید',
                                style: vazir(
                                  13.5,
                                  BizColors.limeDeep,
                                  weight: FontWeight.w900,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      // ۴ تنظیمات و تسویه
                      _section(
                        index: 3,
                        title: 'تنظیمات و تسویه',
                        subtitle:
                            'مالیات ${FaNum.convert(amountText(parseAmount(_taxPercent.text)))}٪ · '
                            '${_roundingUnit > 0 ? 'رند ${FaNum.convert(amountText(_roundingUnit))} تومان' : 'بدون رند'} · تخفیف کل',
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: BizTextField(
                                    controller: _taxPercent,
                                    label: 'مالیات کل',
                                    suffix: '٪',
                                    keyboardType: TextInputType.number,
                                    onChanged: (_) => setState(() {}),
                                  ),
                                ),
                                const SizedBox(width: 10),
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
                            Text(
                              'رند شدن مبلغ نهایی',
                              style: vazir(
                                13,
                                pal.textSecondary,
                                weight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                for (final unit in [0, 100, 500, 1000, 5000])
                                  BizChip(
                                    label: unit == 0
                                        ? 'بدون رند'
                                        : '${FaNum.convert('$unit')} تومان',
                                    color: BizColors.limeDeep,
                                    selected: _roundingUnit == unit,
                                    onTap: () =>
                                        setState(() => _roundingUnit = unit),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 14),
                            Row(
                              children: [
                                Expanded(
                                  flex: 2,
                                  child: BizTextField(
                                    controller: _totalDiscount,
                                    label: 'تخفیف کل',
                                    suffix: _discountIsPercent ? '٪' : 'تومان',
                                    keyboardType: TextInputType.number,
                                    onChanged: (_) => setState(() {}),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Padding(
                                    padding: const EdgeInsets.only(bottom: 12),
                                    child: Row(
                                      children: [
                                        Expanded(
                                          child: _modeButton(
                                            label: 'تومان',
                                            selected: !_discountIsPercent,
                                            onTap: () => setState(
                                              () => _discountIsPercent = false,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 6),
                                        Expanded(
                                          child: _modeButton(
                                            label: '٪',
                                            selected: _discountIsPercent,
                                            onTap: () => setState(
                                              () => _discountIsPercent = true,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            Text(
                              'نحوه تسویه',
                              style: vazir(
                                13,
                                pal.textSecondary,
                                weight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                Expanded(
                                  child: _modeButton(
                                    label: 'تسویه تا چند روز',
                                    selected: _settlementByDays,
                                    onTap: () => setState(
                                      () => _settlementByDays = true,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: _modeButton(
                                    label: 'تاریخ مشخص',
                                    selected: !_settlementByDays,
                                    onTap: () => setState(
                                      () => _settlementByDays = false,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            if (_settlementByDays)
                              BizTextField(
                                controller: _settlementDays,
                                label: 'تسویه تا چند روز دیگر؟',
                                suffix: 'روز',
                                keyboardType: TextInputType.number,
                                onChanged: (v) {
                                  final days = parseAmount(v).toInt();
                                  setState(() {
                                    _dueAt = days > 0
                                        ? DateTime(
                                            _issuedAt.year,
                                            _issuedAt.month,
                                            _issuedAt.day,
                                          ).add(Duration(days: days))
                                        : null;
                                  });
                                },
                              )
                            else
                              _dateField(
                                label: 'تاریخ تسویه (شمسی)',
                                value: _dueAt == null
                                    ? 'بدون سررسید'
                                    : JalaliDate.fromDateTime(_dueAt!).long,
                                onTap: () => _pickJalaliDate(due: true),
                                onClear: _dueAt == null
                                    ? null
                                    : () => setState(() {
                                        _dueAt = null;
                                        _settlementDays.clear();
                                      }),
                              ),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                for (final (label, date)
                                    in _settlementPresets())
                                  BizChip(
                                    label: label,
                                    color: BizColors.limeDeep,
                                    selected:
                                        _dueAt != null &&
                                        _dueAt!.year == date.year &&
                                        _dueAt!.month == date.month &&
                                        _dueAt!.day == date.day,
                                    onTap: () => _setDue(date),
                                  ),
                                BizChip(
                                  label: 'بدون سررسید',
                                  color: pal.textMuted,
                                  selected: _dueAt == null,
                                  onTap: () => setState(() {
                                    _dueAt = null;
                                    _settlementDays.clear();
                                  }),
                                ),
                              ],
                            ),
                            if (_dueAt != null) ...[
                              const SizedBox(height: 10),
                              Text(
                                'سررسید: ${JalaliDate.fromDateTime(_dueAt!).long}',
                                style: vazir(
                                  12.5,
                                  BizColors.limeDeep,
                                  weight: FontWeight.w800,
                                ),
                              ),
                            ],
                            if (_dueAt != null &&
                                provider.invoiceSettings.reminderMessage
                                    .trim()
                                    .isNotEmpty) ...[
                              const SizedBox(height: 10),
                              Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: BizColors.blackGlass,
                                  borderRadius: BorderRadius.circular(16),
                                ),
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    Row(
                                      children: [
                                        const HugeIcon(
                                          icon: HugeIcons
                                              .strokeRoundedNotification01,
                                          color: BizColors.lime,
                                          size: 17,
                                        ),
                                        const SizedBox(width: 7),
                                        Expanded(
                                          child: Text(
                                            'پیام یادآوری سررسید',
                                            style: vazir(
                                              12.5,
                                              BizColors.lime,
                                              weight: FontWeight.w800,
                                            ),
                                          ),
                                        ),
                                        InkWell(
                                          onTap: () async {
                                            await Clipboard.setData(
                                              ClipboardData(
                                                text: _reminderText(provider),
                                              ),
                                            );
                                            if (context.mounted) {
                                              showBizSnack(
                                                context,
                                                'متن پیام یادآوری کپی شد.',
                                              );
                                            }
                                          },
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              const HugeIcon(
                                                icon: HugeIcons
                                                    .strokeRoundedCopy01,
                                                color: Colors.white,
                                                size: 15,
                                              ),
                                              const SizedBox(width: 4),
                                              Text(
                                                'کپی',
                                                style: vazir(12, Colors.white),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      _reminderText(provider),
                                      style: vazir(
                                        12.5,
                                        Colors.white.withValues(alpha: .85),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                            const SizedBox(height: 14),
                            BizTextField(
                              controller: _terms,
                              label: 'شرایط پرداخت',
                              hint: 'مثلاً: ۵۰٪ پیش‌پرداخت، مابقی هنگام تحویل',
                              onChanged: (_) => setState(() {}),
                            ),
                            BizTextField(
                              controller: _notes,
                              label: 'یادداشت چاپی روی فاکتور',
                              maxLines: 2,
                              onChanged: (_) => setState(() {}),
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
                          ],
                        ),
                      ),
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
                            message:
                                'پرداخت‌های جزئی این فاکتور اینجا نمایش داده می‌شود.',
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
                                      icon: HugeIcons
                                          .strokeRoundedCheckmarkCircle02,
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
                                        await provider.removePayment(
                                          existing.id,
                                          p.id,
                                        );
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
                              style: vazir(
                                14,
                                pal.danger,
                                weight: FontWeight.w900,
                              ),
                            ),
                          ),
                      ],
                      const SectionTitle('سربرگ فاکتور'),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final t in LetterheadTemplate.values)
                            BizChip(
                              label: t.label,
                              color: _letterhead == t
                                  ? BizColors.limeDeep
                                  : pal.textSecondary,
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
                                'پیش‌نمایش زنده سربرگ',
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
                              onChanged: (v) =>
                                  setState(() => _showPreview = v),
                            ),
                          ],
                        ),
                      ),
                      if (_showPreview)
                        InvoicePreview(
                          invoice: draft,
                          profile: provider.profile,
                        ),
                      const SizedBox(height: 14),
                      // قابل پرداخت — آخر صفحه، باکس لیکوئید گلس تیره
                      GlassPanel(
                        dark: true,
                        radius: 24,
                        padding: const EdgeInsets.all(18),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _darkSumRow('جمع اقلام', draft.subtotal),
                            if (draft.itemsDiscount > 0)
                              _darkSumRow('تخفیف اقلام', -draft.itemsDiscount),
                            if (draft.totalDiscount > 0)
                              _darkSumRow('تخفیف کل', -draft.totalDiscount),
                            if (draft.itemsTax > 0)
                              _darkSumRow('مالیات اقلام', draft.itemsTax),
                            if (draft.invoiceTax > 0)
                              _darkSumRow('مالیات کل', draft.invoiceTax),
                            if (draft.shippingCost > 0)
                              _darkSumRow('ارسال', draft.shippingCost),
                            if (draft.roundingAmount != 0)
                              _darkSumRow('رند شدن', draft.roundingAmount),
                            const Divider(color: Colors.white24, height: 20),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  'قابل پرداخت',
                                  style: vazir(
                                    14,
                                    Colors.white,
                                    weight: FontWeight.w800,
                                  ),
                                ),
                                CounterText(
                                  value: draft.grandTotal,
                                  money: true,
                                  style: lalezar(22, BizColors.lime),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'به حروف: ${moneyInWords(draft.grandTotal)}',
                              style: vazir(
                                12,
                                Colors.white.withValues(alpha: .65),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      // صدور و پیش‌نویس: آخر اسکرول
                      Row(
                        children: [
                          Expanded(
                            flex: 3,
                            child: FilledButton(
                              key: _issueButtonKey,
                              onPressed: _issueInvoice,
                              style: FilledButton.styleFrom(
                                backgroundColor: BizColors.lime,
                                foregroundColor: BizColors.onLime,
                                padding: const EdgeInsets.symmetric(
                                  vertical: 15,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(18),
                                ),
                              ),
                              child: Text(
                                'صدور فاکتور',
                                style: vazir(
                                  13.5,
                                  BizColors.onLime,
                                  weight: FontWeight.w900,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            flex: 2,
                            child: OutlinedButton(
                              onPressed: () async {
                                final saved = await _save(draft: true);
                                if (saved == null || !mounted) return;
                                if (context.canPop()) context.pop();
                              },
                              style: OutlinedButton.styleFrom(
                                foregroundColor: pal.textPrimary,
                                side: BorderSide(color: pal.border),
                                backgroundColor: pal.surface,
                                padding: const EdgeInsets.symmetric(
                                  vertical: 15,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(18),
                                ),
                              ),
                              child: Text(
                                'ذخیره پیش‌نویس',
                                style: vazir(
                                  13.5,
                                  pal.textPrimary,
                                  weight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  /// متن پیام یادآوری سررسید با جای‌نگهدارهای پرشده از روی فرم.
  String _reminderText(BusinessSuiteProvider provider) {
    final draft = _draft(context.read<AppDatabase>());
    return provider.invoiceSettings.renderReminder(
      customerName: draft.customerName.isEmpty ? 'مشتری' : draft.customerName,
      invoiceNumber: FaNum.convert(draft.number.isEmpty ? '—' : draft.number),
      amountText: Fmt.money(draft.remaining),
      dueDateText: _dueAt == null ? '—' : JalaliDate.fromDateTime(_dueAt!).long,
    );
  }

  List<(String, DateTime)> _settlementPresets() {
    final base = DateTime(_issuedAt.year, _issuedAt.month, _issuedAt.day);
    final jalali = JalaliDate.fromDateTime(base);
    final endOfMonth = JalaliDate(
      jalali.year,
      jalali.month,
      jalali.monthLength,
    ).toDateTime();
    return [
      ('فردا', base.add(const Duration(days: 1))),
      ('هفته دیگر', base.add(const Duration(days: 7))),
      (
        'آخر ماه',
        endOfMonth.isAfter(base)
            ? endOfMonth
            : jalali
                  .addMonths(1)
                  .let(
                    (j) =>
                        JalaliDate(j.year, j.month, j.monthLength).toDateTime(),
                  ),
      ),
      ('دو ماهه', jalali.addMonths(2).toDateTime()),
      ('سه ماهه', jalali.addMonths(3).toDateTime()),
      ('شش ماهه', jalali.addMonths(6).toDateTime()),
    ];
  }

  Widget _section({
    required int index,
    required String title,
    required String subtitle,
    required Widget child,
  }) {
    final pal = context.pal;
    final expanded = _expanded[index];
    return BizCard(
      padding: EdgeInsets.zero,
      radius: 24,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            onTap: () => setState(() => _expanded[index] = !expanded),
            borderRadius: BorderRadius.circular(24),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
              child: Row(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: BizColors.blackGlass,
                      borderRadius: BorderRadius.circular(11),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      FaNum.ofInt(index + 1),
                      style: lalezar(15, BizColors.lime),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: vazir(
                            15,
                            pal.textPrimary,
                            weight: FontWeight.w900,
                          ),
                        ),
                        Text(
                          subtitle,
                          style: vazir(11.5, pal.textMuted),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  HugeIcon(
                    icon: expanded
                        ? HugeIcons.strokeRoundedArrowUp01
                        : HugeIcons.strokeRoundedArrowDown01,
                    color: pal.textMuted,
                    size: 20,
                  ),
                ],
              ),
            ),
          ),
          if (expanded)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: child,
            ),
        ],
      ),
    );
  }

  Widget _modeButton({
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    final pal = context.pal;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
        decoration: BoxDecoration(
          color: selected ? BizColors.blackGlass : pal.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? BizColors.blackGlass : pal.border,
          ),
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          style: vazir(
            13,
            selected ? BizColors.lime : pal.textPrimary,
            weight: FontWeight.w800,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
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
    final provider = context.read<BusinessSuiteProvider>();
    final item = _items[index];
    final invSettings = provider.invoiceSettings;
    final total = item
        .toItem()
        .copyWith(
          discountPercent: invSettings.enableRowDiscount
              ? item.toItem().discountPercent
              : 0,
          taxPercent: invSettings.enableRowTax ? item.toItem().taxPercent : 0,
        )
        .total;
    final stock = provider.inventoryById(item.inventoryItemId);
    return Padding(
      key: _itemKeys.putIfAbsent(item.id, () => GlobalKey()),
      padding: const EdgeInsets.only(bottom: 12),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: pal.background,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: pal.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'ردیف ${FaNum.ofInt(index + 1)}'
                    '${stock != null ? ' · از انبار (موجودی ${FaNum.convert(amountText(stock.stockQty))} ${stock.unit})' : ''}',
                    style: lalezar(14, pal.textPrimary),
                  ),
                ),
                Text(
                  Fmt.money(total),
                  style: vazir(13, BizColors.limeDeep, weight: FontWeight.w900),
                ),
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
            const SizedBox(height: 6),
            BizTextField(
              controller: item.name,
              focusNode: item.nameFocus,
              textInputAction: TextInputAction.next,
              onSubmitted: (_) => item.priceFocus.requestFocus(),
              label: 'نام کالا/خدمت *',
              onChanged: (_) => setState(() {}),
            ),
            BizTextField(
              controller: item.price,
              focusNode: item.priceFocus,
              textInputAction: TextInputAction.next,
              onSubmitted: (_) => item.qtyFocus.requestFocus(),
              label: 'قیمت',
              suffix: 'تومان',
              keyboardType: TextInputType.number,
              onChanged: (_) => setState(() {}),
            ),
            Row(
              children: [
                Expanded(
                  child: BizTextField(
                    controller: item.qty,
                    focusNode: item.qtyFocus,
                    textInputAction: TextInputAction.next,
                    onSubmitted: (_) => FocusScope.of(context).unfocus(),
                    label: 'تعداد',
                    keyboardType: TextInputType.number,
                    onChanged: (_) => setState(() {}),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: UnitDropdown(
                    label: 'واحد',
                    value: item.unit,
                    units: provider.units,
                    onChanged: (v) => setState(() => item.unit = v),
                  ),
                ),
              ],
            ),
            if (invSettings.enableRowDiscount || invSettings.enableRowTax)
              Row(
                children: [
                  if (invSettings.enableRowDiscount)
                    Expanded(
                      child: BizTextField(
                        controller: item.discount,
                        label: 'تخفیف ردیف',
                        suffix: '٪',
                        keyboardType: TextInputType.number,
                        onChanged: (_) => setState(() {}),
                      ),
                    ),
                  if (invSettings.enableRowDiscount && invSettings.enableRowTax)
                    const SizedBox(width: 10),
                  if (invSettings.enableRowTax)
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

  Widget _darkSumRow(String label, num value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: vazir(13, Colors.white.withValues(alpha: .75))),
          Text(
            Fmt.money(value),
            style: vazir(13, Colors.white, weight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}

extension<T> on T {
  R let<R>(R Function(T) f) => f(this);
}

/// ورود هیرویی ردیف خدمت/کالای جدید: فید + بالا آمدن + اسکیل فنری.
class _ItemEntrance extends StatefulWidget {
  const _ItemEntrance({super.key, required this.child});
  final Widget child;

  @override
  State<_ItemEntrance> createState() => _ItemEntranceState();
}

class _ItemEntranceState extends State<_ItemEntrance>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 560),
  )..forward();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.disableAnimationsOf(context);
    if (reduce) return widget.child;
    return AnimatedBuilder(
      animation: _c,
      builder: (_, child) {
        final spring = Curves.easeOutBack.transform(_c.value);
        final fade = Curves.easeOut.transform(_c.value);
        return Opacity(
          opacity: fade.clamp(0.0, 1.0),
          child: Transform.translate(
            offset: Offset(0, 34 * (1 - spring)),
            child: Transform.scale(
              scale: 0.9 + 0.1 * spring,
              alignment: Alignment.topCenter,
              child: child,
            ),
          ),
        );
      },
      child: widget.child,
    );
  }
}
