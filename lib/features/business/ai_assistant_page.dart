import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:http/http.dart' as http;
import 'package:provider/provider.dart';

import '../../app/theme/app_palette.dart';
import '../../core/utils/fa_num.dart';
import '../../core/utils/formatters.dart';
import '../../data/mock/app_database.dart';
import 'business_models.dart';
import 'business_provider.dart';
import 'invoice_form_page.dart';
import 'widgets.dart';

class _ChatMessage {
  const _ChatMessage(this.text, {required this.fromUser});
  final String text;
  final bool fromUser;
}

/// دستیار هوش مصنوعی: وابسته به پلن و کلید فعال‌سازی؛ کلید API فقط در
/// حافظه امن دستگاه می‌ماند. ساخت فاکتور از متن با تجزیه فارسی یا JSON مدل.
class AiAssistantPage extends StatefulWidget {
  const AiAssistantPage({super.key});

  @override
  State<AiAssistantPage> createState() => _AiAssistantPageState();
}

class _AiAssistantPageState extends State<AiAssistantPage> {
  final _input = TextEditingController();
  final _apiKey = TextEditingController();
  final _model = TextEditingController();
  final _endpoint = TextEditingController();
  final List<_ChatMessage> _messages = [];
  bool _busy = false;
  String? _error;
  bool _settingsInit = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_settingsInit) return;
    _settingsInit = true;
    final settings = context.read<BusinessSuiteProvider>().aiSettings;
    _model.text = settings.model;
    _endpoint.text = settings.endpoint;
  }

  @override
  void dispose() {
    _input.dispose();
    _apiKey.dispose();
    _model.dispose();
    _endpoint.dispose();
    super.dispose();
  }

  String _contextSummary(BusinessSuiteProvider provider, AppDatabase db) {
    final staff = db.employees
        .where((e) => e.isActive)
        .map((e) => e.fullName)
        .join('، ');
    final recent = provider.invoices
        .take(5)
        .map(
          (i) =>
              'فاکتور ${i.number} برای ${i.customerName}: ${i.grandTotal.round()} تومان (${i.effectiveStatus.label})',
        );
    return 'کسب‌وکار: ${provider.profile.name.isEmpty ? 'ثبت نشده' : provider.profile.name}\n'
        'پرسنل فعال: ${staff.isEmpty ? 'ندارد' : staff}\n'
        'فروش کل: ${provider.totalSales.round()} تومان، دریافت‌شده: ${provider.totalCollected.round()}، مانده طلب: ${provider.totalReceivable.round()}\n'
        'تعداد فاکتور: ${provider.invoices.length}، حضور امروز: ${provider.todayEntries.length}، درخواست در انتظار: ${provider.pendingRequests.length}\n'
        'فاکتورهای اخیر:\n${recent.isEmpty ? 'ندارد' : recent.join('\n')}';
  }

  Future<String> _askModel(String prompt) async {
    final provider = context.read<BusinessSuiteProvider>();
    final key = await provider.readApiKey();
    if (key == null || key.isEmpty) {
      throw const _AiException(
        'کلید API ثبت نشده است؛ در بخش تنظیمات همین صفحه آن را وارد کنید.',
      );
    }
    final uri = Uri.tryParse(provider.aiSettings.endpoint.trim());
    if (uri == null || !uri.hasScheme) {
      throw const _AiException('نشانی سرویس هوش مصنوعی معتبر نیست.');
    }
    http.Response response;
    try {
      response = await http
          .post(
            uri,
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $key',
            },
            body: jsonEncode({
              'model': provider.aiSettings.model,
              'messages': [
                {
                  'role': 'system',
                  'content':
                      'تو دستیار فارسی مدیریت کسب‌وکار هستی. کوتاه، دقیق و عملی پاسخ بده. '
                      'فقط بر اساس داده‌های داده‌شده صحبت کن و عددی از خودت نساز.',
                },
                {'role': 'user', 'content': prompt},
              ],
              'temperature': 0.3,
            }),
          )
          .timeout(const Duration(seconds: 45));
    } catch (_) {
      throw const _AiException(
        'ارتباط با سرویس هوش مصنوعی برقرار نشد؛ اینترنت و نشانی سرویس را بررسی کنید.',
      );
    }
    if (response.statusCode == 401 || response.statusCode == 403) {
      throw const _AiException(
        'کلید API پذیرفته نشد؛ کلید را دوباره بررسی کنید.',
      );
    }
    if (response.statusCode == 429) {
      throw const _AiException(
        'سقف استفاده از سرویس پر شده است؛ کمی بعد تلاش کنید.',
      );
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw _AiException(
        'سرویس هوش مصنوعی خطا برگرداند (کد ${FaNum.ofInt(response.statusCode)}).',
      );
    }
    try {
      final decoded = jsonDecode(utf8.decode(response.bodyBytes)) as Map;
      final choices = decoded['choices'] as List;
      final message = (choices.first as Map)['message'] as Map;
      return (message['content'] as String).trim();
    } catch (_) {
      throw const _AiException('پاسخ سرویس هوش مصنوعی قابل خواندن نبود.');
    }
  }

  Future<void> _send() async {
    final text = _input.text.trim();
    if (text.isEmpty || _busy) return;
    final provider = context.read<BusinessSuiteProvider>();
    final db = context.read<AppDatabase>();
    setState(() {
      _messages.add(_ChatMessage(text, fromUser: true));
      _input.clear();
      _busy = true;
      _error = null;
    });
    try {
      final answer = await _askModel(
        'داده‌های کسب‌وکار:\n${_contextSummary(provider, db)}\n\nپرسش کاربر: $text',
      );
      if (mounted) {
        setState(() => _messages.add(_ChatMessage(answer, fromUser: false)));
      }
    } on _AiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// تجزیه ساده فارسی: «فاکتور برای علی: اصلاح مو ۲ عدد ۳۰۰ هزار، رنگ مو ۵۰۰۰۰۰»
  Invoice? _parseInvoiceLocally(String text, BusinessSuiteProvider provider) {
    final normalized = FaNum.toLatin(text)
        .replaceAll('٬', '')
        .replaceAll(',', ' ')
        .replaceAll('،', '\n')
        .replaceAll(':', '\n')
        .replaceAll('؛', '\n');
    var customer = '';
    final customerMatch = RegExp(
      r'(?:برای|مشتری)\s+([^\n\d]+)',
    ).firstMatch(normalized);
    if (customerMatch != null) {
      customer = customerMatch.group(1)!.trim().split(' ').take(3).join(' ');
    }
    num amountOf(String raw, String? unit) {
      var value = parseAmount(raw);
      if (unit == 'هزار') value *= 1000;
      if (unit == 'میلیون') value *= 1000000;
      return value;
    }

    final items = <InvoiceItem>[];
    for (final line in normalized.split('\n')) {
      final match = RegExp(
        r'([^\d]+?)\s+(\d+)?\s*(?:عدد|تا|جلسه|ساعت)?\s*(\d{3,})\s*(هزار|میلیون)?',
      ).firstMatch(line.trim());
      if (match == null) continue;
      final name = match
          .group(1)!
          .replaceAll(RegExp(r'فاکتور|برای|مشتری'), '')
          .trim();
      if (name.isEmpty || name == customer) continue;
      items.add(
        InvoiceItem(
          id: BusinessSuiteProvider.newId(),
          name: name,
          qty: double.tryParse(match.group(2) ?? '') ?? 1,
          unitPrice: amountOf(match.group(3)!, match.group(4)),
        ),
      );
    }
    if (items.isEmpty) return null;
    return Invoice(
      id: BusinessSuiteProvider.newId(),
      number: provider.nextInvoiceNumber(),
      customerName: customer.isEmpty ? 'مشتری' : customer,
      customerId: '',
      items: items,
      status: InvoiceStatus.draft,
      letterhead: provider.profile.defaultLetterhead,
    );
  }

  Future<void> _createInvoiceFromText() async {
    final text = _input.text.trim();
    if (text.isEmpty) {
      showBizSnack(
        context,
        'متن فاکتور را بنویسید؛ مثلاً: فاکتور برای علی: اصلاح مو ۲ عدد ۳۰۰ هزار',
        error: true,
      );
      return;
    }
    final provider = context.read<BusinessSuiteProvider>();
    Invoice? draft;
    if (provider.hasApiKey) {
      setState(() {
        _busy = true;
        _error = null;
      });
      try {
        final answer = await _askModel(
          'از متن زیر یک فاکتور بساز و فقط JSON معتبر برگردان با کلیدهای '
          'customerName و items (آرایه‌ای از name, qty, unit, unitPrice). '
          'قیمت‌ها به تومان و عددی باشند.\nمتن: $text',
        );
        final jsonText = answer.replaceAll(RegExp(r'```json|```'), '').trim();
        final decoded = jsonDecode(jsonText) as Map;
        final items = ((decoded['items'] as List?) ?? const [])
            .map((e) {
              final m = Map<String, dynamic>.from(e as Map);
              return InvoiceItem(
                id: BusinessSuiteProvider.newId(),
                name: m['name'] as String? ?? '',
                qty: (m['qty'] as num?)?.toDouble() ?? 1,
                unit: m['unit'] as String? ?? 'عدد',
                unitPrice: m['unitPrice'] as num? ?? 0,
              );
            })
            .where((i) => i.name.isNotEmpty)
            .toList();
        if (items.isNotEmpty) {
          draft = Invoice(
            id: BusinessSuiteProvider.newId(),
            number: provider.nextInvoiceNumber(),
            customerName: decoded['customerName'] as String? ?? 'مشتری',
            customerId: '',
            items: items,
            status: InvoiceStatus.draft,
            letterhead: provider.profile.defaultLetterhead,
          );
        }
      } catch (_) {
        draft = null; // برگشت به تجزیه محلی
      } finally {
        if (mounted) setState(() => _busy = false);
      }
    }
    draft ??= _parseInvoiceLocally(text, provider);
    if (!mounted) return;
    if (draft == null) {
      setState(
        () => _error =
            'از این متن فاکتوری ساخته نشد؛ نام مشتری و هر قلم را با قیمت بنویسید، مثلاً: «فاکتور برای علی: اصلاح مو ۳۰۰ هزار».',
      );
      return;
    }
    showBizSnack(
      context,
      'پیش‌نویس فاکتور ${Fmt.money(draft.grandTotal)} ساخته شد؛ بررسی و ذخیره کنید.',
    );
    await Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => InvoiceFormPage(initial: draft)));
  }

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final provider = context.watch<BusinessSuiteProvider>();

    if (!provider.aiAllowed) {
      return BizScaffold(
        title: 'دستیار هوش مصنوعی',
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const BizHero(
              title: 'دستیار هوشمند کسب‌وکار',
              subtitle: 'در پلن حرفه‌ای و سازمانی فعال است.',
              trailing: Biz3dIcon('ai', size: 88),
            ),
            BizEmptyState(
              icon3d: 'ai',
              title: 'هوش مصنوعی در پلن پایه قفل است',
              message:
                  'با دوره آزمایشی رایگان یا پلن حرفه‌ای، تحلیل فروش و ساخت فاکتور از متن فعال می‌شود.',
              actionLabel: 'مشاهده پلن‌ها',
              onAction: () => context.push('/subscription'),
            ),
          ],
        ),
      );
    }

    return BizScaffold(
      title: 'دستیار هوش مصنوعی',
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          const BizHero(
            title: 'از کسب‌وکارتان بپرسید',
            subtitle: 'تحلیل فروش، مطالبات و ساخت فاکتور از متن فارسی',
            trailing: Biz3dIcon('ai', size: 88),
          ),
          const SectionTitle('تنظیمات هوش مصنوعی'),
          BizCard(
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
                            'فعال‌سازی دستیار',
                            style: vazir(
                              14,
                              pal.textPrimary,
                              weight: FontWeight.w800,
                            ),
                          ),
                          Text(
                            provider.aiSettings.enabled
                                ? 'دستیار روشن است.'
                                : 'تا وقتی روشن نکنید، هیچ درخواستی ارسال نمی‌شود.',
                            style: vazir(12, pal.textSecondary),
                          ),
                        ],
                      ),
                    ),
                    Switch(
                      value: provider.aiSettings.enabled,
                      activeThumbColor: BizColors.limeDeep,
                      onChanged: (v) => provider.setAiSettings(
                        provider.aiSettings.copyWith(enabled: v),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                BizTextField(
                  controller: _apiKey,
                  label: provider.hasApiKey
                      ? 'کلید API (ثبت شده؛ برای تغییر، کلید تازه را وارد کنید)'
                      : 'کلید API',
                  hint: 'sk-…',
                  obscure: true,
                ),
                BizTextField(
                  controller: _model,
                  label: 'مدل',
                  hint: 'gpt-4o-mini',
                ),
                BizTextField(
                  controller: _endpoint,
                  label: 'نشانی سرویس (سازگار با OpenAI)',
                  hint: 'https://api.openai.com/v1/chat/completions',
                ),
                Row(
                  children: [
                    Expanded(
                      child: BizButton(
                        label: 'ذخیره تنظیمات',
                        icon: HugeIcons.strokeRoundedTick02,
                        expand: true,
                        onPressed: () async {
                          if (_apiKey.text.trim().isNotEmpty) {
                            await provider.saveApiKey(_apiKey.text);
                            _apiKey.clear();
                          }
                          await provider.setAiSettings(
                            provider.aiSettings.copyWith(
                              model: _model.text.trim().isEmpty
                                  ? 'gpt-4o-mini'
                                  : _model.text.trim(),
                              endpoint: _endpoint.text.trim().isEmpty
                                  ? 'https://api.openai.com/v1/chat/completions'
                                  : _endpoint.text.trim(),
                            ),
                          );
                          if (context.mounted) {
                            showBizSnack(
                              context,
                              'تنظیمات ذخیره شد؛ کلید فقط در حافظه امن دستگاه می‌ماند.',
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
              ],
            ),
          ),
          if (!provider.aiSettings.enabled || !provider.hasApiKey) ...[
            const SizedBox(height: 14),
            BizEmptyState(
              icon3d: 'ai',
              title: !provider.aiSettings.enabled
                  ? 'دستیار خاموش است'
                  : 'کلید API ثبت نشده',
              message: !provider.aiSettings.enabled
                  ? 'کلید فعال‌سازی بالا را روشن کنید تا گفتگو شروع شود.'
                  : 'کلید API سرویس هوش مصنوعی را در تنظیمات بالا وارد کنید. ساخت فاکتور از متن بدون کلید هم با تجزیه فارسی کار می‌کند.',
            ),
          ],
          const SectionTitle('گفتگو'),
          if (_messages.isEmpty)
            const BizEmptyState(
              icon3d: 'ai',
              title: 'هنوز پرسشی نپرسیده‌اید',
              message:
                  'مثلاً بپرسید: «مانده طلبم چقدر است؟» یا متن فاکتور بنویسید و دکمه ساخت فاکتور را بزنید.',
            )
          else
            for (final message in _messages)
              Align(
                alignment: message.fromUser
                    ? Alignment.centerLeft
                    : Alignment.centerRight,
                child: Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(14),
                  constraints: const BoxConstraints(maxWidth: 520),
                  decoration: BoxDecoration(
                    color: message.fromUser ? BizColors.black : pal.surface,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: message.fromUser ? BizColors.black : pal.border,
                    ),
                  ),
                  child: Text(
                    message.text,
                    style: vazir(
                      13.5,
                      message.fromUser ? Colors.white : pal.textPrimary,
                    ),
                  ),
                ),
              ),
          if (_busy)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Row(
                children: [
                  const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.4,
                      color: BizColors.limeDeep,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    'در حال آماده‌کردن پاسخ…',
                    style: vazir(13, pal.textSecondary),
                  ),
                ],
              ),
            ),
          if (_error != null) ...[
            const SizedBox(height: 10),
            BizErrorRetry(message: _error!, onRetry: _send),
          ],
          const SizedBox(height: 14),
          BizTextField(
            controller: _input,
            label: 'پرسش یا متن فاکتور',
            hint: 'فاکتور برای علی: اصلاح مو ۲ عدد ۳۰۰ هزار، رنگ مو ۵۰۰ هزار',
            maxLines: 3,
          ),
          Row(
            children: [
              Expanded(
                child: BizButton(
                  label: 'ارسال پرسش',
                  icon: HugeIcons.strokeRoundedSent,
                  expand: true,
                  onPressed: _busy || !provider.aiSettings.enabled
                      ? null
                      : _send,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: BizButton(
                  label: 'ساخت فاکتور از متن',
                  icon: HugeIcons.strokeRoundedInvoice,
                  dark: true,
                  expand: true,
                  onPressed: _busy ? null : _createInvoiceFromText,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _AiException implements Exception {
  const _AiException(this.message);
  final String message;
}
