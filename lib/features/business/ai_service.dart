import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../core/utils/fa_num.dart';
import 'business_models.dart';
import 'business_provider.dart' show BusinessSuiteProvider;

/// سرویس هوش مصنوعی با کلید خود کاربر (BYOK): OpenAI، Gemini،
/// Anthropic و هر سرویس سفارشی سازگار با OpenAI. وقتی سوییچ اصلی
/// خاموش است یا کلیدی نیست، هیچ فراخوانی شبکه‌ای انجام نمی‌شود و
/// تجزیهٔ محلی فارسی با برچسب روشن «تجزیه محلی» به کار می‌رود.
class AiServiceException implements Exception {
  const AiServiceException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// پیش‌نویس فاکتور تجزیه‌شده از متن/صدا؛ فقط پس از تأیید کاربر ذخیره می‌شود.
class ParsedInvoiceDraft {
  ParsedInvoiceDraft({
    required this.customerName,
    required this.items,
    this.discountPercent = 0,
    this.discountAmount = 0,
    this.taxPercent = 0,
    this.settlementDays,
    required this.sourceLabel,
    required this.transcript,
  });

  String customerName;
  List<InvoiceItem> items;
  num discountPercent, discountAmount, taxPercent;
  int? settlementDays;

  /// «هوش مصنوعی» یا «تجزیه محلی» — همیشه به کاربر نشان داده می‌شود.
  final String sourceLabel;
  final String transcript;

  num get subtotal => items.fold<num>(0, (s, i) => s + i.gross);
  num get discountValue =>
      discountAmount > 0 ? discountAmount : subtotal * discountPercent / 100;
  num get grandTotal {
    final base = subtotal - discountValue;
    final total = (base < 0 ? 0 : base) * (1 + taxPercent / 100);
    return total < 0 ? 0 : total;
  }
}

class AiService {
  const AiService._();

  /// پرسش از مدل انتخابی. فقط وقتی سوییچ اصلی روشن و کلید موجود است
  /// صدا زده شود؛ این متد خودش هم هر دو را بررسی می‌کند.
  static Future<String> ask({
    required AiSettings settings,
    required String? apiKey,
    required String prompt,
    String system =
        'تو دستیار فارسی مدیریت کسب‌وکار هستی. کوتاه، دقیق و عملی پاسخ بده. '
        'فقط بر اساس داده‌های داده‌شده صحبت کن و عددی از خودت نساز.',
  }) async {
    if (!settings.enabled) {
      throw const AiServiceException(
        'هوش مصنوعی خاموش است؛ از تنظیمات آن را روشن کنید.',
      );
    }
    final key = apiKey?.trim() ?? '';
    if (key.isEmpty) {
      throw const AiServiceException(
        'کلید API ثبت نشده است؛ در تنظیمات هوش مصنوعی آن را وارد کنید.',
      );
    }
    final endpoint = settings.endpoint.trim().isEmpty
        ? settings.provider.defaultEndpoint
        : settings.endpoint.trim();
    final model = settings.model.trim().isEmpty
        ? settings.provider.defaultModel
        : settings.model.trim();
    final endpointError = AiSettings.validateEndpoint(endpoint);
    if (endpointError != null) throw AiServiceException(endpointError);
    final uri = Uri.parse(endpoint);
    final isAnthropic = settings.provider == AiProvider.anthropic;
    http.Response response;
    try {
      response = await http
          .post(
            uri,
            headers: isAnthropic
                ? {
                    'Content-Type': 'application/json',
                    'x-api-key': key,
                    'anthropic-version': '2023-06-01',
                    'anthropic-dangerous-direct-browser-access': 'true',
                  }
                : {
                    'Content-Type': 'application/json',
                    'Authorization': 'Bearer $key',
                  },
            body: jsonEncode(
              isAnthropic
                  ? {
                      'model': model,
                      'max_tokens': settings.maxTokens,
                      'system': system,
                      'messages': [
                        {'role': 'user', 'content': prompt},
                      ],
                    }
                  : {
                      'model': model,
                      'messages': [
                        {'role': 'system', 'content': system},
                        {'role': 'user', 'content': prompt},
                      ],
                      'temperature': settings.temperature,
                      'max_tokens': settings.maxTokens,
                    },
            ),
          )
          .timeout(Duration(seconds: settings.timeoutSeconds));
    } catch (_) {
      throw const AiServiceException(
        'ارتباط با سرویس هوش مصنوعی برقرار نشد؛ اینترنت، نشانی سرویس و محدودیت مرورگر (CORS) را بررسی کنید.',
      );
    }
    if (response.statusCode == 401 || response.statusCode == 403) {
      throw const AiServiceException(
        'کلید API پذیرفته نشد؛ کلید را دوباره بررسی کنید.',
      );
    }
    if (response.statusCode == 429) {
      throw const AiServiceException(
        'سقف استفاده از سرویس پر شده است؛ کمی بعد تلاش کنید.',
      );
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw AiServiceException(
        'سرویس هوش مصنوعی خطا برگرداند (کد ${FaNum.ofInt(response.statusCode)}).',
      );
    }
    try {
      final decoded = jsonDecode(utf8.decode(response.bodyBytes)) as Map;
      if (isAnthropic) {
        final content = decoded['content'] as List;
        return ((content.first as Map)['text'] as String).trim();
      }
      final choices = decoded['choices'] as List;
      final message = (choices.first as Map)['message'] as Map;
      return (message['content'] as String).trim();
    } catch (_) {
      throw const AiServiceException('پاسخ سرویس هوش مصنوعی قابل خواندن نبود.');
    }
  }

  /// تست اتصال با یک درخواست بسیار کوتاه و بدون هیچ دادهٔ کسب‌وکار.
  /// سوییچ اصلی برای تست لازم نیست روشن باشد، اما کلید لازم است؛
  /// این متد فقط با اقدام صریح کاربر در تنظیمات صدا زده می‌شود.
  static Future<String> testConnection({
    required AiSettings settings,
    required String? apiKey,
  }) async {
    final answer = await ask(
      settings: settings.copyWith(enabled: true, maxTokens: 128),
      apiKey: apiKey,
      system: 'فقط با واژهٔ «آماده» پاسخ بده.',
      prompt: 'آماده‌ای؟',
    );
    return answer.trim().isEmpty
        ? 'اتصال برقرار شد، اما پاسخ مدل خالی بود.'
        : 'اتصال و مدل پاسخ دادند: ${answer.trim()}';
  }

  /// تجزیهٔ متن فاکتور: با مدل (اگر روشن و کلیددار) وگرنه محلی.
  /// خطای مدل هم به تجزیهٔ محلی برمی‌گردد و برچسبش روشن است.
  static Future<ParsedInvoiceDraft?> parseInvoice({
    required String transcript,
    required AiSettings settings,
    required String? apiKey,
  }) async {
    final text = transcript.trim();
    if (text.isEmpty) return null;
    if (settings.enabled && (apiKey?.trim().isNotEmpty ?? false)) {
      try {
        final answer = await ask(
          settings: settings,
          apiKey: apiKey,
          system: 'تو فقط JSON معتبر برمی‌گردانی، بدون هیچ توضیح اضافه.',
          prompt:
              'از متن فارسی زیر یک فاکتور بساز و فقط JSON معتبر برگردان با کلیدهای '
              'customerName (رشته)، items (آرایه‌ای از name, qty, unit, unitPrice)، '
              'discountPercent، discountAmount، taxPercent و settlementDays (عدد یا null). '
              'قیمت واحد به تومان و عددی باشد؛ «۱۸۰ تومن» یعنی ۱۸۰۰۰۰ تومان. '
              'اگر چیزی در متن نیست صفر یا null بگذار و چیزی از خودت نساز.\nمتن: $text',
        );
        final draft = _fromModelJson(answer, text);
        if (draft != null) return draft;
      } on AiServiceException {
        final local = parseInvoiceLocally(text);
        if (local == null) return null;
        return ParsedInvoiceDraft(
          customerName: local.customerName,
          items: local.items,
          discountPercent: local.discountPercent,
          discountAmount: local.discountAmount,
          taxPercent: local.taxPercent,
          settlementDays: local.settlementDays,
          sourceLabel: 'تجزیه محلی (سرویس هوش مصنوعی پاسخ نداد)',
          transcript: text,
        );
      }
    }
    return parseInvoiceLocally(text);
  }

  static ParsedInvoiceDraft? _fromModelJson(String answer, String transcript) {
    try {
      final jsonText = answer.replaceAll(RegExp(r'```json|```'), '').trim();
      final start = jsonText.indexOf('{');
      final end = jsonText.lastIndexOf('}');
      if (start < 0 || end <= start) return null;
      final decoded =
          jsonDecode(jsonText.substring(start, end + 1))
              as Map<String, dynamic>;
      final items = ((decoded['items'] as List?) ?? const [])
          .map((e) {
            final m = Map<String, dynamic>.from(e as Map);
            return InvoiceItem(
              id: BusinessSuiteProvider.newId(),
              name: (m['name'] as String? ?? '').trim(),
              qty: (m['qty'] as num?)?.toDouble() ?? 1,
              unit: (m['unit'] as String? ?? 'عدد').trim().isEmpty
                  ? 'عدد'
                  : (m['unit'] as String).trim(),
              unitPrice: m['unitPrice'] as num? ?? 0,
            );
          })
          .where((i) => i.name.isNotEmpty)
          .toList();
      if (items.isEmpty) return null;
      return ParsedInvoiceDraft(
        customerName: (decoded['customerName'] as String? ?? '').trim(),
        items: items,
        discountPercent: decoded['discountPercent'] as num? ?? 0,
        discountAmount: decoded['discountAmount'] as num? ?? 0,
        taxPercent: decoded['taxPercent'] as num? ?? 0,
        settlementDays: (decoded['settlementDays'] as num?)?.round(),
        sourceLabel: 'هوش مصنوعی',
        transcript: transcript,
      );
    } catch (_) {
      return null;
    }
  }

  // ---------------------------------------------------------- تجزیه محلی
  static const _wordNumbers = <String, num>{
    'یک': 1,
    'یه': 1,
    'دو': 2,
    'سه': 3,
    'چهار': 4,
    'پنج': 5,
    'شش': 6,
    'شیش': 6,
    'هفت': 7,
    'هشت': 8,
    'نه': 9,
    'ده': 10,
    'یازده': 11,
    'دوازده': 12,
    'سیزده': 13,
    'چهارده': 14,
    'پانزده': 15,
    'شانزده': 16,
    'هفده': 17,
    'هجده': 18,
    'نوزده': 19,
    'بیست': 20,
    'سی': 30,
    'چهل': 40,
    'پنجاه': 50,
    'شصت': 60,
    'هفتاد': 70,
    'هشتاد': 80,
    'نود': 90,
    'صد': 100,
    'یکصد': 100,
    'دویست': 200,
    'سیصد': 300,
    'چهارصد': 400,
    'پانصد': 500,
    'ششصد': 600,
    'هفتصد': 700,
    'هشتصد': 800,
    'نهصد': 900,
  };

  static String _normalize(String text) {
    var t = FaNum.toLatin(text)
        .replaceAll('ي', 'ی')
        .replaceAll('ك', 'ک')
        .replaceAll('٬', '')
        .replaceAll(RegExp(r'(?<=\d),(?=\d)'), '');
    // عددهای مرکب گفتاری: «دویست و پنجاه» یک عدد است، نه دو بخش.
    final words = _wordNumbers.keys.join('|');
    final compound = RegExp('($words)\\s+و\\s+($words)');
    while (compound.hasMatch(t)) {
      t = t.replaceAllMapped(compound, (m) => '${m.group(1)} ${m.group(2)}');
    }
    return t;
  }

  /// مقدار یک عبارت عددی (رقمی یا گفتاری) + واحد پول.
  static num _amountValue(String raw, String? unit) {
    var value = num.tryParse(raw.replaceAll('٫', '.')) ?? 0;
    if (value == 0) {
      for (final token in raw.trim().split(RegExp(r'\s+'))) {
        value += _wordNumbers[token] ?? 0;
      }
    }
    switch (unit) {
      case 'هزار':
        value *= 1000;
      case 'میلیون':
        value *= 1000000;
      case 'تومن':
      case 'تومان':
        // گفتار روزمره: «۱۸۰ تومن» یعنی ۱۸۰ هزار تومان.
        if (value > 0 && value < 10000) value *= 1000;
      default:
        if (value > 0 && value < 1000) value *= 1000;
    }
    return value;
  }

  /// تجزیهٔ محلی فارسی بدون هیچ فراخوانی شبکه‌ای.
  /// نمونه: «برای آقای رضایی دو تا شامپو ۱۸۰ تومن و یه کوتاهی مو ۲۶۰ تومن،
  /// تخفیف ۱۰ درصد، مالیات ۹ درصد، تسویه هفته دیگر»
  /// تجزیهٔ زنده هنگام صحبت: مثل تجزیهٔ محلی، ولی قلم بدون قیمت و
  /// مشتریِ تنها هم برمی‌گردد تا فیلدها همان‌طور که گفته می‌شوند
  /// پر شوند؛ قیمت وقتی گفته شد روی همان ردیف می‌نشیند.
  static ParsedInvoiceDraft? parseInvoiceLivePartial(String transcript) =>
      parseInvoiceLocally(transcript, partial: true);

  static ParsedInvoiceDraft? parseInvoiceLocally(
    String transcript, {
    bool partial = false,
  }) {
    var text = _normalize(transcript).trim();
    if (text.isEmpty) return null;

    // تخفیف، مالیات و تسویه جدا استخراج و از متن حذف می‌شوند.
    num discountPercent = 0, discountAmount = 0, taxPercent = 0;
    int? settlementDays;
    final numPat = r'(\d+(?:٫\d+)?)';
    final discPct = RegExp('تخفیف\\s*$numPat\\s*(?:درصد|٪|%)').firstMatch(text);
    if (discPct != null) {
      discountPercent = num.tryParse(discPct.group(1)!) ?? 0;
      text = text.replaceFirst(discPct.group(0)!, ' ');
    } else {
      final discAmt = RegExp(
        'تخفیف\\s*$numPat\\s*(هزار|میلیون|تومن|تومان)?',
      ).firstMatch(text);
      if (discAmt != null) {
        discountAmount = _amountValue(discAmt.group(1)!, discAmt.group(2));
        text = text.replaceFirst(discAmt.group(0)!, ' ');
      }
    }
    final tax = RegExp(
      '(?:مالیات|ارزش افزوده)\\s*$numPat\\s*(?:درصد|٪|%)?',
    ).firstMatch(text);
    if (tax != null) {
      taxPercent = num.tryParse(tax.group(1)!) ?? 0;
      text = text.replaceFirst(tax.group(0)!, ' ');
    }
    final settleWords = <String, int>{
      'فردا': 1,
      'هفته دیگر': 7,
      'هفته بعد': 7,
      'دو هفته': 14,
      'یک ماه': 30,
      'یک‌ماهه': 30,
      'دو ماهه': 60,
      'سه ماهه': 90,
      'شش ماهه': 180,
      'آخر ماه': 30,
    };
    for (final entry in settleWords.entries) {
      if (text.contains(entry.key)) {
        settlementDays = entry.value;
        text = text.replaceFirst(entry.key, ' ');
        break;
      }
    }
    if (settlementDays == null) {
      final days = RegExp(
        '(?:تسویه|سررسید)?\\s*$numPat\\s*روزه?',
      ).firstMatch(text);
      if (days != null && text.contains('تسویه')) {
        settlementDays = int.tryParse(days.group(1)!);
        text = text.replaceFirst(days.group(0)!, ' ');
      }
    }
    text = text.replaceAll(RegExp(r'تسویه|سررسید'), ' ');

    // مشتری: «برای آقای رضایی …» یا «مشتری علی رضایی …»
    var customer = '';
    final customerMatch = RegExp(
      r'(?:برای|به نام|مشتری)\s+([^\d،؛:\n]+)',
    ).firstMatch(text);
    if (customerMatch != null) {
      final tokens = customerMatch
          .group(1)!
          .trim()
          .split(RegExp(r'\s+'))
          .where((t) => t.isNotEmpty)
          .toList();
      final taken = <String>[];
      for (final token in tokens) {
        if (_wordNumbers.containsKey(token) || token == 'و') break;
        taken.add(token);
        final titled = taken.first == 'آقای' || taken.first == 'خانم';
        if (taken.length >= (titled ? 2 : 1) &&
            customerMatch.group(0)!.startsWith('برای')) {
          break;
        }
        if (taken.length >= 2) break;
      }
      if (taken.isNotEmpty) {
        customer = taken.join(' ');
        final clause = RegExp(
          '(?:برای|به نام|مشتری)\\s+${RegExp.escape(customer)}',
        );
        text = text.replaceFirst(clause, ' ');
      }
    }

    // بخش‌بندی اقلام با «و»، ویرگول و خط جدید.
    final segments = text
        .replaceAll(RegExp(r'[،؛:\n]'), '|')
        .split(RegExp(r'\||\s+و\s+'))
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();

    final items = <InvoiceItem>[];
    final pricePattern = RegExp(
      r'(\d+(?:٫\d+)?)\s*(هزار|میلیون|تومن|تومان)?(?:\s*(?:تومن|تومان))?\s*$',
    );
    final wordPricePattern = RegExp(
      '(?:^|\\s)((?:${_wordNumbers.keys.join('|')})(?:\\s+(?:${_wordNumbers.keys.join('|')}))*?)\\s*(هزار|میلیون|تومن|تومان)(?:\\s*(?:تومن|تومان))?\\s*\$',
    );
    final qtyPattern = RegExp(
      r'(?:^|\s)(\d+(?:٫\d+)?)\s*(تا|عدد|جلسه|ساعت|بسته|کارتن|کیلو|متر|لیتر|دست|جفت)(?:\s+|$)',
    );
    final wordQtyPattern = RegExp(
      '(?:^|\\s)(${_wordNumbers.keys.join('|')})\\s+(تا|عدد|جلسه|ساعت|بسته|کارتن|کیلو|متر|لیتر|دست|جفت)(?:\\s+|\$)',
    );

    for (var segment in segments) {
      segment = segment
          .replaceAll(RegExp(r'فاکتور|ثبت کن|بزن|لطفاً|لطفا'), ' ')
          .trim();
      if (segment.isEmpty) continue;

      num price = 0;
      var rest = segment;
      final priceMatch = pricePattern.firstMatch(segment);
      if (priceMatch != null &&
          segment.substring(0, priceMatch.start).trim().isNotEmpty) {
        price = _amountValue(priceMatch.group(1)!, priceMatch.group(2));
        rest = segment.substring(0, priceMatch.start).trim();
      } else {
        final wordPrice = wordPricePattern.firstMatch(segment);
        if (wordPrice != null &&
            segment.substring(0, wordPrice.start).trim().isNotEmpty) {
          price = _amountValue(wordPrice.group(1)!, wordPrice.group(2));
          rest = segment.substring(0, wordPrice.start).trim();
        }
      }

      double qty = 1;
      var unit = 'عدد';
      final qtyMatch = qtyPattern.firstMatch(rest);
      final wordQtyMatch = qtyMatch == null
          ? wordQtyPattern.firstMatch(rest)
          : null;
      if (qtyMatch != null) {
        qty = double.tryParse(qtyMatch.group(1)!.replaceAll('٫', '.')) ?? 1;
        unit = qtyMatch.group(2) == 'تا' ? 'عدد' : qtyMatch.group(2)!;
        rest = rest.replaceFirst(qtyMatch.group(0)!, ' ');
      } else if (wordQtyMatch != null) {
        qty = (_wordNumbers[wordQtyMatch.group(1)!] ?? 1).toDouble();
        unit = wordQtyMatch.group(2) == 'تا' ? 'عدد' : wordQtyMatch.group(2)!;
        rest = rest.replaceFirst(wordQtyMatch.group(0)!, ' ');
      } else {
        // «یه کوتاهی مو» / «دو شامپو»: عدد گفتاری آغاز بخش، تعداد است.
        final leading = RegExp(
          '^(${_wordNumbers.keys.join('|')})\\s+(.+)\$',
        ).firstMatch(rest.trim());
        if (leading != null) {
          qty = (_wordNumbers[leading.group(1)!] ?? 1).toDouble();
          rest = leading.group(2)!.trim();
        }
      }

      final name = rest
          .replaceAll(
            RegExp(r'قیمت|هر کدام|هرکدام|دانه‌ای|دانه ای|به مبلغ'),
            ' ',
          )
          .replaceAll(RegExp(r'\s+'), ' ')
          .trim();
      if (name.isEmpty || name == customer) continue;
      // قلم بدون قیمت در تجزیهٔ نهایی قابل اعتماد نیست؛ اما در
      // تجزیهٔ زنده همان لحظه نشان داده می‌شود و قیمت بعداً پر می‌شود.
      if (price == 0 && !partial) continue;
      items.add(
        InvoiceItem(
          id: BusinessSuiteProvider.newId(),
          name: name,
          qty: qty,
          unit: unit,
          unitPrice: price,
        ),
      );
    }

    if (items.isEmpty && !(partial && customer.isNotEmpty)) return null;
    return ParsedInvoiceDraft(
      customerName: customer,
      items: items,
      discountPercent: discountPercent,
      discountAmount: discountAmount,
      taxPercent: taxPercent,
      settlementDays: settlementDays,
      sourceLabel: 'تجزیه محلی',
      transcript: transcript.trim(),
    );
  }
}
