import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:provider/provider.dart';

import '../../app/theme/app_palette.dart';
import '../../core/utils/fa_num.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/jalali.dart';
import '../../core/widgets/jalali_picker.dart';
import 'business_models.dart';
import 'business_provider.dart';
import 'widgets.dart';

/// پیگیری مشتری‌ها: فهرست با تب وضعیت، افزودن/ویرایش/حذف،
/// تاریخ و ساعت شمسی. داده واقعی در [BusinessSuiteProvider] ذخیره می‌شود.
class FollowUpsPage extends StatefulWidget {
  const FollowUpsPage({super.key, this.autoAdd = false});
  final bool autoAdd;

  @override
  State<FollowUpsPage> createState() => _FollowUpsPageState();
}

/// رنگ وضعیت پیگیری (مشترک بین فهرست و تقویم روزانه).
Color followUpStatusColor(FollowUpStatus status) => switch (status) {
  FollowUpStatus.pending => const Color(0xFFE8A33D),
  FollowUpStatus.successful => const Color(0xFF4CAF7D),
  FollowUpStatus.unsuccessful => const Color(0xFFD96C5F),
  FollowUpStatus.followUp => BizColors.limeDeep,
};

/// آیکون اختصاصی هر وضعیت پیگیری.
List<List<dynamic>> followUpStatusIcon(FollowUpStatus status) =>
    switch (status) {
      FollowUpStatus.pending => HugeIcons.strokeRoundedClock01,
      FollowUpStatus.successful => HugeIcons.strokeRoundedCheckmarkCircle02,
      FollowUpStatus.unsuccessful => HugeIcons.strokeRoundedCancel01,
      FollowUpStatus.followUp => HugeIcons.strokeRoundedCall02,
    };

/// فرم ساخت/ویرایش پیگیری؛ از فهرست، تقویم روزانه و دکمه + وسط صدا زده می‌شود.
/// [initialDate] روز انتخاب‌شده در تقویم است.
Future<void> showFollowUpFormDialog(
  BuildContext context, {
  CustomerFollowUp? existing,
  DateTime? initialDate,
}) async {
  final provider = context.read<BusinessSuiteProvider>();
  final nameController = TextEditingController(
    text: existing?.customerName ?? '',
  );
  final noteController = TextEditingController(text: existing?.note ?? '');
  String? customerId = existing?.customerId;
  var scheduledAt =
      existing?.scheduledAt ??
      (initialDate == null
          ? DateTime.now().add(const Duration(days: 1))
          : DateTime(initialDate.year, initialDate.month, initialDate.day, 10));
  var status = existing?.status ?? FollowUpStatus.pending;
  FollowUpTag? tag = existing?.tag;

  final saved = await showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setLocal) => AlertDialog(
        title: Text(
          existing == null ? 'پیگیری جدید' : 'ویرایش پیگیری',
          style: lalezar(18, ctx.pal.textPrimary),
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (provider.customers.isNotEmpty) ...[
                DropdownButtonFormField<String?>(
                  initialValue: customerId,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'مشتری فروش (اختیاری)',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.all(Radius.circular(16)),
                    ),
                  ),
                  items: [
                    const DropdownMenuItem<String?>(
                      value: null,
                      child: Text('بدون اتصال به مشتری'),
                    ),
                    for (final customer in provider.customers)
                      DropdownMenuItem<String?>(
                        value: customer.id,
                        child: Text(customer.name),
                      ),
                  ],
                  onChanged: (value) => setLocal(() {
                    customerId = value;
                    if (value != null) {
                      nameController.text = provider.customers
                          .firstWhere((c) => c.id == value)
                          .name;
                    }
                  }),
                ),
                const SizedBox(height: 12),
              ],
              BizTextField(controller: nameController, label: 'نام مشتری *'),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () async {
                        final picked = await showJalaliDatePicker(
                          ctx,
                          initial: JalaliDate.fromDateTime(scheduledAt),
                          title: 'تاریخ پیگیری',
                        );
                        if (picked != null) {
                          final date = picked.toDateTime();
                          setLocal(
                            () => scheduledAt = DateTime(
                              date.year,
                              date.month,
                              date.day,
                              scheduledAt.hour,
                              scheduledAt.minute,
                            ),
                          );
                        }
                      },
                      icon: const HugeIcon(
                        icon: HugeIcons.strokeRoundedCalendar03,
                        size: 18,
                      ),
                      label: Text(JalaliDate.fromDateTime(scheduledAt).long),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () async {
                        final picked = await showTimePickerSheet(
                          ctx,
                          initial: TimeOfDayLite.fromDate(scheduledAt),
                          title: 'ساعت پیگیری',
                        );
                        if (picked != null) {
                          setLocal(
                            () => scheduledAt = DateTime(
                              scheduledAt.year,
                              scheduledAt.month,
                              scheduledAt.day,
                              picked.hour,
                              picked.minute,
                            ),
                          );
                        }
                      },
                      icon: const HugeIcon(
                        icon: HugeIcons.strokeRoundedClock01,
                        size: 18,
                      ),
                      label: Text(Fmt.clock(scheduledAt)),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final value in FollowUpStatus.values)
                    BizChip(
                      label: value.label,
                      color: followUpStatusColor(value),
                      selected: status == value,
                      onTap: () => setLocal(() => status = value),
                    ),
                ],
              ),
              const SizedBox(height: 14),
              Text(
                'تگ رنگی پیگیری',
                style: vazir(
                  13,
                  ctx.pal.textSecondary,
                  weight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  TagChip(
                    label: 'بدون تگ',
                    colorValue: 0xFF9E9E9E,
                    selected: tag == null,
                    onTap: () => setLocal(() => tag = null),
                  ),
                  for (final value in FollowUpTag.values)
                    TagChip(
                      label: provider.followUpTagLabel(value),
                      colorValue: value.colorValue,
                      selected: tag == value,
                      onTap: () => setLocal(() => tag = value),
                    ),
                ],
              ),
              const SizedBox(height: 14),
              BizTextField(
                controller: noteController,
                label: 'توضیح',
                maxLines: 3,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('انصراف'),
          ),
          FilledButton(
            onPressed: () {
              if (nameController.text.trim().isEmpty) {
                ScaffoldMessenger.of(ctx).showSnackBar(
                  const SnackBar(content: Text('نام مشتری را وارد کنید.')),
                );
                return;
              }
              Navigator.pop(ctx, true);
            },
            child: const Text('ذخیره'),
          ),
        ],
      ),
    ),
  );

  if (saved != true || !context.mounted) return;
  final item = CustomerFollowUp(
    id: existing?.id ?? BusinessSuiteProvider.newId(),
    customerName: nameController.text.trim(),
    customerId: customerId,
    scheduledAt: scheduledAt,
    status: status,
    tag: tag,
    note: noteController.text.trim(),
    createdAt: existing?.createdAt,
  );
  if (existing == null) {
    await provider.addFollowUp(item);
  } else {
    await provider.updateFollowUp(item);
  }
  if (context.mounted) {
    showBizSnack(
      context,
      existing == null ? 'پیگیری ثبت شد.' : 'پیگیری ویرایش شد.',
    );
  }
}

class _FollowUpsPageState extends State<FollowUpsPage> {
  @override
  void initState() {
    super.initState();
    if (widget.autoAdd) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _edit());
    }
  }

  FollowUpStatus? _tab;

  Future<void> _edit({CustomerFollowUp? existing}) =>
      showFollowUpFormDialog(context, existing: existing);

  Future<void> _delete(CustomerFollowUp item) async {
    final provider = context.read<BusinessSuiteProvider>();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('حذف پیگیری', style: lalezar(18, ctx.pal.textPrimary)),
        content: Text('پیگیری «${item.customerName}» حذف شود؟'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('انصراف'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('حذف'),
          ),
        ],
      ),
    );
    if (confirmed == true) await provider.deleteFollowUp(item.id);
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<BusinessSuiteProvider>();
    final all = [...provider.followUps]
      ..sort((a, b) => a.scheduledAt.compareTo(b.scheduledAt));
    final items = _tab == null
        ? all
        : all.where((f) => f.status == _tab).toList();

    return BizScaffold(
      title: 'پیگیری مشتری‌ها',
      actions: [
        IconButton(
          tooltip: 'تقویم پیگیری روزانه',
          onPressed: () => context.push('/follow-ups/calendar'),
          icon: HugeIcon(
            icon: HugeIcons.strokeRoundedCalendar03,
            color: context.pal.textPrimary,
            size: 22,
          ),
        ),
      ],
      floatingActionButton: Padding(
        padding: const EdgeInsets.only(bottom: 92),
        child: FloatingActionButton.extended(
          onPressed: () => _edit(),
          backgroundColor: BizColors.black,
          foregroundColor: BizColors.lime,
          icon: const HugeIcon(icon: HugeIcons.strokeRoundedAdd01, size: 20),
          label: const Text('پیگیری جدید'),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 140),
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                BizChip(
                  label: 'همه (${FaNum.ofInt(all.length)})',
                  icon: HugeIcons.strokeRoundedCustomerSupport,
                  color: BizColors.limeDeep,
                  selected: _tab == null,
                  onTap: () => setState(() => _tab = null),
                ),
                for (final status in FollowUpStatus.values) ...[
                  const SizedBox(width: 7),
                  BizChip(
                    label:
                        '${status.label} (${FaNum.ofInt(all.where((f) => f.status == status).length)})',
                    icon: followUpStatusIcon(status),
                    color: followUpStatusColor(status),
                    selected: _tab == status,
                    onTap: () => setState(() => _tab = status),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 14),
          if (!provider.loaded)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 40),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (items.isEmpty)
            BizEmptyState(
              icon3d: 'reports',
              title: _tab == null
                  ? 'پیگیری ثبت‌شده‌ای وجود ندارد'
                  : 'در این وضعیت پیگیری‌ای نیست',
              message:
                  'برای مشتری‌ها تاریخ پیگیری ثبت کنید تا در پیشخوان نمایش داده شود.',
              actionLabel: 'ثبت پیگیری',
              onAction: () => _edit(),
            )
          else
            for (final item in items)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: BizCard(
                  onTap: () => _edit(existing: item),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 22,
                        backgroundColor: const Color(0xFFEFF6DC),
                        child: Text(
                          item.customerName.trim().isEmpty
                              ? '؟'
                              : String.fromCharCode(
                                  item.customerName.trim().runes.first,
                                ),
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF5C7A1E),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item.customerName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: vazir(
                                14,
                                context.pal.textPrimary,
                                weight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              '${JalaliDate.fromDateTime(item.scheduledAt).long} · ${Fmt.clock(item.scheduledAt)}',
                              style: vazir(11.5, context.pal.textMuted),
                            ),
                            if (item.note.isNotEmpty) ...[
                              const SizedBox(height: 3),
                              Text(
                                item.note,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: vazir(11.5, context.pal.textSecondary),
                              ),
                            ],
                          ],
                        ),
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          BizChip(
                            label: item.status.label,
                            icon: followUpStatusIcon(item.status),
                            color: followUpStatusColor(item.status),
                          ),
                          if (item.tag != null) ...[
                            const SizedBox(height: 6),
                            TagChip(
                              label: provider.followUpTagLabel(item.tag!),
                              colorValue: item.tag!.colorValue,
                              showDot: false,
                            ),
                          ],
                        ],
                      ),
                      IconButton(
                        tooltip: 'حذف',
                        onPressed: () => _delete(item),
                        icon: const HugeIcon(
                          icon: HugeIcons.strokeRoundedDelete02,
                          color: Color(0xFFD96C5F),
                          size: 19,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
        ],
      ),
    );
  }
}
