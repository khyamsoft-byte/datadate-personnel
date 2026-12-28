import 'dart:async';
import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:provider/provider.dart';

import '../../app/theme/app_palette.dart';
import '../../core/utils/fa_num.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/jalali.dart';
import '../../core/widgets/glass_search_bar.dart';
import '../../core/widgets/jalali_picker.dart';
import 'business_models.dart';
import 'business_provider.dart';
import 'image_picker_helper.dart';
import 'widgets.dart';

/// چک‌های دریافتی/پرداختی با یادآوری درون‌برنامه‌ای سررسید.
/// اعلان سیستمی در این نسخه فعال نیست (پلاگین نوتیفیکیشن موجود نیست)؛
/// یادآوری‌ها در همین صفحه و بنر مرکز اعلان نمایش داده می‌شوند.
class ChecksPage extends StatefulWidget {
  const ChecksPage({super.key, this.autoAdd = false});
  final bool autoAdd;

  @override
  State<ChecksPage> createState() => _ChecksPageState();
}

class _ChecksPageState extends State<ChecksPage> {
  @override
  void initState() {
    super.initState();
    if (widget.autoAdd) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _createCheck());
    }
  }

  CheckDirection? _direction;
  CheckStatus? _status;
  bool _onlyUpcoming = false;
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

  final _searchController = TextEditingController();

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _createCheck({BizCheck? existing}) async {
    final provider = context.read<BusinessSuiteProvider>();
    final amount = TextEditingController(
      text: existing == null ? '' : amountText(existing.amount),
    );
    final bank = TextEditingController(text: existing?.bank ?? '');
    final number = TextEditingController(text: existing?.checkNumber ?? '');
    final note = TextEditingController(text: existing?.note ?? '');
    var direction = existing?.direction ?? CheckDirection.received;
    String? customerId = existing?.customerId;
    String? invoiceId = existing?.invoiceId;
    String? projectId = existing?.projectId;
    var dueAt = existing?.dueAt ?? DateTime.now().add(const Duration(days: 7));
    String? photo = existing?.photoDataUrl;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: Text(
            existing == null ? 'چک جدید' : 'ویرایش چک',
            style: lalezar(18, ctx.pal.textPrimary),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  spacing: 6,
                  children: [
                    const SizedBox(width: 8),
                    for (final d in CheckDirection.values)
                      BizChip(
                        label: 'چک ${d.label}',
                        icon: d == CheckDirection.received
                            ? HugeIcons.strokeRoundedMoneyReceive01
                            : HugeIcons.strokeRoundedMoneySend01,
                        color: BizColors.limeDeep,
                        selected: direction == d,
                        onTap: () => setLocal(() => direction = d),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                BizTextField(
                  controller: amount,
                  label: 'مبلغ چک *',
                  suffix: 'تومان',
                  keyboardType: TextInputType.number,
                ),
                Row(
                  children: [
                    Expanded(
                      child: BizTextField(controller: bank, label: 'بانک'),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: BizTextField(
                        controller: number,
                        label: 'شماره چک',
                        keyboardType: TextInputType.number,
                      ),
                    ),
                  ],
                ),
                _dropdown<String?>(
                  ctx,
                  label: 'مشتری',
                  value: customerId,
                  items: [
                    const DropdownMenuItem(
                      value: null,
                      child: Text('بدون مشتری'),
                    ),
                    for (final c in provider.customers)
                      DropdownMenuItem(value: c.id, child: Text(c.name)),
                  ],
                  onChanged: (v) => setLocal(() => customerId = v),
                ),
                const SizedBox(height: 12),
                _dropdown<String?>(
                  ctx,
                  label: 'فاکتور مرتبط (اختیاری)',
                  value: invoiceId,
                  items: [
                    const DropdownMenuItem(
                      value: null,
                      child: Text('بدون فاکتور'),
                    ),
                    for (final inv in provider.invoices)
                      DropdownMenuItem(
                        value: inv.id,
                        child: Text(
                          'فاکتور ${inv.number} — ${inv.customerName}',
                        ),
                      ),
                  ],
                  onChanged: (v) => setLocal(() => invoiceId = v),
                ),
                const SizedBox(height: 12),
                _dropdown<String?>(
                  ctx,
                  label: 'پروژه مرتبط (اختیاری)',
                  value: projectId,
                  items: [
                    const DropdownMenuItem(
                      value: null,
                      child: Text('بدون پروژه'),
                    ),
                    for (final p in provider.projects)
                      DropdownMenuItem(value: p.id, child: Text(p.name)),
                  ],
                  onChanged: (v) => setLocal(() => projectId = v),
                ),
                const SizedBox(height: 12),
                BizButton(
                  label: 'سررسید: ${JalaliDate.fromDateTime(dueAt).long}',
                  icon: HugeIcons.strokeRoundedCalendar03,
                  dark: true,
                  expand: true,
                  onPressed: () async {
                    final picked = await showJalaliDatePicker(
                      ctx,
                      initial: JalaliDate.fromDateTime(dueAt),
                      title: 'تاریخ سررسید چک',
                    );
                    if (picked != null) {
                      setLocal(() => dueAt = picked.toDateTime());
                    }
                  },
                ),
                const SizedBox(height: 10),
                BizButton(
                  label: photo == null ? 'افزودن عکس چک' : 'عکس چک انتخاب شد',
                  icon: HugeIcons.strokeRoundedImage01,
                  expand: true,
                  onPressed: () async {
                    if (!imagePickSupported) {
                      showBizSnack(
                        ctx,
                        'انتخاب عکس در این پلتفرم در دسترس نیست؛ در نسخه وب فعال است.',
                        error: true,
                      );
                      return;
                    }
                    final data = await pickImageDataUrl();
                    if (data != null) setLocal(() => photo = data);
                  },
                ),
                const SizedBox(height: 10),
                BizTextField(controller: note, label: 'توضیح'),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text('لغو', style: vazir(13, ctx.pal.textSecondary)),
            ),
            BizButton(
              label: existing == null ? 'ثبت چک' : 'ذخیره تغییرات',
              onPressed: () => Navigator.pop(ctx, true),
            ),
          ],
        ),
      ),
    );
    if (ok != true || !mounted) return;
    final value = parseAmount(amount.text);
    if (value <= 0) {
      showBizSnack(context, 'مبلغ چک باید بیشتر از صفر باشد.', error: true);
      return;
    }
    final customer = provider.customerById(customerId);
    final check = BizCheck(
      id: existing?.id ?? BusinessSuiteProvider.newId(),
      direction: direction,
      amount: value,
      dueAt: dueAt,
      customerId: customerId,
      customerName: customer?.name ?? existing?.customerName ?? '',
      bank: bank.text.trim(),
      checkNumber: number.text.trim(),
      status: existing?.status ?? CheckStatus.pending,
      invoiceId: invoiceId,
      projectId: projectId,
      photoDataUrl: photo,
      note: note.text.trim(),
      createdAt: existing?.createdAt,
    );
    if (existing == null) {
      await provider.addCheck(check);
    } else {
      await provider.updateCheck(check);
    }
    if (mounted) {
      showBizSnack(context, existing == null ? 'چک ثبت شد.' : 'چک ویرایش شد.');
    }
  }

  Widget _dropdown<T>(
    BuildContext ctx, {
    required String label,
    required T value,
    required List<DropdownMenuItem<T>> items,
    required ValueChanged<T?> onChanged,
  }) {
    return DropdownButtonFormField<T>(
      initialValue: value,
      decoration: InputDecoration(
        labelText: label,
        labelStyle: vazir(13, ctx.pal.textSecondary),
        filled: true,
        fillColor: ctx.pal.surface,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
      ),
      style: vazir(13.5, ctx.pal.textPrimary),
      items: items,
      onChanged: onChanged,
    );
  }

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final provider = context.watch<BusinessSuiteProvider>();
    final upcoming = provider.upcomingChecks;
    final visible = provider.checks.where((c) {
      if (_direction != null && c.direction != _direction) return false;
      if (_status != null && c.status != _status) return false;
      if (_onlyUpcoming && !upcoming.contains(c)) return false;
      if (_query.isEmpty) return true;
      return c.customerName.contains(_query) ||
          c.bank.contains(_query) ||
          c.checkNumber.contains(_query);
    }).toList();

    return BizScaffold(
      title: 'چک‌ها',
      body: !provider.loaded
          ? const BizSkeletonList()
          : CustomScrollView(
              slivers: [
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                  sliver: SliverList.list(
                    children: [
                      BizHero(
                        title: 'چک‌های نزدیک',
                        subtitle:
                            'جمع چک‌های نزدیک سررسید و سررسیدگذشته · یادآوری '
                            '${FaNum.ofInt(provider.checkReminderDays)} روز قبل فعال است',
                        trailing: const Biz3dIcon('license', size: 76),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            CounterText(
                              value: provider.upcomingChecksTotal,
                              money: true,
                              style: lalezar(28, BizColors.lime),
                            ),
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                _heroGlassBox(
                                  'دریافتی در انتظار',
                                  provider.pendingReceivedChecksTotal,
                                  HugeIcons.strokeRoundedMoneyReceive01,
                                ),
                                const SizedBox(width: 9),
                                _heroGlassBox(
                                  'پرداختی در انتظار',
                                  provider.pendingIssuedChecksTotal,
                                  HugeIcons.strokeRoundedMoneySend01,
                                ),
                                const SizedBox(width: 9),
                                _heroGlassBox(
                                  'سررسیدگذشته',
                                  provider.overdueChecksTotal,
                                  HugeIcons.strokeRoundedAlert02,
                                  danger: provider.overdueChecksTotal > 0,
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      _reminderBanner(provider),
                      const SizedBox(height: 14),
                      DatadateInlineGlassSearch(
                        controller: _searchController,
                        hint: 'جستجو: مشتری، بانک یا شماره چک',
                        onChanged: _onQueryChanged,
                      ),
                      const SizedBox(height: 10),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            BizChip(
                              label: 'همه',
                              icon: HugeIcons.strokeRoundedMoney01,
                              color: pal.textSecondary,
                              selected:
                                  _direction == null &&
                                  _status == null &&
                                  !_onlyUpcoming,
                              onTap: () => setState(() {
                                _direction = null;
                                _status = null;
                                _onlyUpcoming = false;
                              }),
                            ),
                            const SizedBox(width: 8),
                            for (final d in CheckDirection.values) ...[
                              BizChip(
                                label: d.label,
                                icon: d == CheckDirection.received
                                    ? HugeIcons.strokeRoundedMoneyReceive01
                                    : HugeIcons.strokeRoundedMoneySend01,
                                color: BizColors.limeDeep,
                                selected: _direction == d,
                                onTap: () => setState(
                                  () => _direction = _direction == d ? null : d,
                                ),
                              ),
                              const SizedBox(width: 8),
                            ],
                            for (final s in CheckStatus.values) ...[
                              BizChip(
                                label: s.label,
                                icon: _statusIcon(s),
                                color: _statusColor(s),
                                selected: _status == s,
                                onTap: () => setState(
                                  () => _status = _status == s ? null : s,
                                ),
                              ),
                              const SizedBox(width: 8),
                            ],
                            BizChip(
                              label: 'نزدیک سررسید',
                              icon: HugeIcons.strokeRoundedNotification01,
                              color: pal.warning,
                              selected: _onlyUpcoming,
                              onTap: () => setState(
                                () => _onlyUpcoming = !_onlyUpcoming,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                    ],
                  ),
                ),
                if (visible.isEmpty)
                  SliverPadding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    sliver: SliverToBoxAdapter(
                      child: BizEmptyState(
                        icon3d: 'license',
                        title: provider.checks.isEmpty
                            ? 'هنوز چکی ثبت نشده'
                            : 'چکی با این فیلترها نیست',
                        message: provider.checks.isEmpty
                            ? 'چک دریافتی یا پرداختی را با سررسید شمسی ثبت کنید تا یادآوری بگیرید.'
                            : 'فیلترها را تغییر دهید.',
                        actionLabel: provider.checks.isEmpty ? 'ثبت چک' : null,
                        onAction: provider.checks.isEmpty ? _createCheck : null,
                      ),
                    ),
                  )
                else
                  SliverPadding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    sliver: SliverList.builder(
                      itemCount: visible.length,
                      itemBuilder: (context, i) => Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: StaggeredEntrance(
                          index: i,
                          child: _checkCard(visible[i], provider),
                        ),
                      ),
                    ),
                  ),
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 96),
                  sliver: SliverList.list(
                    children: [
                      const SectionTitle('یادآوری سررسید'),
                      BizCard(
                        glass: true,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                for (final days in [0, 1, 3, 7, 14])
                                  BizChip(
                                    label: days == 0
                                        ? 'فقط سررسیدگذشته'
                                        : '${FaNum.ofInt(days)} روز قبل',
                                    icon: HugeIcons.strokeRoundedNotification01,
                                    color: BizColors.limeDeep,
                                    selected:
                                        provider.checkReminderDays == days,
                                    onTap: () =>
                                        provider.setCheckReminderDays(days),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'یادآوری در این نسخه درون‌برنامه‌ای است و هنگام باز کردن برنامه نمایش داده می‌شود؛ اعلان سیستمی گوشی فعال نیست.',
                              style: vazir(12, pal.textSecondary),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
    );
  }

  Color _statusColor(CheckStatus status) {
    final pal = context.pal;
    return switch (status) {
      CheckStatus.pending => pal.warning,
      CheckStatus.collected => pal.success,
      CheckStatus.bounced => pal.danger,
      CheckStatus.transferred => pal.textSecondary,
    };
  }

  List<List<dynamic>> _statusIcon(CheckStatus status) => switch (status) {
    CheckStatus.pending => HugeIcons.strokeRoundedClock01,
    CheckStatus.collected => HugeIcons.strokeRoundedCheckmarkCircle02,
    CheckStatus.bounced => HugeIcons.strokeRoundedCancel01,
    CheckStatus.transferred => HugeIcons.strokeRoundedArrowLeftRight,
  };

  /// باکس گلس داخل هیروی مشکی چک‌ها.
  Widget _heroGlassBox(
    String label,
    num value,
    List<List<dynamic>> icon, {
    bool danger = false,
  }) {
    return Expanded(
      child: GlassPanel(
        dark: true,
        radius: 16,
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                HugeIcon(
                  icon: icon,
                  color: danger ? const Color(0xFFFF9D9D) : BizColors.lime,
                  size: 15,
                ),
                const SizedBox(width: 5),
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerRight,
                    child: Text(
                      label,
                      maxLines: 1,
                      style: vazir(10.5, Colors.white.withValues(alpha: .65)),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerRight,
              child: Text(
                Fmt.compactMoney(value),
                maxLines: 1,
                style: vazir(
                  14.5,
                  danger ? const Color(0xFFFFB4B4) : Colors.white,
                  weight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// بنر یادآوری سررسید مطابق کانسپت: کهربایی، با شمار چک‌های این هفته
  /// و سررسیدگذشته‌ها؛ وقتی چکی نزدیک نیست حالت آرام سبز نشان می‌دهد.
  Widget _reminderBanner(BusinessSuiteProvider provider) {
    final pal = context.pal;
    final overdue = provider.overdueChecks;
    final thisWeek = provider.checksDueWithin(7);
    final hasAlert = overdue.isNotEmpty || thisWeek.isNotEmpty;
    final bg = overdue.isNotEmpty
        ? pal.danger.withValues(alpha: .12)
        : hasAlert
        ? const Color(0xFFFBF0DC)
        : BizColors.lime.withValues(alpha: .16);
    final fg = overdue.isNotEmpty
        ? pal.danger
        : hasAlert
        ? const Color(0xFF9A6A14)
        : BizColors.limeDeep;
    final message = overdue.isNotEmpty
        ? '${FaNum.ofInt(overdue.length)} چک سررسیدگذشته دارید · '
              '${Fmt.money(provider.overdueChecksTotal)}'
              '${thisWeek.isEmpty ? '' : ' · ${FaNum.ofInt(thisWeek.length)} چک این هفته سررسید می‌شود'}'
        : thisWeek.isNotEmpty
        ? '${FaNum.ofInt(thisWeek.length)} چک این هفته سررسید می‌شود · '
              'یادآوری ${FaNum.ofInt(provider.checkReminderDays)} روز قبل فعال است'
        : 'چکی نزدیک سررسید نیست · یادآوری '
              '${FaNum.ofInt(provider.checkReminderDays)} روز قبل فعال است';
    return GlassPanel(
      radius: 18,
      tint: bg,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              HugeIcon(
                icon: overdue.isNotEmpty
                    ? HugeIcons.strokeRoundedAlert02
                    : HugeIcons.strokeRoundedNotification01,
                color: fg,
                size: 20,
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  message,
                  style: vazir(13, fg, weight: FontWeight.w800),
                ),
              ),
            ],
          ),
          for (final c in [...overdue, ...thisWeek].take(3))
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                'چک ${c.direction.label} ${Fmt.money(c.amount)}'
                '${c.customerName.isEmpty ? '' : ' · ${c.customerName}'}'
                ' · ${c.daysUntilDue < 0
                    ? '${FaNum.ofInt(-c.daysUntilDue)} روز از سررسید گذشته'
                    : c.daysUntilDue == 0
                    ? 'سررسید امروز'
                    : '${FaNum.ofInt(c.daysUntilDue)} روز مانده'}',
                style: vazir(
                  12,
                  c.isOverdue ? pal.danger : pal.textSecondary,
                  weight: c.isOverdue ? FontWeight.w700 : FontWeight.w400,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _deleteCheck(BizCheck check) async {
    final provider = context.read<BusinessSuiteProvider>();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('حذف چک', style: lalezar(18, ctx.pal.textPrimary)),
        content: Text(
          'چک ${check.direction.label} ${Fmt.money(check.amount)} حذف شود؟',
          style: vazir(13, ctx.pal.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text('انصراف', style: vazir(13, ctx.pal.textSecondary)),
          ),
          BizButton(
            label: 'حذف',
            dark: true,
            onPressed: () => Navigator.pop(ctx, true),
          ),
        ],
      ),
    );
    if (confirmed == true) await provider.deleteCheck(check.id);
  }

  Widget _checkCard(BizCheck check, BusinessSuiteProvider provider) {
    final pal = context.pal;
    final photo = bizImageProvider(check.photoDataUrl);
    final invoice = check.invoiceId == null
        ? null
        : provider.invoiceById(check.invoiceId!);
    final project = provider.projectById(check.projectId);
    final nearDue =
        check.status == CheckStatus.pending &&
        check.daysUntilDue >= 0 &&
        check.daysUntilDue <= provider.checkReminderDays;
    final stateLabel = check.isOverdue
        ? 'سررسیدگذشته'
        : check.status == CheckStatus.collected
        ? 'تسویه'
        : nearDue
        ? 'نزدیک'
        : check.status.label;
    final stateColor = check.isOverdue
        ? pal.danger
        : check.status == CheckStatus.collected
        ? pal.success
        : nearDue
        ? const Color(0xFFD98E1B)
        : _statusColor(check.status);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: check.isOverdue
            ? pal.danger.withValues(alpha: .06)
            : pal.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: check.isOverdue ? pal.danger : pal.border,
          width: check.isOverdue ? 1.8 : 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: BizColors.blackGlass,
                  borderRadius: BorderRadius.circular(15),
                ),
                alignment: Alignment.center,
                child: const HugeIcon(
                  icon: HugeIcons.strokeRoundedBanknote,
                  color: BizColors.lime,
                  size: 23,
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'چک ${check.direction.label}'
                      '${check.customerName.isEmpty ? '' : ' · ${check.customerName}'}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: vazir(
                        14.5,
                        pal.textPrimary,
                        weight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      [
                        if (check.bank.isNotEmpty) 'بانک ${check.bank}',
                        if (check.checkNumber.isNotEmpty)
                          FaNum.convert(check.checkNumber),
                        'سررسید ${JalaliDate.fromDateTime(check.dueAt).short}',
                      ].join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: vazir(11.5, pal.textSecondary),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    Fmt.money(check.amount, withUnit: false),
                    style: lalezar(17, pal.textPrimary),
                  ),
                  Text(
                    check.status == CheckStatus.collected
                        ? 'وصول شد'
                        : check.status != CheckStatus.pending
                        ? check.status.label
                        : check.daysUntilDue < 0
                        ? '${FaNum.ofInt(-check.daysUntilDue)} روز گذشته'
                        : check.daysUntilDue == 0
                        ? 'سررسید امروز'
                        : '${FaNum.ofInt(check.daysUntilDue)} روز مانده',
                    style: vazir(
                      11,
                      check.isOverdue ? pal.danger : pal.textMuted,
                      weight: check.isOverdue
                          ? FontWeight.w800
                          : FontWeight.w400,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              BizChip(
                label: stateLabel,
                icon: check.isOverdue
                    ? HugeIcons.strokeRoundedAlert02
                    : _statusIcon(check.status),
                color: stateColor,
              ),
              BizChip(
                label: 'سررسید ${JalaliDate.fromDateTime(check.dueAt).long}',
                icon: HugeIcons.strokeRoundedCalendar03,
                color: check.isOverdue ? pal.danger : pal.textSecondary,
              ),
              if (invoice != null)
                BizChip(
                  label: 'فاکتور ${FaNum.convert(invoice.number)}',
                  icon: HugeIcons.strokeRoundedInvoice01,
                  color: BizColors.limeDeep,
                ),
              if (project != null)
                BizChip(
                  label: project.name,
                  icon: HugeIcons.strokeRoundedBriefcase01,
                  color: pal.textSecondary,
                ),
              if (photo != null)
                BizChip(
                  label: 'عکس چک',
                  icon: HugeIcons.strokeRoundedImage01,
                  color: BizColors.limeDeep,
                ),
            ],
          ),
          if (check.note.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(check.note, style: vazir(12.5, pal.textSecondary)),
            ),
          if (photo != null)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: Image(image: photo, height: 130, fit: BoxFit.cover),
              ),
            ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (check.status == CheckStatus.pending) ...[
                BizButton(
                  label: 'وصول شد',
                  icon: HugeIcons.strokeRoundedCheckmarkCircle02,
                  onPressed: () =>
                      provider.setCheckStatus(check.id, CheckStatus.collected),
                ),
                BizButton(
                  label: 'برگشت خورد',
                  icon: HugeIcons.strokeRoundedCancel01,
                  dark: true,
                  onPressed: () =>
                      provider.setCheckStatus(check.id, CheckStatus.bounced),
                ),
                BizChip(
                  label: 'واگذار شد',
                  icon: HugeIcons.strokeRoundedArrowLeftRight,
                  color: pal.textSecondary,
                  onTap: () => provider.setCheckStatus(
                    check.id,
                    CheckStatus.transferred,
                  ),
                ),
              ] else
                BizChip(
                  label: 'بازگردانی به در انتظار',
                  icon: HugeIcons.strokeRoundedClock01,
                  color: BizColors.limeDeep,
                  onTap: () =>
                      provider.setCheckStatus(check.id, CheckStatus.pending),
                ),
              BizChip(
                label: 'ویرایش',
                icon: HugeIcons.strokeRoundedFileEdit,
                color: BizColors.limeDeep,
                onTap: () => _createCheck(existing: check),
              ),
              BizChip(
                label: 'حذف',
                icon: HugeIcons.strokeRoundedDelete02,
                color: pal.danger,
                onTap: () => _deleteCheck(check),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
