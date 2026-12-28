import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';

import '../../app/theme/app_palette.dart';
import '../../core/utils/fa_num.dart';
import '../../core/widgets/app_page.dart';
import '../business/widgets.dart';
import 'push_notification_service.dart';

/// تنظیمات اعلان فشاری: مجوز، دسته‌ها، ساعات سکوت و ثبت دستگاه.
/// ارسال سروری به VAPID/FCM/APNs و Edge Function نیاز دارد و این
/// صفحه وضعیت واقعی هر بخش را بدون ادعای اضافی نشان می‌دهد.
class PushNotificationsPage extends StatefulWidget {
  const PushNotificationsPage({super.key});

  @override
  State<PushNotificationsPage> createState() => _PushNotificationsPageState();
}

class _PushNotificationsPageState extends State<PushNotificationsPage> {
  final PushNotificationService _service = PushNotificationService.instance;

  @override
  void initState() {
    super.initState();
    _service.addListener(_onChanged);
    _service.load();
  }

  @override
  void dispose() {
    _service.removeListener(_onChanged);
    super.dispose();
  }

  void _onChanged() {
    if (mounted) setState(() {});
  }

  String _hourLabel(int hour) => '${FaNum.ofInt(hour).padLeft(2, '۰')}:۰۰';

  Widget _heroChip(String label, {required bool active}) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
    decoration: BoxDecoration(
      color: active ? BizColors.lime : Colors.white.withValues(alpha: .1),
      borderRadius: BorderRadius.circular(99),
      border: Border.all(
        color: active ? BizColors.lime : Colors.white.withValues(alpha: .32),
      ),
    ),
    child: Text(
      label,
      style: vazir(
        12,
        active ? BizColors.onLime : Colors.white,
        weight: FontWeight.w800,
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final prefs = _service.preferences;
    final status = _service.status;
    return PageScaffold(
      title: 'اعلان فشاری',
      subtitle: 'چک، فاکتور، مرخصی و پیگیری؛ با ساعات سکوت',
      icon: HugeIcons.strokeRoundedNotification01,
      showBackButton: true,
      showGlobalSearch: false,
      child: !_service.loaded
          ? const SizedBox(height: 360, child: BizSkeletonList(count: 3))
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                BlackGlassContainer(
                  radius: 26,
                  padding: const EdgeInsets.all(18),
                  child: Row(
                    children: [
                      Container(
                        width: 72,
                        height: 72,
                        decoration: BoxDecoration(
                          color: BizColors.lime.withValues(alpha: .16),
                          borderRadius: BorderRadius.circular(22),
                          border: Border.all(
                            color: BizColors.lime.withValues(alpha: .45),
                          ),
                        ),
                        child: const HugeIcon(
                          icon: HugeIcons.strokeRoundedNotification01,
                          color: BizColors.lime,
                          size: 36,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              status?.granted == true
                                  ? 'مجوز اعلان فعال است'
                                  : 'اعلان فشاری آماده‌سازی شده',
                              style: lalezar(21, Colors.white),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              status?.messageFa ??
                                  'وضعیت مجوز در حال بررسی است.',
                              style: vazir(
                                12.5,
                                Colors.white.withValues(alpha: .75),
                                height: 1.8,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                _heroChip(
                                  _service.hasVapidKey
                                      ? 'VAPID تنظیم شده'
                                      : 'VAPID تنظیم نشده',
                                  active: _service.hasVapidKey,
                                ),
                                _heroChip(
                                  _service.registeredOnServer
                                      ? 'دستگاه روی سرور ثبت است'
                                      : 'ثبت سروری انجام نشده',
                                  active: _service.registeredOnServer,
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: BizButton(
                        label: _service.busy
                            ? 'در حال بررسی…'
                            : 'فعال‌سازی مجوز اعلان',
                        icon: HugeIcons.strokeRoundedNotification01,
                        expand: true,
                        onPressed: _service.busy
                            ? null
                            : _service.requestPermission,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: BizButton(
                        label: 'اعلان آزمایشی',
                        icon: HugeIcons.strokeRoundedSent,
                        dark: true,
                        expand: true,
                        onPressed: () async {
                          final ok = await _service.showTestNotification();
                          if (context.mounted && !ok) {
                            showBizSnack(
                              context,
                              _service.lastMessageFa ??
                                  'اعلان آزمایشی فرستاده نشد.',
                              error: true,
                            );
                          }
                        },
                      ),
                    ),
                  ],
                ),
                if (_service.lastMessageFa != null) ...[
                  const SizedBox(height: 12),
                  BizCard(
                    glass: true,
                    child: Text(
                      _service.lastMessageFa!,
                      style: vazir(12.5, pal.textPrimary, height: 1.8),
                    ),
                  ),
                ],
                const SectionTitle('ترجیحات اعلان'),
                BizCard(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 6,
                  ),
                  child: Material(
                    type: MaterialType.transparency,
                    child: Column(
                      children: [
                        SwitchListTile.adaptive(
                          contentPadding: EdgeInsets.zero,
                          title: Text(
                            'اعلان فشاری روشن باشد',
                            style: vazir(
                              14,
                              pal.textPrimary,
                              weight: FontWeight.w800,
                            ),
                          ),
                          subtitle: Text(
                            'خاموش کردن آن اعلان‌های داخل برنامه را حذف نمی‌کند.',
                            style: vazir(12, pal.textSecondary),
                          ),
                          value: prefs.enabled,
                          activeThumbColor: BizColors.limeDeep,
                          onChanged: (value) => _service.updatePreferences(
                            prefs.copyWith(enabled: value),
                          ),
                        ),
                        const Divider(height: 1),
                        for (final category in PushCategory.values)
                          SwitchListTile.adaptive(
                            contentPadding: EdgeInsets.zero,
                            title: Text(
                              category.label,
                              style: vazir(
                                13.5,
                                pal.textPrimary,
                                weight: FontWeight.w800,
                              ),
                            ),
                            subtitle: Text(
                              category.description,
                              style: vazir(12, pal.textSecondary),
                            ),
                            value: prefs.categories.contains(category),
                            activeThumbColor: BizColors.limeDeep,
                            onChanged: prefs.enabled
                                ? (value) {
                                    final categories = {...prefs.categories};
                                    value
                                        ? categories.add(category)
                                        : categories.remove(category);
                                    _service.updatePreferences(
                                      prefs.copyWith(categories: categories),
                                    );
                                  }
                                : null,
                          ),
                      ],
                    ),
                  ),
                ),
                const SectionTitle('زمان‌بندی یادآوری'),
                BizCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'یادآوری سررسید',
                        style: vazir(
                          13.5,
                          pal.textPrimary,
                          weight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final days in const [0, 1, 3, 7, 14])
                            BizChip(
                              label: days == 0
                                  ? 'همان روز'
                                  : '${FaNum.ofInt(days)} روز قبل',
                              color: BizColors.limeDeep,
                              selected: prefs.reminderLeadDays == days,
                              onTap: () => _service.updatePreferences(
                                prefs.copyWith(reminderLeadDays: days),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      Text(
                        'ساعات سکوت: از ${_hourLabel(prefs.quietStartHour)} تا ${_hourLabel(prefs.quietEndHour)}',
                        style: vazir(
                          13.5,
                          pal.textPrimary,
                          weight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'در این بازه اعلان فشاری فرستاده نمی‌شود؛ اعلان داخل برنامه سر جایش می‌ماند.',
                        style: vazir(12, pal.textSecondary, height: 1.7),
                      ),
                      _hourSlider(
                        context,
                        label: 'شروع سکوت',
                        value: prefs.quietStartHour,
                        onChanged: (hour) => _service.updatePreferences(
                          prefs.copyWith(quietStartHour: hour),
                        ),
                      ),
                      _hourSlider(
                        context,
                        label: 'پایان سکوت',
                        value: prefs.quietEndHour,
                        onChanged: (hour) => _service.updatePreferences(
                          prefs.copyWith(quietEndHour: hour),
                        ),
                      ),
                    ],
                  ),
                ),
                const SectionTitle('ثبت دستگاه و ارسال سروری'),
                BizCard(
                  glass: true,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'اشتراک این مرورگر و ترجیحات شما در جدول device_tokens ثبت می‌شود. '
                        'برای ارسال واقعی، Edge Function سرور باید با کلید خصوصی VAPID پیام را بفرستد؛ '
                        'در موبایل بومی هم Firebase/APNs لازم است. کلید خصوصی هرگز داخل اپ قرار نمی‌گیرد.',
                        style: vazir(12.5, pal.textSecondary, height: 1.9),
                      ),
                      const SizedBox(height: 12),
                      BizButton(
                        label: 'ثبت این دستگاه روی سرور',
                        icon: HugeIcons.strokeRoundedCloudUpload,
                        expand: true,
                        onPressed: () async {
                          final message = await _service
                              .registerCurrentSubscription();
                          if (context.mounted) {
                            showBizSnack(
                              context,
                              message,
                              error: !_service.registeredOnServer,
                            );
                          }
                        },
                      ),
                    ],
                  ),
                ),
              ],
            ),
    );
  }

  Widget _hourSlider(
    BuildContext context, {
    required String label,
    required int value,
    required ValueChanged<int> onChanged,
  }) {
    final pal = context.pal;
    return Row(
      children: [
        SizedBox(
          width: 82,
          child: Text(label, style: vazir(12.5, pal.textSecondary)),
        ),
        Expanded(
          child: Slider(
            value: value.toDouble(),
            min: 0,
            max: 23,
            divisions: 23,
            activeColor: BizColors.limeDeep,
            label: _hourLabel(value),
            onChanged: (next) => onChanged(next.round()),
          ),
        ),
        SizedBox(
          width: 54,
          child: Text(
            _hourLabel(value),
            textAlign: TextAlign.end,
            style: vazir(12.5, pal.textPrimary, weight: FontWeight.w800),
          ),
        ),
      ],
    );
  }
}
