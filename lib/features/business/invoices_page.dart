import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:provider/provider.dart';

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

class InvoicesPage extends StatefulWidget {
  const InvoicesPage({super.key});

  @override
  State<InvoicesPage> createState() => _InvoicesPageState();
}

class _InvoicesPageState extends State<InvoicesPage> {
  InvoiceStatus? _filter;
  String _query = '';

  void _openForm([String? invoiceId]) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => InvoiceFormPage(invoiceId: invoiceId)),
    );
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
    final visible = all.where((inv) {
      if (_filter != null && inv.effectiveStatus != _filter) return false;
      if (_query.isEmpty) return true;
      return inv.customerName.contains(_query) ||
          inv.number.contains(_query) ||
          inv.staffName.contains(_query);
    }).toList();

    return BizScaffold(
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
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: BizColors.lime,
        foregroundColor: BizColors.onLime,
        onPressed: () => context.push('/invoices/new'),
        icon: const HugeIcon(
          icon: HugeIcons.strokeRoundedAdd01,
          color: BizColors.onLime,
          size: 20,
        ),
        label: Text(
          'فاکتور جدید',
          style: vazir(14, BizColors.onLime, weight: FontWeight.w800),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
        children: [
          BizHero(
            title: 'فروش و مطالبات',
            subtitle: '${FaNum.ofInt(all.length)} فاکتور ثبت شده',
            trailing: const Biz3dIcon('invoice', size: 80),
            child: Row(
              children: [
                _heroStat('فروش کل', provider.totalSales),
                _heroStat('دریافت‌شده', provider.totalCollected),
                _heroStat('مانده طلب', provider.totalReceivable),
              ],
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            onChanged: (v) => setState(() => _query = v.trim()),
            style: vazir(14, pal.textPrimary),
            decoration: InputDecoration(
              hintText: 'جستجو: مشتری، شماره فاکتور یا پرسنل',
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
            children: [
              BizChip(
                label: 'همه',
                color: pal.textSecondary,
                selected: _filter == null,
                onTap: () => setState(() => _filter = null),
              ),
              for (final s in InvoiceStatus.values)
                BizChip(
                  label: s.label,
                  color: invoiceStatusColor(context, s),
                  selected: _filter == s,
                  onTap: () => setState(() => _filter = s),
                ),
            ],
          ),
          const SizedBox(height: 14),
          if (visible.isEmpty)
            BizEmptyState(
              icon3d: 'invoice',
              title: all.isEmpty ? 'هنوز فاکتوری ثبت نشده' : 'فاکتوری پیدا نشد',
              message: all.isEmpty
                  ? 'اولین فاکتور را با سربرگ اختصاصی کسب‌وکارتان صادر کنید.'
                  : 'فیلتر یا عبارت جستجو را تغییر دهید.',
              actionLabel: all.isEmpty ? 'صدور فاکتور' : null,
              onAction: all.isEmpty
                  ? () => context.push('/invoices/new')
                  : null,
            )
          else
            for (var i = 0; i < visible.length; i++) ...[
              StaggeredEntrance(
                index: i,
                child: _invoiceCard(visible[i], provider),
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
          style: lalezar(17, BizColors.lime),
        ),
      ],
    ),
  );

  Widget _invoiceCard(Invoice inv, BusinessSuiteProvider provider) {
    final pal = context.pal;
    final status = inv.effectiveStatus;
    return BizCard(
      onTap: () => _openForm(inv.id),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: BizColors.black,
                  borderRadius: BorderRadius.circular(13),
                ),
                alignment: Alignment.center,
                child: const HugeIcon(
                  icon: HugeIcons.strokeRoundedInvoice,
                  color: BizColors.lime,
                  size: 21,
                ),
              ),
              const SizedBox(width: 12),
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
                      'شماره ${FaNum.convert(inv.number)} | ${JalaliDate.fromDateTime(inv.issuedAt).numeric}'
                      '${inv.staffName.isEmpty ? '' : ' | ${inv.staffName}'}',
                      style: vazir(12, pal.textSecondary),
                    ),
                  ],
                ),
              ),
              BizChip(
                label: status.label,
                color: invoiceStatusColor(context, status),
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
                      await shareInvoicePdf(inv, provider.profile);
                    case 'print':
                      await printInvoicePdf(inv, provider.profile);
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
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                Fmt.money(inv.grandTotal),
                style: lalezar(17, pal.textPrimary),
              ),
              if (inv.remaining > 0)
                Text(
                  'مانده: ${Fmt.money(inv.remaining)}',
                  style: vazir(12.5, pal.danger, weight: FontWeight.w700),
                )
              else
                Text(
                  'تسویه‌شده',
                  style: vazir(12.5, pal.success, weight: FontWeight.w700),
                ),
              if (inv.isOverdue)
                BizChip(label: 'سررسید گذشته', color: pal.danger),
            ],
          ),
          if (inv.grandTotal > 0 && inv.paidAmount > 0) ...[
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: LinearProgressIndicator(
                value: (inv.paidAmount / inv.grandTotal).clamp(0, 1).toDouble(),
                minHeight: 6,
                backgroundColor: pal.border,
                color: BizColors.limeDeep,
              ),
            ),
          ],
        ],
      ),
    );
  }

  PopupMenuItem<String> _menu(String value, String label) => PopupMenuItem(
    value: value,
    child: Text(label, style: vazir(13.5, context.pal.textPrimary)),
  );
}
