import 'dart:async';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:provider/provider.dart';
import '../../core/widgets/animated_search_border.dart';

import '../../app/theme/app_palette.dart';
import '../../core/utils/fa_num.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/jalali.dart';
import 'business_models.dart';
import 'business_provider.dart';
import 'invoices_page.dart' show invoiceStatusColor;
import 'widgets.dart';

String _digits(String v) => FaNum.toLatin(v).replaceAll(RegExp(r'\D'), '');

/// اعتبارسنجی فارسی فرم مشتری؛ null یعنی معتبر.
String? customerFormError({
  required String firstName,
  String phone = '',
  String phone2 = '',
  String nationalId = '',
  String email = '',
  String postalCode = '',
  String cardNumber = '',
  String iban = '',
}) {
  if (firstName.trim().isEmpty) return 'نام مشتری الزامی است.';
  for (final p in [phone, phone2]) {
    if (p.trim().isEmpty) continue;
    final d = _digits(p);
    if (d.length < 10 || d.length > 11) {
      return 'شماره تماس «${p.trim()}» معتبر نیست؛ ۱۰ یا ۱۱ رقم وارد کنید.';
    }
  }
  if (nationalId.trim().isNotEmpty) {
    final d = _digits(nationalId);
    if (d.length < 10 || d.length > 14) {
      return 'کد ملی/اقتصادی باید بین ۱۰ تا ۱۴ رقم باشد.';
    }
  }
  if (email.trim().isNotEmpty &&
      !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email.trim())) {
    return 'ایمیل واردشده معتبر نیست.';
  }
  if (postalCode.trim().isNotEmpty && _digits(postalCode).length != 10) {
    return 'کد پستی باید ۱۰ رقم باشد.';
  }
  if (cardNumber.trim().isNotEmpty && _digits(cardNumber).length != 16) {
    return 'شماره کارت باید ۱۶ رقم باشد.';
  }
  if (iban.trim().isNotEmpty) {
    final clean = FaNum.toLatin(
      iban,
    ).replaceAll(RegExp(r'[\s-]'), '').toUpperCase();
    final digits = clean.startsWith('IR') ? clean.substring(2) : clean;
    if (!RegExp(r'^\d{24}$').hasMatch(digits)) {
      return 'شماره شبا معتبر نیست؛ «IR» و ۲۴ رقم وارد کنید.';
    }
  }
  return null;
}

/// فرم کامل ساخت/ویرایش مشتری (مشترک بین لیست، پروفایل و پیش‌فاکتور).
Future<BizCustomer?> showCustomerFormDialog(
  BuildContext context, {
  BizCustomer? existing,
}) {
  return Navigator.of(context).push<BizCustomer>(
    MaterialPageRoute(builder: (_) => CustomerFormPage(existing: existing)),
  );
}

class CustomerFormPage extends StatefulWidget {
  const CustomerFormPage({super.key, this.existing});
  final BizCustomer? existing;

  @override
  State<CustomerFormPage> createState() => _CustomerFormPageState();
}

class _CustomerFormPageState extends State<CustomerFormPage> {
  late final _first = TextEditingController(
    text: widget.existing?.displayFirstName ?? '',
  );
  late final _last = TextEditingController(
    text: widget.existing?.displayLastName ?? '',
  );
  late final _phone = TextEditingController(text: widget.existing?.phone ?? '');
  late final _phone2 = TextEditingController(
    text: widget.existing?.phone2 ?? '',
  );
  late final _city = TextEditingController(text: widget.existing?.city ?? '');
  late final _national = TextEditingController(
    text: widget.existing?.nationalId ?? '',
  );
  late final _email = TextEditingController(text: widget.existing?.email ?? '');
  late final _postal = TextEditingController(
    text: widget.existing?.postalCode ?? '',
  );
  late final _card = TextEditingController(
    text: widget.existing?.cardNumber ?? '',
  );
  late final _account = TextEditingController(
    text: widget.existing?.accountNumber ?? '',
  );
  late final _iban = TextEditingController(text: widget.existing?.iban ?? '');
  late final _address = TextEditingController(
    text: widget.existing?.address ?? '',
  );
  late final _notes = TextEditingController(text: widget.existing?.notes ?? '');
  late CustomerGender _gender =
      widget.existing?.gender ?? CustomerGender.unspecified;
  late CustomerTag? _tag = widget.existing?.tag;
  String? _error;

  @override
  void dispose() {
    for (final c in [
      _first,
      _last,
      _phone,
      _phone2,
      _city,
      _national,
      _email,
      _postal,
      _card,
      _account,
      _iban,
      _address,
      _notes,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final error = customerFormError(
      firstName: _first.text,
      phone: _phone.text,
      phone2: _phone2.text,
      nationalId: _national.text,
      email: _email.text,
      postalCode: _postal.text,
      cardNumber: _card.text,
      iban: _iban.text,
    );
    if (error != null) {
      setState(() => _error = error);
      showBizSnack(context, error, error: true);
      return;
    }
    final customer = BizCustomer(
      id: widget.existing?.id ?? BusinessSuiteProvider.newId(),
      firstName: _first.text.trim(),
      lastName: _last.text.trim(),
      phone: _phone.text.trim(),
      phone2: _phone2.text.trim(),
      gender: _gender,
      city: _city.text.trim(),
      nationalId: _national.text.trim(),
      email: _email.text.trim(),
      postalCode: _postal.text.trim(),
      cardNumber: _card.text.trim(),
      accountNumber: _account.text.trim(),
      iban: _iban.text.trim(),
      tag: _tag,
      address: _address.text.trim(),
      notes: _notes.text.trim(),
      createdAt: widget.existing?.createdAt,
    );
    await context.read<BusinessSuiteProvider>().updateCustomer(customer);
    if (!mounted) return;
    showBizSnack(context, 'مشتری «${customer.name}» ذخیره شد.');
    Navigator.of(context).pop(customer);
  }

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    return BizScaffold(
      title: widget.existing == null ? 'مشتری جدید' : 'ویرایش مشتری',
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 36),
        children: [
          if (_error != null) ...[
            BizErrorRetry(message: _error!, onRetry: _save),
            const SizedBox(height: 12),
          ],
          Row(
            children: [
              Expanded(
                child: BizTextField(controller: _first, label: 'نام *'),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: BizTextField(controller: _last, label: 'نام خانوادگی'),
              ),
            ],
          ),
          Row(
            children: [
              Expanded(
                child: BizTextField(
                  controller: _phone,
                  label: 'شماره تماس ۱',
                  keyboardType: TextInputType.phone,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: BizTextField(
                  controller: _phone2,
                  label: 'شماره تماس ۲',
                  keyboardType: TextInputType.phone,
                ),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Row(
              children: [
                Text(
                  'جنسیت: ',
                  style: vazir(13, pal.textSecondary, weight: FontWeight.w700),
                ),
                const SizedBox(width: 6),
                for (final g in CustomerGender.values) ...[
                  BizChip(
                    label: g.label,
                    color: BizColors.limeDeep,
                    selected: _gender == g,
                    onTap: () => setState(() => _gender = g),
                  ),
                  const SizedBox(width: 6),
                ],
              ],
            ),
          ),
          Row(
            children: [
              Expanded(
                child: BizTextField(controller: _city, label: 'شهر'),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: BizTextField(
                  controller: _national,
                  label: 'کد ملی / اقتصادی',
                  keyboardType: TextInputType.number,
                ),
              ),
            ],
          ),
          Row(
            children: [
              Expanded(
                child: BizTextField(
                  controller: _email,
                  label: 'ایمیل',
                  keyboardType: TextInputType.emailAddress,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: BizTextField(
                  controller: _postal,
                  label: 'کد پستی',
                  keyboardType: TextInputType.number,
                ),
              ),
            ],
          ),
          BizTextField(
            controller: _card,
            label: 'شماره کارت',
            keyboardType: TextInputType.number,
          ),
          Row(
            children: [
              Expanded(
                child: BizTextField(
                  controller: _account,
                  label: 'شماره حساب',
                  keyboardType: TextInputType.number,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: BizTextField(
                  controller: _iban,
                  label: 'شماره شبا',
                  hint: 'IR…',
                ),
              ),
            ],
          ),
          const SectionTitle('تگ رنگی مشتری'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              TagChip(
                label: 'بدون تگ',
                colorValue: 0xFF9E9E9E,
                selected: _tag == null,
                onTap: () => setState(() => _tag = null),
              ),
              for (final t in CustomerTag.values)
                TagChip(
                  label: context
                      .watch<BusinessSuiteProvider>()
                      .customerTagLabel(t),
                  colorValue: t.colorValue,
                  selected: _tag == t,
                  onTap: () => setState(() => _tag = t),
                ),
            ],
          ),
          const SectionTitle('آدرس و یادداشت'),
          BizTextField(controller: _address, label: 'آدرس', maxLines: 2),
          BizTextField(controller: _notes, label: 'یادداشت', maxLines: 2),
          const SizedBox(height: 10),
          BizButton(
            label: 'ذخیره مشتری',
            icon: HugeIcons.strokeRoundedTick02,
            expand: true,
            onPressed: _save,
          ),
        ],
      ),
    );
  }
}

/// لیست مشتریان مطابق کانسپت: جستجو، فیلتر تگ، کارت با مانده بدهی.
class CustomersPage extends StatefulWidget {
  const CustomersPage({super.key, this.autoAdd = false});
  final bool autoAdd;

  @override
  State<CustomersPage> createState() => _CustomersPageState();
}

class _CustomersPageState extends State<CustomersPage> {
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

  @override
  void initState() {
    super.initState();
    if (widget.autoAdd)
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => showCustomerFormDialog(context),
      );
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    super.dispose();
  }

  CustomerTag? _tagFilter;
  bool _allTags = true;

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final provider = context.watch<BusinessSuiteProvider>();
    final q = _query.trim();
    final visible = provider.customers.where((c) {
      if (!_allTags && c.tag != _tagFilter) return false;
      if (q.isEmpty) return true;
      return c.name.contains(q) ||
          _digits(c.phone).contains(_digits(q)) && _digits(q).isNotEmpty ||
          _digits(c.phone2).contains(_digits(q)) && _digits(q).isNotEmpty ||
          _digits(c.nationalId).contains(_digits(q)) && _digits(q).isNotEmpty ||
          c.city.contains(q);
    }).toList()..sort((a, b) => b.createdAt.compareTo(a.createdAt));

    return BizScaffold(
      title: 'مشتریان',
      body: !provider.loaded
          ? const BizSkeletonList()
          : CustomScrollView(
              slivers: [
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
                  sliver: SliverList.list(
                    children: [
                      Text(
                        '${FaNum.ofInt(provider.customers.length)} مشتری · '
                        '${FaNum.ofInt(provider.debtorCustomersCount)} بدهکار',
                        style: vazir(12.5, pal.textSecondary),
                      ),
                      const SizedBox(height: 12),
                      AnimatedSearchBottomBorder(
                        child: TextField(
                          onChanged: _onQueryChanged,
                          style: vazir(14, pal.textPrimary),
                          decoration: InputDecoration(
                            hintText: 'جستجو در نام، شماره تماس یا کد ملی…',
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
                          TagChip(
                            label: 'همه',
                            colorValue: 0xFF141416,
                            showDot: false,
                            selected: _allTags,
                            onTap: () => setState(() {
                              _allTags = true;
                              _tagFilter = null;
                            }),
                          ),
                          for (final t in CustomerTag.values)
                            TagChip(
                              label: provider.customerTagLabel(t),
                              colorValue: t.colorValue,
                              selected: !_allTags && _tagFilter == t,
                              onTap: () => setState(() {
                                _allTags = false;
                                _tagFilter = t;
                              }),
                            ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'مشتریان اخیر',
                              style: lalezar(17, pal.textPrimary),
                            ),
                          ),
                          Text(
                            '${FaNum.ofInt(visible.length)} مشتری',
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
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 96),
                    sliver: SliverToBoxAdapter(
                      child: BizEmptyState(
                        icon3d: 'personnel',
                        title: provider.customers.isEmpty
                            ? 'هنوز مشتری‌ای ثبت نشده'
                            : 'مشتری‌ای پیدا نشد',
                        message: provider.customers.isEmpty
                            ? 'اولین مشتری را اضافه کنید تا فاکتورها به نام او صادر شود.'
                            : 'عبارت جستجو یا فیلتر تگ را تغییر دهید.',
                        actionLabel: provider.customers.isEmpty
                            ? 'افزودن مشتری'
                            : null,
                        onAction: provider.customers.isEmpty
                            ? () => showCustomerFormDialog(context)
                            : null,
                      ),
                    ),
                  )
                else
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 96),
                    sliver: SliverList.builder(
                      itemCount: visible.length,
                      itemBuilder: (context, i) => _listCardSegment(
                        index: i,
                        count: visible.length,
                        child: Column(
                          children: [
                            if (i > 0) Divider(height: 1, color: pal.border),
                            _customerRow(visible[i], provider),
                          ],
                        ),
                      ),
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

  Widget _customerRow(BizCustomer customer, BusinessSuiteProvider provider) {
    final pal = context.pal;
    final balance = provider.customerBalance(customer.id);
    final overdue = provider
        .invoicesForCustomer(customer.id)
        .any((i) => i.isOverdue);
    final avatarColors = [
      (BizColors.blackGlass, BizColors.lime),
      (const Color(0xFFE4F2C4), BizColors.onLime),
      (pal.border.withValues(alpha: .5), pal.textSecondary),
    ];
    final (bg, fg) = avatarColors[customer.name.hashCode.abs() % 3];
    return InkWell(
      onTap: () => context.push('/business-customers/${customer.id}'),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(
          children: [
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                color: bg,
                borderRadius: BorderRadius.circular(16),
              ),
              alignment: Alignment.center,
              child: Text(customer.initials, style: lalezar(20, fg)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    customer.name,
                    style: vazir(15, pal.textPrimary, weight: FontWeight.w800),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    [
                      if (customer.phone.isNotEmpty) Fmt.phone(customer.phone),
                      if (customer.city.isNotEmpty) customer.city,
                    ].join(' · '),
                    style: vazir(12, pal.textSecondary),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            if (customer.tag != null) ...[
              TagChip(
                label: provider.customerTagLabel(customer.tag!),
                colorValue: customer.tag!.colorValue,
                showDot: false,
              ),
              const SizedBox(width: 10),
            ],
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  balance > 0 ? Fmt.compactMoneyShort(balance) : 'بدون بدهی',
                  style: balance > 0
                      ? lalezar(15, pal.textPrimary)
                      : vazir(12.5, pal.success, weight: FontWeight.w800),
                ),
                Text(
                  overdue ? 'سررسید گذشته' : 'مانده بدهی',
                  style: vazir(
                    11,
                    overdue ? pal.danger : pal.textMuted,
                    weight: overdue ? FontWeight.w800 : FontWeight.w400,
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

/// پروفایل مشتری: هدر مشکی گلس، KPI، تب‌های اطلاعات/فاکتور/پیگیری/پرداخت.
class CustomerDetailPage extends StatefulWidget {
  const CustomerDetailPage({super.key, required this.customerId});

  final String customerId;

  @override
  State<CustomerDetailPage> createState() => _CustomerDetailPageState();
}

class _CustomerDetailPageState extends State<CustomerDetailPage> {
  int _tab = 0;
  static const _tabs = [
    'اطلاعات شخصی',
    'فاکتورها',
    'پیگیری‌ها',
    'دریافتی و پرداختی',
  ];

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final provider = context.watch<BusinessSuiteProvider>();
    final customer = provider.customerById(widget.customerId);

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
    final created = JalaliDate.fromDateTime(customer.createdAt);
    final last = invoices.isEmpty ? null : invoices.first;

    return BizScaffold(
      title: 'پروفایل مشتری',
      actions: [
        IconButton(
          tooltip: 'حذف مشتری',
          onPressed: () => _delete(customer, provider),
          icon: HugeIcon(
            icon: HugeIcons.strokeRoundedDelete02,
            color: pal.danger,
            size: 22,
          ),
        ),
      ],
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 36),
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: BizColors.blackGlass,
              borderRadius: BorderRadius.circular(26),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Container(
                      width: 62,
                      height: 62,
                      decoration: BoxDecoration(
                        color: BizColors.lime,
                        borderRadius: BorderRadius.circular(19),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        customer.initials,
                        style: lalezar(26, BizColors.onLime),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            customer.name,
                            style: lalezar(21, Colors.white),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          Text(
                            [
                              if (customer.tag != null)
                                'مشتری ${provider.customerTagLabel(customer.tag!)}',
                              'از ${created.monthName} ${FaNum.convert('${created.year}')}',
                            ].join(' · '),
                            style: vazir(
                              12,
                              Colors.white.withValues(alpha: .65),
                            ),
                          ),
                        ],
                      ),
                    ),
                    OutlinedButton.icon(
                      onPressed: () =>
                          showCustomerFormDialog(context, existing: customer),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white,
                        side: BorderSide(
                          color: Colors.white.withValues(alpha: .35),
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(99),
                        ),
                      ),
                      icon: const HugeIcon(
                        icon: HugeIcons.strokeRoundedFileEdit,
                        color: Colors.white,
                        size: 16,
                      ),
                      label: Text('ویرایش', style: vazir(12.5, Colors.white)),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    _kpi(
                      'فاکتورها',
                      '${FaNum.ofInt(invoices.length)} فاکتور',
                      Colors.white,
                    ),
                    const SizedBox(width: 10),
                    _kpi(
                      'مجموع خرید',
                      Fmt.compactMoneyShort(total),
                      BizColors.lime,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FrostedBox(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'مانده حساب',
                              style: vazir(
                                11,
                                Colors.white.withValues(alpha: .6),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              balance > 0
                                  ? Fmt.compactMoneyShort(balance)
                                  : 'تسویه',
                              style: lalezar(
                                16,
                                balance > 0
                                    ? const Color(0xFFFF9B8A)
                                    : BizColors.lime,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            if (balance > 0)
                              Container(
                                margin: const EdgeInsets.only(top: 4),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(
                                    0xFFE05252,
                                  ).withValues(alpha: .25),
                                  borderRadius: BorderRadius.circular(99),
                                ),
                                child: Text(
                                  'بدهکار',
                                  style: vazir(
                                    10.5,
                                    const Color(0xFFFFB3A3),
                                    weight: FontWeight.w800,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: .08),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: .14),
                    ),
                  ),
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (var i = 0; i < _tabs.length; i++)
                          Padding(
                            padding: EdgeInsets.only(
                              left: i == _tabs.length - 1 ? 0 : 4,
                            ),
                            child: InkWell(
                              onTap: () => setState(() => _tab = i),
                              borderRadius: BorderRadius.circular(12),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 9,
                                ),
                                decoration: BoxDecoration(
                                  color: _tab == i
                                      ? BizColors.lime
                                      : Colors.transparent,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Text(
                                  _tabs[i],
                                  style: vazir(
                                    11.5,
                                    _tab == i
                                        ? BizColors.onLime
                                        : Colors.white.withValues(alpha: .75),
                                    weight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                if (last != null) ...[
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Text(
                        'آخرین خرید',
                        style: vazir(12, Colors.white.withValues(alpha: .6)),
                      ),
                      const Spacer(),
                      Text(
                        '${JalaliDate.fromDateTime(last.issuedAt).long} · فاکتور ${FaNum.convert(last.number)}',
                        style: vazir(
                          12.5,
                          Colors.white,
                          weight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 14),
                BizButton(
                  label: 'صدور فاکتور جدید برای این مشتری',
                  icon: HugeIcons.strokeRoundedAdd01,
                  expand: true,
                  onPressed: () =>
                      context.push('/invoices/new?customerId=${customer.id}'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          switch (_tab) {
            0 => _personalTab(customer),
            1 => _invoicesTab(invoices),
            2 => _followUpsTab(provider.followUpsForCustomer(customer.id)),
            _ => _paymentsTab(customer, provider, invoices),
          },
        ],
      ),
    );
  }

  Widget _kpi(String label, String value, Color color) => Expanded(
    child: FrostedBox(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: vazir(11, Colors.white.withValues(alpha: .6))),
          const SizedBox(height: 4),
          Text(
            value,
            style: lalezar(16, color),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    ),
  );

  Future<void> _delete(
    BizCustomer customer,
    BusinessSuiteProvider provider,
  ) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('حذف مشتری', style: lalezar(18, ctx.pal.textPrimary)),
        content: Text(
          'مشتری «${customer.name}» حذف شود؟ فاکتورهایش باقی می‌ماند ولی پیوند مشتری برداشته می‌شود.',
          style: vazir(13.5, ctx.pal.textPrimary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text('لغو', style: vazir(13, ctx.pal.textSecondary)),
          ),
          BizButton(label: 'حذف', onPressed: () => Navigator.pop(ctx, true)),
        ],
      ),
    );
    if (ok == true && mounted) {
      await provider.deleteCustomer(customer.id);
      if (mounted) context.go('/business-customers');
    }
  }

  Widget _personalTab(BizCustomer c) {
    final rows = <(String, String)>[
      ('نام و نام خانوادگی', c.name),
      if (c.gender != CustomerGender.unspecified) ('جنسیت', c.gender.label),
      ('شماره تماس ۱', c.phone.isEmpty ? '' : Fmt.phone(c.phone)),
      ('شماره تماس ۲', c.phone2.isEmpty ? '' : Fmt.phone(c.phone2)),
      ('شهر', c.city),
      ('کد ملی / اقتصادی', FaNum.convert(c.nationalId)),
      ('ایمیل', c.email),
      ('کد پستی', FaNum.convert(c.postalCode)),
      ('شماره کارت', FaNum.convert(c.cardNumber)),
      ('شماره حساب', FaNum.convert(c.accountNumber)),
      ('شماره شبا', c.iban),
      (
        'تگ',
        c.tag == null
            ? ''
            : context.watch<BusinessSuiteProvider>().customerTagLabel(c.tag!),
      ),
      ('آدرس', c.address),
      ('یادداشت', c.notes),
    ];
    return BizCard(
      child: Column(
        children: [
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0) Divider(height: 1, color: context.pal.border),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 9),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 128,
                    child: Text(
                      rows[i].$1,
                      style: vazir(12.5, context.pal.textMuted),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      rows[i].$2.isEmpty ? 'ثبت نشده' : rows[i].$2,
                      style: vazir(
                        13,
                        rows[i].$2.isEmpty
                            ? context.pal.textMuted
                            : context.pal.textPrimary,
                        weight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _invoicesTab(List<Invoice> invoices) {
    final pal = context.pal;
    if (invoices.isEmpty) {
      return const BizEmptyState(
        icon3d: 'invoice',
        title: 'هنوز فاکتوری برای این مشتری نیست',
        message: 'با دکمه «صدور فاکتور جدید» اولین فاکتور او را صادر کنید.',
      );
    }
    return Column(
      children: [
        for (final inv in invoices)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: BizCard(
              onTap: () => context.push('/invoices/${inv.id}/edit'),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: BizColors.blackGlass,
                      borderRadius: BorderRadius.circular(13),
                    ),
                    alignment: Alignment.center,
                    child: const HugeIcon(
                      icon: HugeIcons.strokeRoundedInvoice,
                      color: BizColors.lime,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'فاکتور ${FaNum.convert(inv.number)} · ${inv.displayTitle}',
                          style: vazir(
                            13.5,
                            pal.textPrimary,
                            weight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          JalaliDate.fromDateTime(inv.issuedAt).long,
                          style: vazir(12, pal.textSecondary),
                        ),
                      ],
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        Fmt.money(inv.grandTotal),
                        style: lalezar(15, pal.textPrimary),
                      ),
                      BizChip(
                        label: inv.isOverdue
                            ? 'سررسید گذشته'
                            : inv.effectiveStatus.label,
                        color: inv.isOverdue
                            ? pal.danger
                            : invoiceStatusColor(context, inv.effectiveStatus),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _followUpsTab(List<CustomerFollowUp> followUps) {
    final pal = context.pal;
    if (followUps.isEmpty) {
      return BizEmptyState(
        icon3d: 'personnel',
        title: 'پیگیری‌ای برای این مشتری نیست',
        message: 'پیگیری‌های ثبت‌شدهٔ این مشتری اینجا نمایش داده می‌شود.',
        actionLabel: 'رفتن به پیگیری‌ها',
        onAction: () => context.go('/follow-ups'),
      );
    }
    Color color(FollowUpStatus s) => switch (s) {
      FollowUpStatus.successful => pal.success,
      FollowUpStatus.unsuccessful => pal.danger,
      FollowUpStatus.followUp => const Color(0xFF3A7BD5),
      FollowUpStatus.pending => pal.warning,
    };
    return Column(
      children: [
        for (final f in followUps)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: BizCard(
              child: Row(
                children: [
                  HugeIcon(
                    icon: HugeIcons.strokeRoundedCalendar03,
                    color: BizColors.limeDeep,
                    size: 22,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${JalaliDate.fromDateTime(f.scheduledAt).long} · ${Fmt.clock(f.scheduledAt)}',
                          style: vazir(
                            13.5,
                            pal.textPrimary,
                            weight: FontWeight.w800,
                          ),
                        ),
                        if (f.note.isNotEmpty)
                          Text(f.note, style: vazir(12, pal.textSecondary)),
                      ],
                    ),
                  ),
                  BizChip(label: f.status.label, color: color(f.status)),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _paymentsTab(
    BizCustomer customer,
    BusinessSuiteProvider provider,
    List<Invoice> invoices,
  ) {
    final pal = context.pal;
    final entries =
        <
          ({
            DateTime date,
            String title,
            String subtitle,
            num amount,
            bool incoming,
          })
        >[];
    for (final inv in invoices) {
      for (final p in inv.payments) {
        entries.add((
          date: p.date,
          title: 'دریافتی فاکتور ${FaNum.convert(inv.number)}',
          subtitle: [p.method, if (p.note.isNotEmpty) p.note].join(' · '),
          amount: p.amount,
          incoming: true,
        ));
      }
    }
    for (final check in provider.checksForCustomer(customer.id)) {
      final incoming = check.direction == CheckDirection.received;
      entries.add((
        date: check.dueAt,
        title:
            '${incoming ? 'چک دریافتی' : 'چک پرداختی'} ${FaNum.convert(check.checkNumber)}',
        subtitle: [
          check.bank,
          check.status.label,
        ].where((e) => e.isNotEmpty).join(' · '),
        amount: check.amount,
        incoming: incoming,
      ));
    }
    entries.sort((a, b) => b.date.compareTo(a.date));
    if (entries.isEmpty) {
      return const BizEmptyState(
        icon3d: 'invoice',
        title: 'دریافتی یا پرداختی ثبت نشده',
        message:
            'پرداخت‌های فاکتور و چک‌های این مشتری اینجا نمایش داده می‌شود.',
      );
    }
    final received = entries
        .where((e) => e.incoming)
        .fold<num>(0, (s, e) => s + e.amount);
    final paidOut = entries
        .where((e) => !e.incoming)
        .fold<num>(0, (s, e) => s + e.amount);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: BizCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('جمع دریافتی', style: vazir(12, pal.textMuted)),
                    Text(Fmt.money(received), style: lalezar(16, pal.success)),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: BizCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('جمع پرداختی', style: vazir(12, pal.textMuted)),
                    Text(Fmt.money(paidOut), style: lalezar(16, pal.danger)),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        for (final e in entries)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: BizCard(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: e.incoming ? BizColors.lime : BizColors.black,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    alignment: Alignment.center,
                    child: HugeIcon(
                      icon: HugeIcons.strokeRoundedCash01,
                      color: e.incoming ? BizColors.onLime : BizColors.lime,
                      size: 19,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          e.title,
                          style: vazir(
                            13.5,
                            pal.textPrimary,
                            weight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          '${JalaliDate.fromDateTime(e.date).numeric} · ${e.subtitle}',
                          style: vazir(12, pal.textSecondary),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    '${e.incoming ? '+' : '−'}${Fmt.money(e.amount)}',
                    style: vazir(
                      13,
                      e.incoming ? pal.success : pal.danger,
                      weight: FontWeight.w900,
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
