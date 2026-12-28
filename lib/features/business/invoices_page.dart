import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:go_router/go_router.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:provider/provider.dart';
import '../../core/widgets/animated_search_border.dart';

import '../../app/theme/app_palette.dart';
import '../../core/utils/fa_num.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/jalali.dart';
import 'business_models.dart';
import 'business_profile_page.dart';
import 'business_provider.dart';
import 'invoice_form_page.dart';
import 'invoice_pdf.dart';
import 'widgets.dart';

Color invoiceStatusColor(BuildContext context, InvoiceStatus status) {
  final pal = context.pal;
  return switch (status) {
    InvoiceStatus.paid => pal.success,
    InvoiceStatus.partial => pal.warning,
    InvoiceStatus.unpaid => pal.danger,
    InvoiceStatus.draft => pal.textMuted,
  };
}

/// برچسب نمایشی وضعیت پرداخت در لیست (نیمه‌پرداخت به‌جای پرداخت جزئی).
String invoiceStatusDisplayLabel(Invoice inv) {
  if (inv.isOverdue) return 'سررسید گذشته';
  return switch (inv.effectiveStatus) {
    InvoiceStatus.paid => 'پرداخت‌شده',
    InvoiceStatus.partial => 'نیمه‌پرداخت',
    InvoiceStatus.unpaid => 'پرداخت‌نشده',
    InvoiceStatus.draft => 'پیش‌نویس',
  };
}

enum _InvoiceFilter {
  all('همه'),
  paid('پرداخت‌شده'),
  partial('نیمه‌پرداخت'),
  unpaid('پرداخت‌نشده'),
  overdue('سررسید گذشته'),
  draft('پیش‌نویس');

  const _InvoiceFilter(this.label);
  final String label;

  bool matches(Invoice inv) => switch (this) {
    _InvoiceFilter.all => true,
    _InvoiceFilter.paid => inv.effectiveStatus == InvoiceStatus.paid,
    _InvoiceFilter.partial => inv.effectiveStatus == InvoiceStatus.partial,
    _InvoiceFilter.unpaid => inv.effectiveStatus == InvoiceStatus.unpaid,
    _InvoiceFilter.overdue => inv.isOverdue,
    _InvoiceFilter.draft => inv.effectiveStatus == InvoiceStatus.draft,
  };
}

class InvoicesPage extends StatefulWidget {
  const InvoicesPage({super.key});

  @override
  State<InvoicesPage> createState() => _InvoicesPageState();
}

class _InvoicesPageState extends State<InvoicesPage> {
  _InvoiceFilter _filter = _InvoiceFilter.all;
  String _query = '';

  Timer? _searchDebounce;

  void _onQueryChanged(String value) {
    _searchDebounce?.cancel();
    if (value.isEmpty) {
      if (_query.isNotEmpty) setState(() => _query = '');
      return;
    }
    _searchDebounce = Timer(const Duration(milliseconds: 250), () {
      if (mounted) setState(() => _query = value);
    });
  }

  final _scroll = ScrollController();
  bool _hideAppBar = false;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
  }

  void _onScroll() {
    if (!_scroll.hasClients) return;
    final dir = _scroll.position.userScrollDirection;
    final hide = _scroll.offset > 24 && dir == ScrollDirection.reverse
        ? true
        : (dir == ScrollDirection.forward || _scroll.offset <= 24
              ? false
              : _hideAppBar);
    if (hide != _hideAppBar) setState(() => _hideAppBar = hide);
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _scroll.removeListener(_onScroll);
    _scroll.dispose();
    super.dispose();
  }

  void _openForm([String? invoiceId]) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => InvoiceFormPage(invoiceId: invoiceId)),
    );
  }

  bool _matchesQuery(Invoice inv, BusinessSuiteProvider provider, String q) {
    if (q.isEmpty) return true;
    final haystacks = <String>[
      inv.number,
      FaNum.convert(inv.number),
      inv.customerName,
      inv.displayTitle,
      provider.invoiceTagLabel(inv.tag),
      inv.staffName,
      inv.notes,
      for (final item in inv.items) item.name,
      // متن پیگیری‌های همان مشتری هم در جستجوی سراسری می‌آید.
      for (final f in provider.followUps)
        if (f.customerId == inv.customerId ||
            f.customerName == inv.customerName) ...[
          f.note,
          f.status.label,
          f.customerName,
        ],
    ];
    return haystacks.any((h) => h.contains(q));
  }

  Future<void> _recordPayment(Invoice invoice) async {
    final amount = TextEditingController(text: amountText(invoice.remaining));
    final note = TextEditingController();
    var method = 'کارت‌به‌کارت';
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: Text(
            'ثبت پرداخت فاکتور ${FaNum.convert(invoice.number)}',
            style: lalezar(18, ctx.pal.textPrimary),
          ),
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
            BizButton(
              label: 'ثبت پرداخت',
              onPressed: () => Navigator.pop(ctx, true),
            ),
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
    if (mounted) showBizSnack(context, 'پرداخت ثبت شد.');
  }

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final provider = context.watch<BusinessSuiteProvider>();
    final all = provider.invoices;
    final q = _query.trim();
    final visible = all
        .where((inv) => _filter.matches(inv) && _matchesQuery(inv, provider, q))
        .toList();
    final openCount = all.where((i) => i.remaining > 0).length;
    final overdueCount = all.where((i) => i.isOverdue).length;
    final resultsTotal = visible.fold<num>(0, (s, i) => s + i.grandTotal);
    final debtorsRemaining = visible.fold<num>(0, (s, i) => s + i.remaining);

    return BizScaffold(
      hideAppBar: _hideAppBar,
      title: 'فاکتورها',
      actions: [
        IconButton(
          tooltip: 'پروفایل کسب‌وکار و سربرگ',
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const BusinessProfilePage()),
          ),
          icon: HugeIcon(
            icon: HugeIcons.strokeRoundedSettings01,
            color: pal.textPrimary,
            size: 22,
          ),
        ),
      ],
      body: !provider.loaded
          ? const BizSkeletonList()
          : Column(
              children: [
                Expanded(
                  child: CustomScrollView(
                    controller: _scroll,
                    slivers: [
                      SliverPadding(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
                        sliver: SliverList.list(
                          children: [
                            Text(
                              '${FaNum.ofInt(openCount)} فاکتور باز · '
                              '${FaNum.ofInt(overdueCount)} سررسید گذشته',
                              style: vazir(12.5, pal.textSecondary),
                            ),
                            const SizedBox(height: 12),
                            AnimatedSearchBottomBorder(
                              child: TextField(
                                onChanged: _onQueryChanged,
                                style: vazir(14, pal.textPrimary),
                                decoration: InputDecoration(
                                  hintText:
                                      'جستجو در فاکتور، مشتری، کالا، پیگیری…',
                                  hintStyle: vazir(13, pal.textMuted),
                                  prefixIcon: SizedBox(
                                    width: 44,
                                    height: 44,
                                    child: Center(
                                      child: HugeIcon(
                                        icon: HugeIcons.strokeRoundedSearch01,
                                        color: pal.textMuted,
                                        size: 20,
                                      ),
                                    ),
                                  ),
                                  prefixIconConstraints: const BoxConstraints(
                                    maxWidth: 48,
                                    maxHeight: 48,
                                  ),
                                  filled: true,
                                  fillColor: pal.surface,
                                  border: InputBorder.none,
                                  enabledBorder: InputBorder.none,
                                  focusedBorder: InputBorder.none,
                                ),
                              ),
                            ),
                            const SizedBox(height: 12),
                            ChipFilterRow(
                              children: [
                                for (final f in _InvoiceFilter.values)
                                  TagChip(
                                    label: f.label,
                                    colorValue: switch (f) {
                                      _InvoiceFilter.all => 0xFF141416,
                                      _InvoiceFilter.paid => 0xFF2E9E7B,
                                      _InvoiceFilter.partial => 0xFFE8A13A,
                                      _InvoiceFilter.unpaid => 0xFFE05252,
                                      _InvoiceFilter.overdue => 0xFFB3261E,
                                      _InvoiceFilter.draft => 0xFF9E9E9E,
                                    },
                                    showDot: f != _InvoiceFilter.all,
                                    selected: _filter == f,
                                    onTap: () => setState(() => _filter = f),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    'فاکتورهای اخیر',
                                    style: lalezar(17, pal.textPrimary),
                                  ),
                                ),
                                Text(
                                  'چاپ و اشتراک',
                                  style: vazir(
                                    12,
                                    BizColors.limeDeep,
                                    weight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                          ],
                        ),
                      ),
                      if (visible.isEmpty)
                        SliverPadding(
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                          sliver: SliverToBoxAdapter(
                            child: BizEmptyState(
                              icon3d: 'invoice',
                              title: all.isEmpty
                                  ? 'هنوز فاکتوری ثبت نشده'
                                  : 'فاکتوری پیدا نشد',
                              message: all.isEmpty
                                  ? 'اولین فاکتور را با سربرگ اختصاصی کسب‌وکارتان صادر کنید.'
                                  : 'فیلتر یا عبارت جستجو را تغییر دهید.',
                              actionLabel: all.isEmpty ? 'صدور فاکتور' : null,
                              onAction: all.isEmpty
                                  ? () => context.push('/invoices/new')
                                  : null,
                            ),
                          ),
                        )
                      else
                        SliverPadding(
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                          sliver: SliverList.builder(
                            itemCount: visible.length,
                            itemBuilder: (context, i) => _listCardSegment(
                              index: i,
                              count: visible.length,
                              child: Column(
                                children: [
                                  if (i > 0)
                                    Divider(height: 1, color: pal.border),
                                  _invoiceRow(visible[i], provider),
                                ],
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                // فوتر مشکی جمع نتایج
                Container(
                  margin: const EdgeInsets.fromLTRB(16, 0, 16, 118),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 14,
                  ),
                  decoration: BoxDecoration(
                    color: BizColors.blackGlass,
                    borderRadius: BorderRadius.circular(22),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'جمع نتایج · مانده بدهکاران ${Fmt.compactMoneyShort(debtorsRemaining)}',
                              style: vazir(12, BizColors.lime),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            Text(
                              Fmt.money(resultsTotal),
                              style: lalezar(19, Colors.white),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFE05252).withValues(alpha: .22),
                          borderRadius: BorderRadius.circular(99),
                        ),
                        child: Text(
                          'مانده ${Fmt.compactMoneyShort(debtorsRemaining)}',
                          style: vazir(
                            11.5,
                            const Color(0xFFFFB3A3),
                            weight: FontWeight.w800,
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

  /// قطعهٔ کارت فهرست تنبل: همان سطح/حاشیه/گردی BizCard، ولی هر ردیف
  /// جدا ساخته می‌شود تا SliverList.builder فقط ردیف‌های دیده‌شده را بسازد.
  Widget _listCardSegment({
    required int index,
    required int count,
    required Widget child,
  }) {
    final pal = context.pal;
    final first = index == 0;
    final last = index == count - 1;
    final side = BorderSide(color: pal.border);
    return Container(
      padding: EdgeInsets.fromLTRB(14, first ? 4 : 0, 14, last ? 4 : 0),
      decoration: BoxDecoration(
        color: pal.surface,
        borderRadius: BorderRadius.vertical(
          top: first ? const Radius.circular(20) : Radius.zero,
          bottom: last ? const Radius.circular(20) : Radius.zero,
        ),
        border: Border(
          left: side,
          right: side,
          top: first ? side : BorderSide.none,
          bottom: last ? side : BorderSide.none,
        ),
      ),
      child: child,
    );
  }

  Widget _invoiceRow(Invoice inv, BusinessSuiteProvider provider) {
    final pal = context.pal;
    final status = inv.effectiveStatus;
    return InkWell(
      onTap: () => _openForm(inv.id),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Column(
          children: [
            Row(
              children: [
                const Biz3dIcon('invoice', size: 46),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        inv.isCashSale && inv.customerName.isEmpty
                            ? 'فروش نقدی'
                            : inv.customerName,
                        style: vazir(
                          15,
                          pal.textPrimary,
                          weight: FontWeight.w800,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        'فاکتور ${FaNum.convert(inv.number)} · '
                        '${JalaliDate.fromDateTime(inv.issuedAt).long}',
                        style: vazir(12, pal.textSecondary),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      Fmt.compactMoneyShort(inv.grandTotal),
                      style: lalezar(16, pal.textPrimary),
                    ),
                    Text(
                      inv.remaining > 0
                          ? 'مانده ${Fmt.compactMoneyShort(inv.remaining)}'
                          : 'تسویه‌شده',
                      style: vazir(
                        11.5,
                        inv.remaining > 0 ? pal.danger : pal.success,
                        weight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        BizChip(
                          label: invoiceStatusDisplayLabel(inv),
                          color: inv.isOverdue
                              ? pal.danger
                              : invoiceStatusColor(context, status),
                        ),
                        if (inv.tag != InvoiceTag.none) ...[
                          const SizedBox(width: 8),
                          TagChip(
                            label: provider.invoiceTagLabel(inv.tag),
                            colorValue: inv.tag.colorValue,
                            showDot: false,
                          ),
                        ],
                        if (inv.dueAt != null && inv.remaining > 0) ...[
                          const SizedBox(width: 8),
                          Text(
                            'سررسید ${JalaliDate.fromDateTime(inv.dueAt!).short}',
                            style: vazir(11.5, pal.textMuted),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                if (inv.effectiveStatus != InvoiceStatus.draft)
                  IconButton(
                    tooltip: 'چاپ',
                    visualDensity: VisualDensity.compact,
                    onPressed: () => printInvoicePdf(
                      inv,
                      provider.profile,
                      settings: provider.appSettings,
                      customerBalance: provider.customerBalanceForInvoice(inv),
                      itemBarcodes: provider.itemBarcodesFor(inv),
                    ),
                    icon: HugeIcon(
                      icon: HugeIcons.strokeRoundedPrinter,
                      color: pal.textSecondary,
                      size: 19,
                    ),
                  ),
                if (inv.effectiveStatus != InvoiceStatus.draft)
                  IconButton(
                    tooltip: 'اشتراک‌گذاری PDF',
                    visualDensity: VisualDensity.compact,
                    onPressed: () => shareInvoicePdf(
                      inv,
                      provider.profile,
                      settings: provider.appSettings,
                      customerBalance: provider.customerBalanceForInvoice(inv),
                      itemBarcodes: provider.itemBarcodesFor(inv),
                    ),
                    icon: HugeIcon(
                      icon: HugeIcons.strokeRoundedShare08,
                      color: pal.textSecondary,
                      size: 19,
                    ),
                  ),
                PopupMenuButton<String>(
                  icon: HugeIcon(
                    icon: HugeIcons.strokeRoundedMoreVertical,
                    color: pal.textMuted,
                    size: 20,
                  ),
                  onSelected: (action) async {
                    switch (action) {
                      case 'edit':
                        _openForm(inv.id);
                      case 'duplicate':
                        await provider.duplicateInvoice(inv.id);
                        if (mounted) {
                          showBizSnack(
                            context,
                            'نسخه تکراری به‌صورت پیش‌نویس ساخته شد.',
                          );
                        }
                      case 'pay':
                        await _recordPayment(inv);
                      case 'paid':
                        await provider.markInvoicePaid(inv.id);
                        if (mounted) showBizSnack(context, 'فاکتور تسویه شد.');
                      case 'pdf':
                        await shareInvoicePdf(
                          inv,
                          provider.profile,
                          settings: provider.appSettings,
                          customerBalance: provider.customerBalanceForInvoice(
                            inv,
                          ),
                          itemBarcodes: provider.itemBarcodesFor(inv),
                        );
                      case 'print':
                        await printInvoicePdf(
                          inv,
                          provider.profile,
                          settings: provider.appSettings,
                          customerBalance: provider.customerBalanceForInvoice(
                            inv,
                          ),
                          itemBarcodes: provider.itemBarcodesFor(inv),
                        );
                      case 'delete':
                        await provider.deleteInvoice(inv.id);
                        if (mounted) showBizSnack(context, 'فاکتور حذف شد.');
                    }
                  },
                  itemBuilder: (_) => [
                    _menu('edit', 'ویرایش'),
                    _menu('duplicate', 'تکثیر فاکتور'),
                    if (inv.remaining > 0) _menu('pay', 'ثبت پرداخت جزئی'),
                    if (inv.remaining > 0) _menu('paid', 'تسویه کامل'),
                    _menu('pdf', 'اشتراک‌گذاری PDF'),
                    _menu('print', 'چاپ'),
                    _menu('delete', 'حذف'),
                  ],
                ),
              ],
            ),
            if (inv.grandTotal > 0 && inv.paidAmount > 0) ...[
              const SizedBox(height: 6),
              ClipRRect(
                borderRadius: BorderRadius.circular(99),
                child: LinearProgressIndicator(
                  value: (inv.paidAmount / inv.grandTotal)
                      .clamp(0, 1)
                      .toDouble(),
                  minHeight: 6,
                  backgroundColor: pal.border,
                  color: BizColors.limeDeep,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  PopupMenuItem<String> _menu(String value, String label) => PopupMenuItem(
    value: value,
    child: Text(label, style: vazir(13.5, context.pal.textPrimary)),
  );
}
