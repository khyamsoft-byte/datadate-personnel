/// مدل‌های تنظیمات مرحلهٔ ۶: عمومی، فاکتور (چاپ/تسویه/قالب/مالی/سفارشی)
/// و برچسب‌های سفارشی تگ‌های رنگی. در BusinessSuiteProvider با JSON در
/// SharedPreferences ذخیره می‌شود؛ هیچ دادهٔ نمونه‌ای در کار نیست.
library;

import '../../core/utils/fa_num.dart';
import '../../core/utils/jalali.dart';
import 'business_models.dart';

/// خواندن امن رشته از JSON؛ نوع نادرست یعنی null (پیش‌فرض).
String? _str(Object? value) => value is String ? value : null;

// ---------------------------------------------------------------- عمومی
/// زبان رابط کاربری؛ فعلاً فقط فارسی پشتیبانی می‌شود.
enum AppLanguage {
  fa('فارسی');

  const AppLanguage(this.label);
  final String label;

  static AppLanguage fromKey(String? key) =>
      values.firstWhere((v) => v.name == key, orElse: () => AppLanguage.fa);
}

/// تقویم نمایش تاریخ‌ها؛ فعلاً فقط شمسی پشتیبانی می‌شود.
enum AppCalendar {
  jalali('شمسی');

  const AppCalendar(this.label);
  final String label;

  static AppCalendar fromKey(String? key) =>
      values.firstWhere((v) => v.name == key, orElse: () => AppCalendar.jalali);
}

/// شیوهٔ نمایش ارقام.
enum DigitsMode {
  byLanguage('طبق زبان'),
  persian('فارسی'),
  english('انگلیسی');

  const DigitsMode(this.label);
  final String label;

  /// با زبان فارسی، «طبق زبان» یعنی ارقام فارسی.
  bool get usePersianDigits => this != DigitsMode.english;

  static DigitsMode fromKey(String? key) => values.firstWhere(
    (v) => v.name == key,
    orElse: () => DigitsMode.byLanguage,
  );
}

/// واحد پول نمایش؛ مبلغ‌ها در اپ به تومان نگهداری می‌شوند و برای ریال
/// هنگام نمایش در ۱۰ ضرب می‌شوند.
enum CurrencyUnit {
  toman('تومان', 1),
  rial('ریال', 10);

  const CurrencyUnit(this.label, this.factorFromToman);
  final String label;

  /// ضریب تبدیل از تومان به این واحد.
  final int factorFromToman;

  static CurrencyUnit fromKey(String? key) =>
      values.firstWhere((v) => v.name == key, orElse: () => CurrencyUnit.toman);
}

class GeneralSettings {
  const GeneralSettings({
    this.language = AppLanguage.fa,
    this.calendar = AppCalendar.jalali,
    this.digits = DigitsMode.byLanguage,
    this.currency = CurrencyUnit.toman,
  });

  final AppLanguage language;
  final AppCalendar calendar;
  final DigitsMode digits;
  final CurrencyUnit currency;

  GeneralSettings copyWith({
    AppLanguage? language,
    AppCalendar? calendar,
    DigitsMode? digits,
    CurrencyUnit? currency,
  }) => GeneralSettings(
    language: language ?? this.language,
    calendar: calendar ?? this.calendar,
    digits: digits ?? this.digits,
    currency: currency ?? this.currency,
  );

  /// تبدیل ارقام یک رشته طبق تنظیم ارقام.
  String convertDigits(String input) =>
      digits.usePersianDigits ? FaNum.convert(input) : FaNum.toLatin(input);

  /// قالب‌بندی مبلغ (به تومان) با جداکنندهٔ هزارگان، ارقام و واحد انتخابی.
  String formatMoney(num amountToman, {bool withUnit = true}) {
    final value = (amountToman * currency.factorFromToman).round();
    final raw = value.abs().toString();
    final separator = digits.usePersianDigits ? '٬' : ',';
    final buffer = StringBuffer(value < 0 ? '-' : '');
    for (var i = 0; i < raw.length; i++) {
      if (i > 0 && (raw.length - i) % 3 == 0) buffer.write(separator);
      buffer.write(raw[i]);
    }
    final text = convertDigits(buffer.toString());
    return withUnit ? '$text ${currency.label}' : text;
  }

  /// تاریخ شمسی بلند با ارقام انتخابی (برای پیش‌نمایش زندهٔ تنظیمات).
  String formatJalaliLong(DateTime date) {
    final j = JalaliDate.fromDateTime(date);
    return convertDigits('${j.day} ${j.monthName} ${j.year}');
  }

  Map<String, dynamic> toJson() => {
    'language': language.name,
    'calendar': calendar.name,
    'digits': digits.name,
    'currency': currency.name,
  };

  factory GeneralSettings.fromJson(Map<String, dynamic> j) => GeneralSettings(
    language: AppLanguage.fromKey(_str(j['language'])),
    calendar: AppCalendar.fromKey(_str(j['calendar'])),
    digits: DigitsMode.fromKey(_str(j['digits'])),
    currency: CurrencyUnit.fromKey(_str(j['currency'])),
  );
}

// ---------------------------------------------------------------- فاکتور
/// روش پیش‌فرض تسویهٔ فاکتور جدید.
enum SettlementMethod {
  byDays('تا چند روز'),
  fixedDate('تاریخ مشخص');

  const SettlementMethod(this.label);
  final String label;

  static SettlementMethod fromKey(String? key) => values.firstWhere(
    (v) => v.name == key,
    orElse: () => SettlementMethod.byDays,
  );
}

/// قالب چاپ فاکتور (مستقل از سربرگ‌های داخل فرم فاکتور).
enum InvoicePrintTemplate {
  bwLowInk(
    'سیاه‌وسفید کم‌مصرف',
    'بدون رنگ و پس‌زمینهٔ تیره؛ مناسب چاپ اقتصادی',
  ),
  brandColor('رنگی برند', 'مشکی و لایم با سربرگ انتخابی هر فاکتور'),
  englishLtr(
    'انگلیسی LTR میلادی',
    'چپ‌به‌راست با برچسب انگلیسی و تاریخ میلادی',
  );

  const InvoicePrintTemplate(this.label, this.description);
  final String label;
  final String description;

  static InvoicePrintTemplate fromKey(String? key) => values.firstWhere(
    (v) => v.name == key,
    orElse: () => InvoicePrintTemplate.brandColor,
  );
}

/// اندازهٔ صفحهٔ خروجی PDF فاکتور و پیش‌فاکتور.
enum PdfPageSize {
  a4('A4', 'استاندارد چاپ اداری'),
  a5('A5', 'جمع‌وجور؛ مناسب فاکتور کوتاه'),
  letter('Letter', 'استاندارد آمریکایی');

  const PdfPageSize(this.label, this.description);
  final String label;
  final String description;

  static PdfPageSize fromKey(String? key) =>
      values.firstWhere((v) => v.name == key, orElse: () => PdfPageSize.a4);
}

/// جهت صفحهٔ PDF.
enum PdfOrientation {
  portrait('عمودی'),
  landscape('افقی');

  const PdfOrientation(this.label);
  final String label;

  static PdfOrientation fromKey(String? key) => values.firstWhere(
    (v) => v.name == key,
    orElse: () => PdfOrientation.portrait,
  );
}

/// رنگ تأکید قالب PDF؛ در قالب سیاه‌وسفید کم‌مصرف نادیده گرفته می‌شود.
enum PdfAccent {
  lime('لایم دیتادیت', 0xFFBFE35C),
  emerald('زمردی', 0xFF1F9D74),
  amber('کهربایی', 0xFFE8A33D),
  violet('بنفش', 0xFF8076DB),
  graphite('گرافیتی', 0xFF4B5563);

  const PdfAccent(this.label, this.colorValue);
  final String label;
  final int colorValue;

  static PdfAccent fromKey(String? key) =>
      values.firstWhere((v) => v.name == key, orElse: () => PdfAccent.lime);
}

/// متن پیش‌فرض پیام یادآوری سررسید؛ جای‌نگهدارها هنگام نمایش پر می‌شوند.
const String defaultReminderMessage =
    'مشتری گرامی {مشتری}، سررسید فاکتور {شماره} به مبلغ {مبلغ} '
    'در تاریخ {سررسید} است. لطفاً نسبت به تسویه اقدام فرمایید.';

class InvoiceSettings {
  const InvoiceSettings({
    // چاپ
    this.showSellerSignature = true,
    this.showStamp = true,
    this.showTaxBreakdown = true,
    this.showPaymentDetails = true,
    this.showItemBarcode = false,
    this.showCustomerBalance = true,
    this.showSettlementDate = true,
    this.showUnitCalculation = true,
    this.showDiscount = false,
    // تسویه
    this.settlementMethod = SettlementMethod.byDays,
    this.defaultSettlementDays = 0,
    this.reminderMessage = defaultReminderMessage,
    // قالب
    this.defaultRoundingUnit = 0,
    this.printTemplate = InvoicePrintTemplate.brandColor,
    // مالی
    this.defaultTaxPercent = 0,
    this.enableRowDiscount = true,
    this.enableRowTax = true,
    // سفارشی
    this.headerTitle = '',
    this.footerTitle = '',
    this.paymentInfoLine1 = '',
    this.paymentInfoLine2 = '',
    this.sellerAddress = '',
    // خروجی PDF
    this.pdfPageSize = PdfPageSize.a4,
    this.pdfOrientation = PdfOrientation.portrait,
    this.pdfMarginMm = 12,
    this.pdfFontScale = 1,
    this.pdfAccent = PdfAccent.lime,
    this.pdfShowPageNumber = true,
    this.pdfWatermarkText = '',
    this.pdfWatermarkOpacity = 0.08,
  });

  // چاپ: روی فاکتور چاپ شود؟
  final bool showSellerSignature;
  final bool showStamp;
  final bool showTaxBreakdown;
  final bool showPaymentDetails;
  final bool showItemBarcode;
  final bool showCustomerBalance;
  final bool showSettlementDate;

  /// ستون محاسبهٔ واحد (تعداد × قیمت واحد) در هر ردیف.
  final bool showUnitCalculation;

  /// ستون و سطرهای تخفیف.
  final bool showDiscount;

  // تسویه
  final SettlementMethod settlementMethod;
  final int defaultSettlementDays;
  final String reminderMessage;

  // قالب
  /// واحد رند پیش‌فرض فاکتور جدید (۰ = بدون رند).
  final num defaultRoundingUnit;
  final InvoicePrintTemplate printTemplate;

  // مالی
  final num defaultTaxPercent;

  /// فیلد «تخفیف ردیف» در فرم فاکتور فعال باشد؟
  final bool enableRowDiscount;

  /// فیلد «مالیات ردیف» در فرم فاکتور فعال باشد؟
  final bool enableRowTax;

  // سفارشی
  final String headerTitle;
  final String footerTitle;
  final String paymentInfoLine1;
  final String paymentInfoLine2;

  /// آدرس فروشنده روی فاکتور؛ خالی یعنی آدرس پروفایل کسب‌وکار.
  final String sellerAddress;

  // خروجی PDF: روی فاکتور و پیش‌فاکتور اعمال می‌شود.
  final PdfPageSize pdfPageSize;
  final PdfOrientation pdfOrientation;

  /// حاشیهٔ صفحه به میلی‌متر (۶ تا ۲۴).
  final num pdfMarginMm;

  /// مقیاس اندازهٔ فونت متن PDF (۰٫۸۵ تا ۱٫۲).
  final num pdfFontScale;
  final PdfAccent pdfAccent;
  final bool pdfShowPageNumber;

  /// واترمارک اختیاری وسط صفحه؛ خالی یعنی بدون واترمارک.
  final String pdfWatermarkText;
  final num pdfWatermarkOpacity;

  InvoiceSettings copyWith({
    bool? showSellerSignature,
    bool? showStamp,
    bool? showTaxBreakdown,
    bool? showPaymentDetails,
    bool? showItemBarcode,
    bool? showCustomerBalance,
    bool? showSettlementDate,
    bool? showUnitCalculation,
    bool? showDiscount,
    SettlementMethod? settlementMethod,
    int? defaultSettlementDays,
    String? reminderMessage,
    num? defaultRoundingUnit,
    InvoicePrintTemplate? printTemplate,
    num? defaultTaxPercent,
    bool? enableRowDiscount,
    bool? enableRowTax,
    String? headerTitle,
    String? footerTitle,
    String? paymentInfoLine1,
    String? paymentInfoLine2,
    String? sellerAddress,
    PdfPageSize? pdfPageSize,
    PdfOrientation? pdfOrientation,
    num? pdfMarginMm,
    num? pdfFontScale,
    PdfAccent? pdfAccent,
    bool? pdfShowPageNumber,
    String? pdfWatermarkText,
    num? pdfWatermarkOpacity,
  }) => InvoiceSettings(
    showSellerSignature: showSellerSignature ?? this.showSellerSignature,
    showStamp: showStamp ?? this.showStamp,
    showTaxBreakdown: showTaxBreakdown ?? this.showTaxBreakdown,
    showPaymentDetails: showPaymentDetails ?? this.showPaymentDetails,
    showItemBarcode: showItemBarcode ?? this.showItemBarcode,
    showCustomerBalance: showCustomerBalance ?? this.showCustomerBalance,
    showSettlementDate: showSettlementDate ?? this.showSettlementDate,
    showUnitCalculation: showUnitCalculation ?? this.showUnitCalculation,
    showDiscount: showDiscount ?? this.showDiscount,
    settlementMethod: settlementMethod ?? this.settlementMethod,
    defaultSettlementDays: defaultSettlementDays ?? this.defaultSettlementDays,
    reminderMessage: reminderMessage ?? this.reminderMessage,
    defaultRoundingUnit: defaultRoundingUnit ?? this.defaultRoundingUnit,
    printTemplate: printTemplate ?? this.printTemplate,
    defaultTaxPercent: defaultTaxPercent ?? this.defaultTaxPercent,
    enableRowDiscount: enableRowDiscount ?? this.enableRowDiscount,
    enableRowTax: enableRowTax ?? this.enableRowTax,
    headerTitle: headerTitle ?? this.headerTitle,
    footerTitle: footerTitle ?? this.footerTitle,
    paymentInfoLine1: paymentInfoLine1 ?? this.paymentInfoLine1,
    paymentInfoLine2: paymentInfoLine2 ?? this.paymentInfoLine2,
    sellerAddress: sellerAddress ?? this.sellerAddress,
    pdfPageSize: pdfPageSize ?? this.pdfPageSize,
    pdfOrientation: pdfOrientation ?? this.pdfOrientation,
    pdfMarginMm: (pdfMarginMm ?? this.pdfMarginMm).clamp(6, 24),
    pdfFontScale: (pdfFontScale ?? this.pdfFontScale).clamp(0.85, 1.2),
    pdfAccent: pdfAccent ?? this.pdfAccent,
    pdfShowPageNumber: pdfShowPageNumber ?? this.pdfShowPageNumber,
    pdfWatermarkText: pdfWatermarkText ?? this.pdfWatermarkText,
    pdfWatermarkOpacity: (pdfWatermarkOpacity ?? this.pdfWatermarkOpacity)
        .clamp(0.03, 0.2),
  );

  /// پر کردن جای‌نگهدارهای پیام یادآوری برای یک فاکتور.
  String renderReminder({
    required String customerName,
    required String invoiceNumber,
    required String amountText,
    required String dueDateText,
  }) => reminderMessage
      .replaceAll('{مشتری}', customerName)
      .replaceAll('{شماره}', invoiceNumber)
      .replaceAll('{مبلغ}', amountText)
      .replaceAll('{سررسید}', dueDateText);

  Map<String, dynamic> toJson() => {
    'showSellerSignature': showSellerSignature,
    'showStamp': showStamp,
    'showTaxBreakdown': showTaxBreakdown,
    'showPaymentDetails': showPaymentDetails,
    'showItemBarcode': showItemBarcode,
    'showCustomerBalance': showCustomerBalance,
    'showSettlementDate': showSettlementDate,
    'showUnitCalculation': showUnitCalculation,
    'showDiscount': showDiscount,
    'settlementMethod': settlementMethod.name,
    'defaultSettlementDays': defaultSettlementDays,
    'reminderMessage': reminderMessage,
    'defaultRoundingUnit': defaultRoundingUnit,
    'printTemplate': printTemplate.name,
    'defaultTaxPercent': defaultTaxPercent,
    'defaultsVersion': 2,
    'enableRowDiscount': enableRowDiscount,
    'enableRowTax': enableRowTax,
    'headerTitle': headerTitle,
    'footerTitle': footerTitle,
    'paymentInfoLine1': paymentInfoLine1,
    'paymentInfoLine2': paymentInfoLine2,
    'sellerAddress': sellerAddress,
    'pdfPageSize': pdfPageSize.name,
    'pdfOrientation': pdfOrientation.name,
    'pdfMarginMm': pdfMarginMm,
    'pdfFontScale': pdfFontScale,
    'pdfAccent': pdfAccent.name,
    'pdfShowPageNumber': pdfShowPageNumber,
    'pdfWatermarkText': pdfWatermarkText,
    'pdfWatermarkOpacity': pdfWatermarkOpacity,
  };

  factory InvoiceSettings.fromJson(Map<String, dynamic> j) {
    const d = InvoiceSettings();
    bool b(String k, bool fallback) => j[k] is bool ? j[k] as bool : fallback;
    return InvoiceSettings(
      showSellerSignature: b('showSellerSignature', d.showSellerSignature),
      showStamp: b('showStamp', d.showStamp),
      showTaxBreakdown: b('showTaxBreakdown', d.showTaxBreakdown),
      showPaymentDetails: b('showPaymentDetails', d.showPaymentDetails),
      showItemBarcode: b('showItemBarcode', d.showItemBarcode),
      showCustomerBalance: b('showCustomerBalance', d.showCustomerBalance),
      showSettlementDate: b('showSettlementDate', d.showSettlementDate),
      showUnitCalculation: b('showUnitCalculation', d.showUnitCalculation),
      showDiscount: b('showDiscount', d.showDiscount),
      settlementMethod: SettlementMethod.fromKey(_str(j['settlementMethod'])),
      defaultSettlementDays:
          (j['defaultSettlementDays'] is num
              ? (j['defaultSettlementDays'] as num).toInt()
              : null) ??
          d.defaultSettlementDays,
      reminderMessage: _str(j['reminderMessage']) ?? d.reminderMessage,
      defaultRoundingUnit: j['defaultRoundingUnit'] is num
          ? j['defaultRoundingUnit'] as num
          : d.defaultRoundingUnit,
      printTemplate: InvoicePrintTemplate.fromKey(_str(j['printTemplate'])),
      // مهاجرت یک‌باره: پیش‌فرض قدیمی مالیات ۱۰٪ بود؛ در تنظیمات ذخیره‌شدهٔ
      // قبل از defaultsVersion=2 به صفر تبدیل می‌شود تا فاکتور جدید بدون
      // مالیات شروع شود. انتخاب آگاهانهٔ ۱۰٪ بعد از این نسخه حفظ می‌شود.
      defaultTaxPercent: () {
        final stored = j['defaultTaxPercent'] is num
            ? j['defaultTaxPercent'] as num
            : d.defaultTaxPercent;
        final defaultsVersion = j['defaultsVersion'] is num
            ? (j['defaultsVersion'] as num).toInt()
            : 1;
        return defaultsVersion < 2 && stored == 10 ? 0 : stored;
      }(),
      enableRowDiscount: b('enableRowDiscount', d.enableRowDiscount),
      enableRowTax: b('enableRowTax', d.enableRowTax),
      headerTitle: _str(j['headerTitle']) ?? '',
      footerTitle: _str(j['footerTitle']) ?? '',
      paymentInfoLine1: _str(j['paymentInfoLine1']) ?? '',
      paymentInfoLine2: _str(j['paymentInfoLine2']) ?? '',
      sellerAddress: _str(j['sellerAddress']) ?? '',
      pdfPageSize: PdfPageSize.fromKey(_str(j['pdfPageSize'])),
      pdfOrientation: PdfOrientation.fromKey(_str(j['pdfOrientation'])),
      pdfMarginMm: ((j['pdfMarginMm'] as num?) ?? d.pdfMarginMm).clamp(6, 24),
      pdfFontScale: ((j['pdfFontScale'] as num?) ?? d.pdfFontScale).clamp(
        0.85,
        1.2,
      ),
      pdfAccent: PdfAccent.fromKey(_str(j['pdfAccent'])),
      pdfShowPageNumber: b('pdfShowPageNumber', d.pdfShowPageNumber),
      pdfWatermarkText: _str(j['pdfWatermarkText']) ?? '',
      pdfWatermarkOpacity:
          ((j['pdfWatermarkOpacity'] as num?) ?? d.pdfWatermarkOpacity).clamp(
            0.03,
            0.2,
          ),
    );
  }
}

// ---------------------------------------------------------------- تگ رنگی
/// برچسب‌های سفارشی تگ‌ها؛ کلید = نام enum، مقدار خالی/نبودن = برچسب
/// پیش‌فرض. رنگ تگ‌ها ثابت است و اینجا ذخیره نمی‌شود.
class TagLabelSettings {
  const TagLabelSettings({
    this.invoice = const {},
    this.customer = const {},
    this.followUp = const {},
  });

  final Map<String, String> invoice;
  final Map<String, String> customer;
  final Map<String, String> followUp;

  static Map<String, String> _clean(Map<String, String> source) => {
    for (final e in source.entries)
      if (e.value.trim().isNotEmpty) e.key: e.value.trim(),
  };

  TagLabelSettings copyWith({
    Map<String, String>? invoice,
    Map<String, String>? customer,
    Map<String, String>? followUp,
  }) => TagLabelSettings(
    invoice: _clean(invoice ?? this.invoice),
    customer: _clean(customer ?? this.customer),
    followUp: _clean(followUp ?? this.followUp),
  );

  String invoiceTagLabel(InvoiceTag tag) =>
      invoice[tag.name]?.trim().isNotEmpty == true
      ? invoice[tag.name]!.trim()
      : tag.label;

  String customerTagLabel(CustomerTag tag) =>
      customer[tag.name]?.trim().isNotEmpty == true
      ? customer[tag.name]!.trim()
      : tag.label;

  String followUpTagLabel(FollowUpTag tag) =>
      followUp[tag.name]?.trim().isNotEmpty == true
      ? followUp[tag.name]!.trim()
      : tag.label;

  Map<String, dynamic> toJson() => {
    'invoice': invoice,
    'customer': customer,
    'followUp': followUp,
  };

  factory TagLabelSettings.fromJson(Map<String, dynamic> j) {
    Map<String, String> read(String key) {
      final raw = j[key];
      if (raw is! Map) return const {};
      return _clean({
        for (final e in raw.entries) '${e.key}': '${e.value ?? ''}',
      });
    }

    return TagLabelSettings(
      invoice: read('invoice'),
      customer: read('customer'),
      followUp: read('followUp'),
    );
  }
}

// ---------------------------------------------------------------- پیشخوان
/// سرعت چرخش قاب مکعبی ساعت پیشخوان.
enum CubeClockSpeed {
  slow('آرام', 18),
  normal('معمولی', 12),
  fast('سریع', 8);

  const CubeClockSpeed(this.label, this.secondsPerTurn);
  final String label;
  final int secondsPerTurn;
  static CubeClockSpeed fromKey(String? key) => values.firstWhere(
    (v) => v.name == key,
    orElse: () => CubeClockSpeed.normal,
  );
}

/// فاصلهٔ به‌روزرسانی خودکار قیمت طلا و دلار؛ صفر یعنی فقط دستی.
enum MarketRefreshInterval {
  manual('فقط دستی', 0),
  minutes5('هر ۵ دقیقه', 5),
  minutes15('هر ۱۵ دقیقه', 15),
  minutes30('هر ۳۰ دقیقه', 30),
  minutes60('هر ۱ ساعت', 60);

  const MarketRefreshInterval(this.label, this.minutes);
  final String label;
  final int minutes;
  static MarketRefreshInterval fromKey(String? key) => values.firstWhere(
    (v) => v.name == key,
    orElse: () => MarketRefreshInterval.minutes15,
  );
}

class DashboardSettings {
  const DashboardSettings({
    this.showGoldPrice = true,
    this.showDollarPrice = true,
    this.showSilverPrice = true,
    this.showEuroPrice = true,
    this.cubeClockEnabled = true,
    this.cubeClockSpeed = CubeClockSpeed.normal,
    this.marketRefresh = MarketRefreshInterval.minutes15,
  });
  final bool showGoldPrice;
  final bool showDollarPrice;
  final bool showSilverPrice;
  final bool showEuroPrice;
  final bool cubeClockEnabled;
  final CubeClockSpeed cubeClockSpeed;
  final MarketRefreshInterval marketRefresh;
  bool get showMarketPrices =>
      showGoldPrice || showDollarPrice || showSilverPrice || showEuroPrice;
  DashboardSettings copyWith({
    bool? showGoldPrice,
    bool? showDollarPrice,
    bool? showSilverPrice,
    bool? showEuroPrice,
    bool? cubeClockEnabled,
    CubeClockSpeed? cubeClockSpeed,
    MarketRefreshInterval? marketRefresh,
  }) => DashboardSettings(
    showGoldPrice: showGoldPrice ?? this.showGoldPrice,
    showDollarPrice: showDollarPrice ?? this.showDollarPrice,
    showSilverPrice: showSilverPrice ?? this.showSilverPrice,
    showEuroPrice: showEuroPrice ?? this.showEuroPrice,
    cubeClockEnabled: cubeClockEnabled ?? this.cubeClockEnabled,
    cubeClockSpeed: cubeClockSpeed ?? this.cubeClockSpeed,
    marketRefresh: marketRefresh ?? this.marketRefresh,
  );
  Map<String, dynamic> toJson() => {
    'showGoldPrice': showGoldPrice,
    'showDollarPrice': showDollarPrice,
    'showSilverPrice': showSilverPrice,
    'showEuroPrice': showEuroPrice,
    'cubeClockEnabled': cubeClockEnabled,
    'cubeClockSpeed': cubeClockSpeed.name,
    'marketRefresh': marketRefresh.name,
  };
  factory DashboardSettings.fromJson(Map<String, dynamic> j) =>
      DashboardSettings(
        showGoldPrice: j['showGoldPrice'] is bool
            ? j['showGoldPrice'] as bool
            : true,
        showDollarPrice: j['showDollarPrice'] is bool
            ? j['showDollarPrice'] as bool
            : true,
        showSilverPrice: j['showSilverPrice'] is bool
            ? j['showSilverPrice'] as bool
            : true,
        showEuroPrice: j['showEuroPrice'] is bool
            ? j['showEuroPrice'] as bool
            : true,
        cubeClockEnabled: j['cubeClockEnabled'] is bool
            ? j['cubeClockEnabled'] as bool
            : true,
        cubeClockSpeed: CubeClockSpeed.fromKey(_str(j['cubeClockSpeed'])),
        marketRefresh: MarketRefreshInterval.fromKey(_str(j['marketRefresh'])),
      );
}

// ---------------------------------------------------------------- مجموع
/// همهٔ تنظیمات مرحلهٔ ۶ در یک مدل ماندگار.
class AppSettings {
  const AppSettings({
    this.general = const GeneralSettings(),
    this.invoice = const InvoiceSettings(),
    this.tags = const TagLabelSettings(),
    this.dashboard = const DashboardSettings(),
  });

  final GeneralSettings general;
  final InvoiceSettings invoice;
  final TagLabelSettings tags;
  final DashboardSettings dashboard;

  AppSettings copyWith({
    GeneralSettings? general,
    InvoiceSettings? invoice,
    TagLabelSettings? tags,
    DashboardSettings? dashboard,
  }) => AppSettings(
    general: general ?? this.general,
    invoice: invoice ?? this.invoice,
    tags: tags ?? this.tags,
    dashboard: dashboard ?? this.dashboard,
  );

  String invoiceTagLabel(InvoiceTag tag) => tags.invoiceTagLabel(tag);
  String customerTagLabel(CustomerTag tag) => tags.customerTagLabel(tag);
  String followUpTagLabel(FollowUpTag tag) => tags.followUpTagLabel(tag);

  Map<String, dynamic> toJson() => {
    'general': general.toJson(),
    'invoice': invoice.toJson(),
    'tags': tags.toJson(),
    'dashboard': dashboard.toJson(),
  };

  factory AppSettings.fromJson(Map<String, dynamic> j) {
    Map<String, dynamic> sub(String key) => j[key] is Map
        ? Map<String, dynamic>.from(j[key] as Map)
        : const <String, dynamic>{};
    return AppSettings(
      general: GeneralSettings.fromJson(sub('general')),
      invoice: InvoiceSettings.fromJson(sub('invoice')),
      tags: TagLabelSettings.fromJson(sub('tags')),
      dashboard: DashboardSettings.fromJson(sub('dashboard')),
    );
  }
}
