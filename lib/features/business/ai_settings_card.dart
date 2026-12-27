import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:provider/provider.dart';

import '../../app/theme/app_palette.dart';
import 'business_models.dart';
import 'business_provider.dart';
import 'widgets.dart';

/// کارت تنظیمات هوش مصنوعی (BYOK)؛ هم در تنظیمات و هم در صفحهٔ دستیار
/// استفاده می‌شود. سوییچ اصلی پیش‌فرض خاموش است؛ خاموش کردن آن کلید
/// ذخیره‌شده در حافظهٔ امن را حذف نمی‌کند و هیچ درخواستی ارسال نمی‌شود.
class AiSettingsCard extends StatefulWidget {
  const AiSettingsCard({super.key, this.showAssistantLink = false});
  final bool showAssistantLink;

  @override
  State<AiSettingsCard> createState() => _AiSettingsCardState();
}

class _AiSettingsCardState extends State<AiSettingsCard> {
  final _apiKey = TextEditingController();
  final _model = TextEditingController();
  final _endpoint = TextEditingController();
  AiProvider? _provider;
  bool _init = false;
  bool _showKey = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_init) return;
    _init = true;
    final settings = context.read<BusinessSuiteProvider>().aiSettings;
    _provider = settings.provider;
    _model.text = settings.model;
    _endpoint.text = settings.endpoint;
  }

  @override
  void dispose() {
    _apiKey.dispose();
    _model.dispose();
    _endpoint.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final provider = context.watch<BusinessSuiteProvider>();
    final settings = provider.aiSettings;
    _provider ??= settings.provider;
    return BizCard(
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
                      'هوش مصنوعی',
                      style: vazir(
                        14,
                        pal.textPrimary,
                        weight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      settings.enabled
                          ? 'روشن است؛ فقط با کلید خودتان و هنگام درخواست شما فراخوانی می‌شود.'
                          : 'خاموش است؛ ورودی‌های دستیار پنهان‌اند، هیچ درخواستی ارسال نمی‌شود و کلیدتان حفظ می‌شود.',
                      style: vazir(12, pal.textSecondary),
                    ),
                  ],
                ),
              ),
              Switch(
                key: const ValueKey('ai-master-toggle'),
                value: settings.enabled,
                activeThumbColor: BizColors.limeDeep,
                onChanged: (v) =>
                    provider.setAiSettings(settings.copyWith(enabled: v)),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.only(bottom: 6, right: 4),
            child: Text(
              'ارائه‌دهنده (کلید خودتان)',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: vazir(13, pal.textSecondary, weight: FontWeight.w700),
            ),
          ),
          DropdownButtonFormField<AiProvider>(
            initialValue: _provider,
            isExpanded: true,
            decoration: InputDecoration(
              filled: true,
              fillColor: pal.surface,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide(color: pal.border),
              ),
            ),
            items: [
              for (final p in AiProvider.values)
                DropdownMenuItem(value: p, child: Text(p.label, maxLines: 1, overflow: TextOverflow.ellipsis)),
            ],
            onChanged: (p) {
              if (p == null) return;
              setState(() {
                _provider = p;
                _model.text = p.defaultModel;
                _endpoint.text = p.defaultEndpoint;
              });
            },
          ),
          const SizedBox(height: 10),
          BizTextField(
            controller: _apiKey,
            label: provider.hasApiKey
                ? 'کلید API (ثبت شده و ماسک‌شده؛ برای تغییر، کلید تازه را وارد کنید)'
                : 'کلید API',
            hint: provider.hasApiKey ? '••••••••••••' : 'کلید سرویس انتخابی',
            obscure: !_showKey,
            suffixIcon: IconButton(
              tooltip: _showKey ? 'پنهان کردن' : 'نمایش هنگام تایپ',
              onPressed: () => setState(() => _showKey = !_showKey),
              icon: HugeIcon(
                icon: _showKey
                    ? HugeIcons.strokeRoundedViewOff
                    : HugeIcons.strokeRoundedView,
                size: 19,
                color: pal.textSecondary,
              ),
            ),
          ),
          BizTextField(controller: _model, label: 'مدل', hint: 'نام مدل'),
          BizTextField(
            controller: _endpoint,
            label: 'نشانی سرویس',
            hint: 'https://…',
          ),
          Row(
            children: [
              Expanded(
                child: BizButton(
                  label: 'ذخیره تنظیمات هوش مصنوعی',
                  icon: HugeIcons.strokeRoundedTick02,
                  expand: true,
                  onPressed: () async {
                    if (_apiKey.text.trim().isNotEmpty) {
                      await provider.saveApiKey(_apiKey.text);
                      _apiKey.clear();
                    }
                    await provider.setAiSettings(
                      settings.copyWith(
                        provider: _provider,
                        model: _model.text.trim(),
                        endpoint: _endpoint.text.trim(),
                      ),
                    );
                    if (context.mounted) {
                      showBizSnack(
                        context,
                        'ذخیره شد؛ کلید فقط در حافظهٔ امن دستگاه می‌ماند.',
                      );
                    }
                  },
                ),
              ),
              if (provider.hasApiKey) ...[
                const SizedBox(width: 10),
                BizButton(
                  label: 'حذف کلید',
                  icon: HugeIcons.strokeRoundedDelete02,
                  dark: true,
                  onPressed: () async {
                    await provider.saveApiKey('');
                    if (context.mounted) {
                      showBizSnack(context, 'کلید API حذف شد.');
                    }
                  },
                ),
              ],
            ],
          ),
          if (widget.showAssistantLink && settings.enabled) ...[
            const SizedBox(height: 10),
            BizButton(
              label: 'باز کردن دستیار هوش مصنوعی',
              icon: HugeIcons.strokeRoundedSparkles,
              dark: true,
              expand: true,
              onPressed: () => context.push('/ai'),
            ),
          ],
        ],
      ),
    );
  }
}
