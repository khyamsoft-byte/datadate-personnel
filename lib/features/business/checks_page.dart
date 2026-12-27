import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:provider/provider.dart';

import '../../app/theme/app_palette.dart';
import '../../core/utils/fa_num.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/jalali.dart';
import 'business_models.dart';
import 'business_provider.dart';
import 'image_picker_helper.dart';
import 'widgets.dart';

/// چک‌های دریافتی/پرداختی با یادآوری درون‌برنامه‌ای سررسید.
/// اعلان سیستمی در این نسخه فعال نیست (پلاگین نوتیفیکیشن موجود نیست)؛
/// یادآوری‌ها در همین صفحه و بنر مرکز اعلان نمایش داده می‌شوند.
class ChecksPage extends StatefulWidget {
  const ChecksPage({super.key,this.autoAdd=false});
 final bool autoAdd;

  @override
  State<ChecksPage> createState() => _ChecksPageState();
}

class _ChecksPageState extends State<ChecksPage> {
 @override void initState(){super.initState(); if(widget.autoAdd) WidgetsBinding.instance.addPostFrameCallback((_)=>_createCheck());}
  CheckDirection? _direction;
  CheckStatus? _status;
  bool _onlyUpcoming = false;
  String _query = '';

  Future<void> _createCheck() async {
    final provider = context.read<BusinessSuiteProvider>();
    final amount = TextEditingController();
    final bank = TextEditingController();
    final number = TextEditingController();
    final note = TextEditingController();
    var direction = CheckDirection.received;
    String? customerId;
    String? invoiceId;
    String? projectId;
    var dueAt = DateTime.now().add(const Duration(days: 7));
    String? photo;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: Text('چک جدید', style: lalezar(18, ctx.pal.textPrimary)),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  spacing: 6,
                  children: [
                    for (final d in CheckDirection.values)
                      BizChip(
                        label: 'چک ${d.label}',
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
                    final picked = await showDatePicker(
                      context: ctx,
                      initialDate: dueAt,
                      firstDate: DateTime(2020),
                      lastDate: DateTime(2100),
                      helpText: 'تاریخ سررسید چک',
                      cancelText: 'لغو',
                      confirmText: 'تأیید',
                    );
                    if (picked != null) setLocal(() => dueAt = picked);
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
              label: 'ثبت چک',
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
    await provider.addCheck(
      BizCheck(
        id: BusinessSuiteProvider.newId(),
        direction: direction,
        amount: value,
        dueAt: dueAt,
        customerId: customerId,
        customerName: customer?.name ?? '',
        bank: bank.text.trim(),
        checkNumber: number.text.trim(),
        invoiceId: invoiceId,
        projectId: projectId,
        photoDataUrl: photo,
        note: note.text.trim(),
      ),
    );
    if (mounted) showBizSnack(context, 'چک ثبت شد.');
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
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: BizColors.lime,
        foregroundColor: BizColors.onLime,
        onPressed: _createCheck,
        icon: const HugeIcon(
          icon: HugeIcons.strokeRoundedAdd01,
          color: BizColors.onLime,
          size: 20,
        ),
        label: Text(
          'چک جدید',
          style: vazir(14, BizColors.onLime, weight: FontWeight.w800),
        ),
      ),
      body: !provider.loaded
          ? const BizSkeletonList()
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
              children: [
                BizHero(
                  title: 'چک‌های در انتظار',
                  subtitle:
                      'دریافتی: ${Fmt.money(provider.pendingReceivedChecksTotal)} | پرداختی: ${Fmt.money(provider.pendingIssuedChecksTotal)}',
                  trailing: const Biz3dIcon('license', size: 84),
                  child: CounterText(
                    value: provider.upcomingChecksTotal,
                    money: true,
                    style: lalezar(24, BizColors.lime),
                  ),
                ),
                if (upcoming.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: BizColors.black,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: provider.overdueChecksTotal > 0
                            ? pal.danger
                            : BizColors.lime,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            HugeIcon(
                              icon: HugeIcons.strokeRoundedAlert02,
                              color: provider.overdueChecksTotal > 0
                                  ? pal.danger
                                  : BizColors.lime,
                              size: 21,
                            ),
                            const SizedBox(width: 9),
                            Expanded(
                              child: Text(
                                'مرکز یادآوری: ${FaNum.ofInt(upcoming.length)} چک نزدیک سررسید یا سررسیدگذشته',
                                style: vazir(
                                  13.5,
                                  Colors.white,
                                  weight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ],
                        ),
                        for (final c in upcoming.take(5))
                          Padding(
                            padding: const EdgeInsets.only(top: 7),
                            child: Text(
                              '${c.direction.label} ${Fmt.money(c.amount)}'
                              '${c.customerName.isEmpty ? '' : ' — ${c.customerName}'}'
                              ' | ${c.daysUntilDue < 0
                                  ? '${FaNum.ofInt(-c.daysUntilDue)} روز از سررسید گذشته'
                                  : c.daysUntilDue == 0
                                  ? 'سررسید امروز'
                                  : '${FaNum.ofInt(c.daysUntilDue)} روز مانده'}',
                              style: vazir(
                                12.5,
                                c.isOverdue
                                    ? const Color(0xFFFFB4B4)
                                    : Colors.white.withValues(alpha: .85),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
                const SectionTitle('یادآوری سررسید'),
                BizCard(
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
                              color: BizColors.limeDeep,
                              selected: provider.checkReminderDays == days,
                              onTap: () => provider.setCheckReminderDays(days),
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
                const SizedBox(height: 14),
                TextField(
                  onChanged: (v) => setState(() => _query = v.trim()),
                  style: vazir(14, pal.textPrimary),
                  decoration: InputDecoration(
                    hintText: 'جستجو: مشتری، بانک یا شماره چک',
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
                      label: 'همه',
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
                    for (final d in CheckDirection.values)
                      BizChip(
                        label: d.label,
                        color: BizColors.limeDeep,
                        selected: _direction == d,
                        onTap: () => setState(
                          () => _direction = _direction == d ? null : d,
                        ),
                      ),
                    for (final s in CheckStatus.values)
                      BizChip(
                        label: s.label,
                        color: _statusColor(s),
                        selected: _status == s,
                        onTap: () =>
                            setState(() => _status = _status == s ? null : s),
                      ),
                    BizChip(
                      label: 'نزدیک سررسید',
                      color: pal.warning,
                      selected: _onlyUpcoming,
                      onTap: () =>
                          setState(() => _onlyUpcoming = !_onlyUpcoming),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                if (visible.isEmpty)
                  BizEmptyState(
                    icon3d: 'license',
                    title: provider.checks.isEmpty
                        ? 'هنوز چکی ثبت نشده'
                        : 'چکی با این فیلترها نیست',
                    message: provider.checks.isEmpty
                        ? 'چک دریافتی یا پرداختی را با سررسید شمسی ثبت کنید تا یادآوری بگیرید.'
                        : 'فیلترها را تغییر دهید.',
                    actionLabel: provider.checks.isEmpty ? 'ثبت چک' : null,
                    onAction: provider.checks.isEmpty ? _createCheck : null,
                  )
                else
                  for (var i = 0; i < visible.length; i++) ...[
                    StaggeredEntrance(
                      index: i,
                      child: _checkCard(visible[i], provider),
                    ),
                    const SizedBox(height: 10),
                  ],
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

  Widget _checkCard(BizCheck check, BusinessSuiteProvider provider) {
    final pal = context.pal;
    final photo = bizImageProvider(check.photoDataUrl);
    final invoice = check.invoiceId == null
        ? null
        : provider.invoiceById(check.invoiceId!);
    final project = provider.projectById(check.projectId);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: pal.surface,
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
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: check.direction == CheckDirection.received
                      ? BizColors.lime
                      : BizColors.black,
                  borderRadius: BorderRadius.circular(14),
                ),
                alignment: Alignment.center,
                child: HugeIcon(
                  icon: check.direction == CheckDirection.received
                      ? HugeIcons.strokeRoundedLogin03
                      : HugeIcons.strokeRoundedLogout03,
                  color: check.direction == CheckDirection.received
                      ? BizColors.onLime
                      : BizColors.lime,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      Fmt.money(check.amount),
                      style: lalezar(18, pal.textPrimary),
                    ),
                    Text(
                      [
                        'چک ${check.direction.label}',
                        if (check.customerName.isNotEmpty) check.customerName,
                        if (check.bank.isNotEmpty) check.bank,
                        if (check.checkNumber.isNotEmpty)
                          'شماره ${FaNum.convert(check.checkNumber)}',
                      ].join(' | '),
                      style: vazir(12, pal.textSecondary),
                    ),
                  ],
                ),
              ),
              BizChip(
                label: check.status.label,
                color: _statusColor(check.status),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              BizChip(
                label: 'سررسید ${JalaliDate.fromDateTime(check.dueAt).long}',
                color: check.isOverdue ? pal.danger : pal.textSecondary,
              ),
              if (check.status == CheckStatus.pending)
                BizChip(
                  label: check.daysUntilDue < 0
                      ? '${FaNum.ofInt(-check.daysUntilDue)} روز گذشته'
                      : check.daysUntilDue == 0
                      ? 'امروز'
                      : '${FaNum.ofInt(check.daysUntilDue)} روز مانده',
                  color: check.isOverdue ? pal.danger : BizColors.limeDeep,
                ),
              if (invoice != null)
                BizChip(
                  label: 'فاکتور ${FaNum.convert(invoice.number)}',
                  color: BizColors.limeDeep,
                ),
              if (project != null)
                BizChip(label: project.name, color: pal.textSecondary),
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
          if (check.status == CheckStatus.pending) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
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
                  color: pal.textSecondary,
                  onTap: () => provider.setCheckStatus(
                    check.id,
                    CheckStatus.transferred,
                  ),
                ),
                BizChip(
                  label: 'حذف',
                  color: pal.danger,
                  onTap: () => provider.deleteCheck(check.id),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
