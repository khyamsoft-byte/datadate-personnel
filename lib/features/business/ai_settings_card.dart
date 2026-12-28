import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:provider/provider.dart';

import '../../app/theme/app_palette.dart';
import '../../core/utils/fa_num.dart';
import 'ai_service.dart';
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
  bool _testing = false;
  String? _testResult;
  bool _testOk = false;
  double _temperature = 0.3;
  int _maxTokens = 1024;
  int _timeoutSeconds = 45;
  bool _includeBusinessData = true;
  bool _confirmBeforeSending = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_init) return;
    _init = true;
    final settings = context.read<BusinessSuiteProvider>().aiSettings;
    _provider = settings.provider;
    _model.text = settings.model;
    _endpoint.text = settings.endpoint;
    _temperature = settings.temperature;
    _maxTokens = settings.maxTokens;
    _timeoutSeconds = settings.timeoutSeconds;
    _includeBusinessData = settings.includeBusinessData;
    _confirmBeforeSending = settings.confirmBeforeSendingBusinessData;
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
      child: Material(
        type: MaterialType.transparency,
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
                  DropdownMenuItem(
                    value: p,
                    child: Text(
                      p.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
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
            const SizedBox(height: 6),
            _sliderRow(
              context,
              title: 'دقت پاسخ',
              subtitle:
                  'خلاقیت مدل ${FaNum.convert(_temperature.toStringAsFixed(2))}',
              value: _temperature,
              min: 0,
              max: 1,
              divisions: 20,
              onChanged: (v) => setState(() => _temperature = v),
            ),
            _sliderRow(
              context,
              title: 'طول پاسخ',
              subtitle: 'حداکثر ${FaNum.ofInt(_maxTokens)} توکن',
              value: _maxTokens.toDouble(),
              min: 128,
              max: 4096,
              divisions: 31,
              onChanged: (v) => setState(() => _maxTokens = v.round()),
            ),
            _sliderRow(
              context,
              title: 'مهلت پاسخ',
              subtitle: '${FaNum.ofInt(_timeoutSeconds)} ثانیه',
              value: _timeoutSeconds.toDouble(),
              min: 10,
              max: 120,
              divisions: 22,
              onChanged: (v) => setState(() => _timeoutSeconds = v.round()),
            ),
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              title: Text(
                'ارسال خلاصهٔ کسب‌وکار به دستیار',
                style: vazir(13.5, pal.textPrimary, weight: FontWeight.w800),
              ),
              subtitle: Text(
                'خاموش یعنی فقط پرسش شما فرستاده می‌شود؛ دادهٔ خام کامل هرگز ارسال نمی‌شود.',
                style: vazir(12, pal.textSecondary, height: 1.7),
              ),
              value: _includeBusinessData,
              activeThumbColor: BizColors.limeDeep,
              onChanged: (v) => setState(() => _includeBusinessData = v),
            ),
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              title: Text(
                'تأیید پیش از ارسال دادهٔ کسب‌وکار',
                style: vazir(13.5, pal.textPrimary, weight: FontWeight.w800),
              ),
              subtitle: Text(
                'هر بار پیش از فرستادن خلاصهٔ فروش و پرسنل از شما می‌پرسد.',
                style: vazir(12, pal.textSecondary, height: 1.7),
              ),
              value: _confirmBeforeSending,
              activeThumbColor: BizColors.limeDeep,
              onChanged: _includeBusinessData
                  ? (v) => setState(() => _confirmBeforeSending = v)
                  : null,
            ),
            if (_testResult != null)
              Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: (_testOk ? pal.success : pal.danger).withValues(
                    alpha: .12,
                  ),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: (_testOk ? pal.success : pal.danger).withValues(
                      alpha: .4,
                    ),
                  ),
                ),
                child: Text(
                  _testResult!,
                  style: vazir(12.5, pal.textPrimary, height: 1.7),
                ),
              ),
            Row(
              children: [
                Expanded(
                  child: BizButton(
                    label: 'ذخیره تنظیمات هوش مصنوعی',
                    icon: HugeIcons.strokeRoundedTick02,
                    expand: true,
                    onPressed: () async {
                      final endpointError = AiSettings.validateEndpoint(
                        _endpoint.text,
                      );
                      if (endpointError != null) {
                        showBizSnack(context, endpointError, error: true);
                        return;
                      }
                      if (_apiKey.text.trim().isNotEmpty) {
                        await provider.saveApiKey(_apiKey.text);
                        _apiKey.clear();
                      }
                      await provider.setAiSettings(
                        settings.copyWith(
                          provider: _provider,
                          model: _model.text.trim(),
                          endpoint: _endpoint.text.trim(),
                          temperature: _temperature,
                          maxTokens: _maxTokens,
                          timeoutSeconds: _timeoutSeconds,
                          includeBusinessData: _includeBusinessData,
                          confirmBeforeSendingBusinessData:
                              _confirmBeforeSending,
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
            const SizedBox(height: 10),
            BizButton(
              label: _testing
                  ? 'در حال تست اتصال…'
                  : 'تست اتصال بدون دادهٔ کسب‌وکار',
              icon: HugeIcons.strokeRoundedWifi01,
              dark: true,
              expand: true,
              onPressed: _testing
                  ? null
                  : () async {
                      final endpointError = AiSettings.validateEndpoint(
                        _endpoint.text,
                      );
                      if (endpointError != null) {
                        setState(() {
                          _testOk = false;
                          _testResult = endpointError;
                        });
                        return;
                      }
                      setState(() {
                        _testing = true;
                        _testResult = null;
                      });
                      try {
                        final key = _apiKey.text.trim().isNotEmpty
                            ? _apiKey.text.trim()
                            : await provider.readApiKey();
                        final result = await AiService.testConnection(
                          settings: settings.copyWith(
                            provider: _provider,
                            model: _model.text.trim(),
                            endpoint: _endpoint.text.trim(),
                            temperature: _temperature,
                            timeoutSeconds: _timeoutSeconds,
                          ),
                          apiKey: key,
                        );
                        if (mounted) {
                          setState(() {
                            _testOk = true;
                            _testResult = result;
                          });
                        }
                      } on AiServiceException catch (e) {
                        if (mounted) {
                          setState(() {
                            _testOk = false;
                            _testResult = e.message;
                          });
                        }
                      } finally {
                        if (mounted) setState(() => _testing = false);
                      }
                    },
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
      ),
    );
  }

  Widget _sliderRow(
    BuildContext context, {
    required String title,
    required String subtitle,
    required double value,
    required double min,
    required double max,
    required int divisions,
    required ValueChanged<double> onChanged,
  }) {
    final pal = context.pal;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              flex: 2,
              child: Text(
                title,
                style: vazir(13.5, pal.textPrimary, weight: FontWeight.w800),
              ),
            ),
            Expanded(
              flex: 3,
              child: Text(
                subtitle,
                textAlign: TextAlign.end,
                style: vazir(11.5, pal.textSecondary),
              ),
            ),
          ],
        ),
        Slider(
          value: value.clamp(min, max),
          min: min,
          max: max,
          divisions: divisions,
          activeColor: BizColors.limeDeep,
          onChanged: onChanged,
        ),
      ],
    );
  }
}
