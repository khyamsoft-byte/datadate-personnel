import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:provider/provider.dart';

import '../../app/theme/app_palette.dart';
import '../../core/utils/fa_num.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/jalali.dart';
import '../../data/local/app_database.dart';
import 'business_models.dart';
import 'business_provider.dart';
import 'invoice_form_page.dart';
import 'invoice_pdf.dart';
import 'invoices_page.dart' show invoiceStatusColor;
import 'widgets.dart';

enum _SortMode {
  newest('جدیدترین'),
  oldest('قدیمی‌ترین'),
  highest('بیشترین مبلغ'),
  lowest('کمترین مبلغ'),
  mostRemaining('بیشترین مانده');

  const _SortMode(this.label);
  final String label;
}

/// تاریخچه فاکتورها: جستجو، فیلتر وضعیت/بازه/مشتری/پرسنل، مرتب‌سازی و جمع‌ها.
class InvoiceHistoryPage extends StatefulWidget {
  const InvoiceHistoryPage({super.key});

  @override
  State<InvoiceHistoryPage> createState() => _InvoiceHistoryPageState();
}

class _InvoiceHistoryPageState extends State<InvoiceHistoryPage> {
  String _query = '';
  InvoiceStatus? _status;
  String? _customerId;
  String? _staffId;
  DateTime? _from;
  DateTime? _to;
  _SortMode _sort = _SortMode.newest;

  Future<void> _pickRange() async {
    final range = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
      initialDateRange: _from != null && _to != null
          ? DateTimeRange(start: _from!, end: _to!)
          : null,
      helpText: 'بازه تاریخ صدور',
      cancelText: 'لغو',
      confirmText: 'تأیید',
      saveText: 'تأیید',
    );
    if (range != null && mounted) {
      setState(() {
        _from = range.start;
        _to = range.end.add(const Duration(days: 1));
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final provider = context.watch<BusinessSuiteProvider>();
    final db = context.watch<AppDatabase>();

    final visible =
        provider.invoices.where((inv) {
          if (_status != null && inv.effectiveStatus != _status) return false;
          if (_customerId != null && inv.customerId != _customerId)
            return false;
          if (_staffId != null && inv.staffId != _staffId) return false;
          if (_from != null && inv.issuedAt.isBefore(_from!)) return false;
          if (_to != null && !inv.issuedAt.isBefore(_to!)) return false;
          if (_query.isEmpty) return true;
          return inv.customerName.contains(_query) ||
              inv.number.contains(_query) ||
              inv.staffName.contains(_query) ||
              inv.items.any((i) => i.name.contains(_query));
        }).toList()..sort(
          (a, b) => switch (_sort) {
            _SortMode.newest => b.issuedAt.compareTo(a.issuedAt),
            _SortMode.oldest => a.issuedAt.compareTo(b.issuedAt),
            _SortMode.highest => b.grandTotal.compareTo(a.grandTotal),
            _SortMode.lowest => a.grandTotal.compareTo(b.grandTotal),
            _SortMode.mostRemaining => b.remaining.compareTo(a.remaining),
          },
        );

    final total = visible.fold<num>(0, (s, i) => s + i.grandTotal);
    final collected = visible.fold<num>(0, (s, i) => s + i.paidAmount);
    final remaining = visible.fold<num>(0, (s, i) => s + i.remaining);

    return BizScaffold(
      title: 'تاریخچه فاکتورها',
      body: !provider.loaded
          ? const BizSkeletonList()
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 36),
              children: [
                BizHero(
                  title: '${FaNum.ofInt(visible.length)} فاکتور',
                  subtitle: 'جمع: ${Fmt.money(total)}',
                  trailing: const Biz3dIcon('invoice', size: 80),
                  child: Row(
                    children: [
                      _heroStat('دریافت‌شده', collected),
                      _heroStat('مانده', remaining),
                      _heroStat(
                        'میانگین فاکتور',
                        visible.isEmpty ? 0 : total / visible.length,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                TextField(
                  onChanged: (v) => setState(() => _query = v.trim()),
                  style: vazir(14, pal.textPrimary),
                  decoration: InputDecoration(
                    hintText: 'جستجو: مشتری، شماره، پرسنل یا قلم فاکتور',
                    hintStyle: vazir(13, pal.textMuted),
                    prefixIcon: HugeIcon(
                      icon: HugeIcons.strokeRoundedSearch01,
                      color: pal.textMuted,
                      size: 20,
                    ),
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
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    BizChip(
                      label: 'همه وضعیت‌ها',
                      color: pal.textSecondary,
                      selected: _status == null,
                      onTap: () => setState(() => _status = null),
                    ),
                    for (final s in InvoiceStatus.values)
                      BizChip(
                        label: s.label,
                        color: invoiceStatusColor(context, s),
                        selected: _status == s,
                        onTap: () => setState(() => _status = s),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _dropdown<String?>(
                        label: 'مشتری',
                        value: _customerId,
                        items: [
                          const DropdownMenuItem(
                            value: null,
                            child: Text('همه مشتری‌ها'),
                          ),
                          for (final c in provider.customers)
                            DropdownMenuItem(value: c.id, child: Text(c.name)),
                        ],
                        onChanged: (v) => setState(() => _customerId = v),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _dropdown<String?>(
                        label: 'پرسنل',
                        value: _staffId,
                        items: [
                          const DropdownMenuItem(
                            value: null,
                            child: Text('همه پرسنل'),
                          ),
                          for (final e in db.employees.where((e) => e.isActive))
                            DropdownMenuItem(
                              value: e.id,
                              child: Text(e.fullName),
                            ),
                        ],
                        onChanged: (v) => setState(() => _staffId = v),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: BizButton(
                        label: _from == null
                            ? 'بازه تاریخ'
                            : '${JalaliDate.fromDateTime(_from!).numeric} تا ${JalaliDate.fromDateTime(_to!.subtract(const Duration(days: 1))).numeric}',
                        icon: HugeIcons.strokeRoundedCalendarRange,
                        dark: true,
                        expand: true,
                        onPressed: _pickRange,
                      ),
                    ),
                    if (_from != null) ...[
                      const SizedBox(width: 8),
                      BizChip(
                        label: 'حذف بازه',
                        color: pal.danger,
                        onTap: () => setState(() {
                          _from = null;
                          _to = null;
                        }),
                      ),
                    ],
                    const SizedBox(width: 10),
                    Expanded(
                      child: _dropdown<_SortMode>(
                        label: 'مرتب‌سازی',
                        value: _sort,
                        items: [
                          for (final mode in _SortMode.values)
                            DropdownMenuItem(
                              value: mode,
                              child: Text(mode.label),
                            ),
                        ],
                        onChanged: (v) =>
                            setState(() => _sort = v ?? _SortMode.newest),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                if (visible.isEmpty)
                  const BizEmptyState(
                    icon3d: 'invoice',
                    title: 'فاکتوری با این فیلترها نیست',
                    message:
                        'فیلترها را کمتر کنید یا بازه تاریخ را بزرگ‌تر بگیرید.',
                  )
                else
                  for (var i = 0; i < visible.length; i++) ...[
                    StaggeredEntrance(
                      index: i,
                      child: _card(visible[i], provider),
                    ),
                    const SizedBox(height: 10),
                  ],
              ],
            ),
    );
  }

  Widget _heroStat(String label, num value) => Expanded(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: vazir(11.5, Colors.white.withValues(alpha: .6))),
        CounterText(
          value: value,
          money: true,
          style: lalezar(16, BizColors.lime),
        ),
      ],
    ),
  );

  Widget _dropdown<T>({
    required String label,
    required T value,
    required List<DropdownMenuItem<T>> items,
    required ValueChanged<T?> onChanged,
  }) {
    final pal = context.pal;
    return DropdownButtonFormField<T>(
      initialValue: value,
      decoration: InputDecoration(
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
      ),
      style: vazir(13.5, pal.textPrimary),
      items: items,
      onChanged: onChanged,
    );
  }

  Widget _card(Invoice inv, BusinessSuiteProvider provider) {
    final pal = context.pal;
    return PressableScale(
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => InvoiceFormPage(invoiceId: inv.id)),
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
                        inv.customerName,
                        style: vazir(
                          15,
                          pal.textPrimary,
                          weight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        'شماره ${FaNum.convert(inv.number)} | ${JalaliDate.fromDateTime(inv.issuedAt).long}'
                        '${inv.staffName.isEmpty ? '' : ' | ${inv.staffName}'}',
                        style: vazir(12, pal.textSecondary),
                      ),
                    ],
                  ),
                ),
                BizChip(
                  label: inv.effectiveStatus.label,
                  color: invoiceStatusColor(context, inv.effectiveStatus),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  Fmt.money(inv.grandTotal),
                  style: lalezar(17, pal.textPrimary),
                ),
                if (inv.remaining > 0)
                  Text(
                    'مانده ${Fmt.money(inv.remaining)}',
                    style: vazir(12.5, pal.danger, weight: FontWeight.w700),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              children: [
                BizChip(
                  label: 'چاپ مجدد',
                  color: BizColors.limeDeep,
                  onTap: () => printInvoicePdf(
                    inv,
                    provider.profile,
                    settings: provider.appSettings,
                    customerBalance: provider.customerBalanceForInvoice(inv),
                    itemBarcodes: provider.itemBarcodesFor(inv),
                  ),
                ),
                BizChip(
                  label: 'اشتراک PDF',
                  color: BizColors.limeDeep,
                  onTap: () => shareInvoicePdf(
                    inv,
                    provider.profile,
                    settings: provider.appSettings,
                    customerBalance: provider.customerBalanceForInvoice(inv),
                    itemBarcodes: provider.itemBarcodesFor(inv),
                  ),
                ),
                BizChip(
                  label: 'تکثیر',
                  color: pal.textSecondary,
                  onTap: () async {
                    await provider.duplicateInvoice(inv.id);
                    if (mounted) {
                      showBizSnack(
                        context,
                        'نسخه تکراری به‌صورت پیش‌نویس ساخته شد.',
                      );
                    }
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
