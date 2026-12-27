import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:provider/provider.dart';

import '../../app/theme/app_palette.dart';
import '../../core/utils/fa_num.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/jalali.dart';
import 'business_models.dart';
import 'business_provider.dart';
import 'invoice_form_page.dart';
import 'widgets.dart';

/// فرم ساخت/ویرایش مشتری (مشترک بین لیست و پروفایل).
Future<BizCustomer?> showCustomerFormDialog(
  BuildContext context, {
  BizCustomer? existing,
}) async {
  final name = TextEditingController(text: existing?.name ?? '');
  final phone = TextEditingController(text: existing?.phone ?? '');
  final address = TextEditingController(text: existing?.address ?? '');
  final national = TextEditingController(text: existing?.nationalId ?? '');
  final notes = TextEditingController(text: existing?.notes ?? '');
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(
        existing == null ? 'مشتری جدید' : 'ویرایش مشتری',
        style: lalezar(18, ctx.pal.textPrimary),
      ),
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
            BizTextField(controller: notes, label: 'یادداشت', maxLines: 2),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: Text('لغو', style: vazir(13, ctx.pal.textSecondary)),
        ),
        BizButton(label: 'ذخیره', onPressed: () => Navigator.pop(ctx, true)),
      ],
    ),
  );
  if (ok != true || !context.mounted) return null;
  if (name.text.trim().isEmpty) {
    showBizSnack(context, 'نام مشتری الزامی است.', error: true);
    return null;
  }
  final customer = BizCustomer(
    id: existing?.id ?? BusinessSuiteProvider.newId(),
    name: name.text.trim(),
    phone: phone.text.trim(),
    address: address.text.trim(),
    nationalId: national.text.trim(),
    notes: notes.text.trim(),
    createdAt: existing?.createdAt,
  );
  await context.read<BusinessSuiteProvider>().updateCustomer(customer);
  if (context.mounted) showBizSnack(context, 'مشتری ذخیره شد.');
  return customer;
}

/// لیست مشتریان با جستجو، بدهی و آخرین مراجعه.
class CustomersPage extends StatefulWidget {
  const CustomersPage({super.key});

  @override
  State<CustomersPage> createState() => _CustomersPageState();
}

class _CustomersPageState extends State<CustomersPage> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final provider = context.watch<BusinessSuiteProvider>();
    final visible = provider.customers
        .where(
          (c) =>
              _query.isEmpty ||
              c.name.contains(_query) ||
              c.phone.contains(_query),
        )
        .toList();
    final totalDebt = provider.customers.fold<num>(
      0,
      (s, c) => s + provider.customerBalance(c.id),
    );

    return BizScaffold(
      title: 'مشتری‌های فروش',
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: BizColors.lime,
        foregroundColor: BizColors.onLime,
        onPressed: () => showCustomerFormDialog(context),
        icon: const HugeIcon(
          icon: HugeIcons.strokeRoundedUserAdd01,
          color: BizColors.onLime,
          size: 20,
        ),
        label: Text(
          'مشتری جدید',
          style: vazir(14, BizColors.onLime, weight: FontWeight.w800),
        ),
      ),
      body: !provider.loaded
          ? const BizSkeletonList()
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
              children: [
                BizHero(
                  title: '${FaNum.ofInt(provider.customers.length)} مشتری',
                  subtitle: 'جمع بدهی مشتریان: ${Fmt.money(totalDebt)}',
                  trailing: const Biz3dIcon('personnel', size: 84),
                ),
                const SizedBox(height: 14),
                TextField(
                  onChanged: (v) => setState(() => _query = v.trim()),
                  style: vazir(14, pal.textPrimary),
                  decoration: InputDecoration(
                    hintText: 'جستجو: نام یا تلفن مشتری',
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
                const SizedBox(height: 14),
                if (visible.isEmpty)
                  BizEmptyState(
                    icon3d: 'personnel',
                    title: provider.customers.isEmpty
                        ? 'هنوز مشتری‌ای ثبت نشده'
                        : 'مشتری‌ای پیدا نشد',
                    message: provider.customers.isEmpty
                        ? 'اولین مشتری را اضافه کنید تا فاکتورها به نام او صادر شود.'
                        : 'عبارت جستجو را تغییر دهید.',
                    actionLabel: provider.customers.isEmpty
                        ? 'افزودن مشتری'
                        : null,
                    onAction: provider.customers.isEmpty
                        ? () => showCustomerFormDialog(context)
                        : null,
                  )
                else
                  for (var i = 0; i < visible.length; i++) ...[
                    StaggeredEntrance(
                      index: i,
                      child: _customerCard(visible[i], provider),
                    ),
                    const SizedBox(height: 10),
                  ],
              ],
            ),
    );
  }

  Widget _customerCard(BizCustomer customer, BusinessSuiteProvider provider) {
    final pal = context.pal;
    final balance = provider.customerBalance(customer.id);
    final lastVisit = provider.customerLastVisit(customer.id);
    final count = provider.invoicesForCustomer(customer.id).length;
    return PressableScale(
      onTap: () => context.push('/business-customers/${customer.id}'),
      child: BizCard(
        child: Row(
          children: [
            CircleAvatar(
              radius: 24,
              backgroundColor: BizColors.black,
              child: Text(
                customer.initials,
                style: lalezar(17, BizColors.lime),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    customer.name,
                    style: vazir(15, pal.textPrimary, weight: FontWeight.w800),
                  ),
                  Text(
                    [
                      if (customer.phone.isNotEmpty) Fmt.phone(customer.phone),
                      '${FaNum.ofInt(count)} فاکتور',
                      if (lastVisit != null)
                        'آخرین مراجعه ${JalaliDate.fromDateTime(lastVisit).numeric}',
                    ].join(' | '),
                    style: vazir(12, pal.textSecondary),
                  ),
                ],
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  balance > 0 ? Fmt.money(balance) : 'بدون بدهی',
                  style: balance > 0
                      ? lalezar(15, pal.danger)
                      : vazir(12.5, pal.success, weight: FontWeight.w800),
                ),
                Text('مانده بدهی', style: vazir(11, pal.textMuted)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// پروفایل مشتری: آمار، خط زمانی فاکتور/پرداخت، یادداشت و فاکتور جدید.
class CustomerDetailPage extends StatelessWidget {
  const CustomerDetailPage({super.key, required this.customerId});

  final String customerId;

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final provider = context.watch<BusinessSuiteProvider>();
    final customer = provider.customerById(customerId);

    if (!provider.loaded) {
      return const BizScaffold(title: 'مشتری', body: BizSkeletonList(count: 3));
    }
    if (customer == null) {
      return BizScaffold(
        title: 'مشتری',
        body: BizEmptyState(
          icon3d: 'personnel',
          title: 'مشتری پیدا نشد',
          message: 'این مشتری حذف شده یا شناسه‌اش معتبر نیست.',
          actionLabel: 'بازگشت به مشتریان',
          onAction: () => context.go('/business-customers'),
        ),
      );
    }

    final invoices = provider.invoicesForCustomer(customer.id);
    final total = provider.customerTotalPurchased(customer.id);
    final balance = provider.customerBalance(customer.id);
    final paid = total - balance;
    final lastVisit = provider.customerLastVisit(customer.id);

    // خط زمانی: فاکتورها و پرداخت‌ها به ترتیب زمانی نزولی.
    final timeline =
        <
          ({
            DateTime date,
            String title,
            String subtitle,
            num amount,
            bool isPayment,
            Invoice invoice,
          })
        >[];
    for (final inv in invoices) {
      timeline.add((
        date: inv.issuedAt,
        title: 'فاکتور ${FaNum.convert(inv.number)}',
        subtitle: inv.effectiveStatus.label,
        amount: inv.grandTotal,
        isPayment: false,
        invoice: inv,
      ));
      for (final p in inv.payments) {
        timeline.add((
          date: p.date,
          title: 'پرداخت فاکتور ${FaNum.convert(inv.number)}',
          subtitle: p.method,
          amount: p.amount,
          isPayment: true,
          invoice: inv,
        ));
      }
    }
    timeline.sort((a, b) => b.date.compareTo(a.date));

    return BizScaffold(
      title: customer.name,
      actions: [
        IconButton(
          tooltip: 'ویرایش مشتری',
          onPressed: () => showCustomerFormDialog(context, existing: customer),
          icon: HugeIcon(
            icon: HugeIcons.strokeRoundedFileEdit,
            color: pal.textPrimary,
            size: 22,
          ),
        ),
        IconButton(
          tooltip: 'حذف مشتری',
          onPressed: () async {
            final ok = await showDialog<bool>(
              context: context,
              builder: (ctx) => AlertDialog(
                title: Text(
                  'حذف مشتری',
                  style: lalezar(18, ctx.pal.textPrimary),
                ),
                content: Text(
                  'مشتری «${customer.name}» حذف شود؟ فاکتورهایش باقی می‌ماند ولی پیوند مشتری برداشته می‌شود.',
                  style: vazir(13.5, ctx.pal.textPrimary),
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(ctx, false),
                    child: Text('لغو', style: vazir(13, ctx.pal.textSecondary)),
                  ),
                  BizButton(
                    label: 'حذف',
                    onPressed: () => Navigator.pop(ctx, true),
                  ),
                ],
              ),
            );
            if (ok == true && context.mounted) {
              await provider.deleteCustomer(customer.id);
              if (context.mounted) context.go('/business-customers');
            }
          },
          icon: HugeIcon(
            icon: HugeIcons.strokeRoundedDelete02,
            color: pal.danger,
            size: 22,
          ),
        ),
      ],
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 36),
        children: [
          BizHero(
            title: customer.name,
            subtitle: [
              if (customer.phone.isNotEmpty) Fmt.phone(customer.phone),
              if (lastVisit != null)
                'آخرین مراجعه: ${JalaliDate.fromDateTime(lastVisit).long}',
            ].join(' | '),
            trailing: const Biz3dIcon('personnel', size: 80),
            child: Row(
              children: [
                _heroStat('جمع خرید', total),
                _heroStat('پرداخت‌شده', paid),
                _heroStat('مانده بدهی', balance),
              ],
            ),
          ),
          const SizedBox(height: 14),
          BizButton(
            label: 'فاکتور جدید برای ${customer.name}',
            icon: HugeIcons.strokeRoundedInvoice,
            expand: true,
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => InvoiceFormPage(initialCustomerId: customer.id),
              ),
            ),
          ),
          if (customer.address.isNotEmpty ||
              customer.nationalId.isNotEmpty ||
              customer.notes.isNotEmpty) ...[
            const SectionTitle('مشخصات و یادداشت'),
            BizCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (customer.address.isNotEmpty)
                    _line(context, 'نشانی', customer.address),
                  if (customer.nationalId.isNotEmpty)
                    _line(
                      context,
                      'کد ملی/شناسه',
                      FaNum.convert(customer.nationalId),
                    ),
                  if (customer.notes.isNotEmpty)
                    _line(context, 'یادداشت', customer.notes),
                ],
              ),
            ),
          ],
          const SectionTitle('تاریخچه فاکتور و پرداخت'),
          if (timeline.isEmpty)
            BizEmptyState(
              icon3d: 'invoice',
              title: 'هنوز فاکتوری برای این مشتری نیست',
              message: 'با دکمه «فاکتور جدید» اولین فاکتور او را صادر کنید.',
              actionLabel: 'فاکتور جدید',
              onAction: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) =>
                      InvoiceFormPage(initialCustomerId: customer.id),
                ),
              ),
            )
          else
            for (var i = 0; i < timeline.length; i++) ...[
              StaggeredEntrance(
                index: i,
                child: BizCard(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) =>
                          InvoiceFormPage(invoiceId: timeline[i].invoice.id),
                    ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: timeline[i].isPayment
                              ? BizColors.lime
                              : BizColors.black,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        alignment: Alignment.center,
                        child: HugeIcon(
                          icon: timeline[i].isPayment
                              ? HugeIcons.strokeRoundedCash01
                              : HugeIcons.strokeRoundedInvoice,
                          color: timeline[i].isPayment
                              ? BizColors.onLime
                              : BizColors.lime,
                          size: 19,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              timeline[i].title,
                              style: vazir(
                                13.5,
                                pal.textPrimary,
                                weight: FontWeight.w800,
                              ),
                            ),
                            Text(
                              '${JalaliDate.fromDateTime(timeline[i].date).numeric} | ${timeline[i].subtitle}',
                              style: vazir(12, pal.textSecondary),
                            ),
                          ],
                        ),
                      ),
                      Text(
                        '${timeline[i].isPayment ? '−' : ''}${Fmt.money(timeline[i].amount)}',
                        style: vazir(
                          13,
                          timeline[i].isPayment ? pal.success : pal.textPrimary,
                          weight: FontWeight.w900,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 8),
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

  Widget _line(BuildContext context, String label, String value) {
    final pal = context.pal;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 110,
            child: Text(label, style: vazir(12.5, pal.textMuted)),
          ),
          Expanded(child: Text(value, style: vazir(13, pal.textPrimary))),
        ],
      ),
    );
  }
}
