/// مدل‌های ماژول کسب‌وکار: فاکتور، حضور، درخواست‌ها، اشتراک و هوش مصنوعی.
/// همه داده‌ها واقعی و واردشده توسط کاربرند؛ هیچ داده نمونه‌ای وجود ندارد.
library;

import '../../core/utils/jalali.dart';

// ---------------------------------------------------------------- اشتراک
enum SubscriptionPlan {
  basic('پایه', 0, [
    'فاکتور و سربرگ اختصاصی',
    'حضور و غیاب با QR',
    'شیفت و درخواست مرخصی',
    'حداکثر ۵ پرسنل',
  ]),
  pro('حرفه‌ای', 490000, [
    'همه امکانات پایه',
    'دستیار هوش مصنوعی',
    'گزارش‌های پیشرفته و خروجی CSV',
    'حقوق و پورسانت خودکار',
    'پرسنل نامحدود',
  ]),
  enterprise('سازمانی', 1490000, [
    'همه امکانات حرفه‌ای',
    'چند شعبه و چند کسب‌وکار',
    'دسترسی نقش‌محور پیشرفته',
    'پشتیبانی اولویت‌دار',
  ]);

  const SubscriptionPlan(this.label, this.monthlyPrice, this.features);
  final String label;
  final int monthlyPrice;
  final List<String> features;

  bool get aiAllowed => this != SubscriptionPlan.basic;
  bool get reportsAllowed => this != SubscriptionPlan.basic;

  static SubscriptionPlan fromKey(String? key) => values.firstWhere(
    (p) => p.name == key,
    orElse: () => SubscriptionPlan.basic,
  );
}

/// دستگاه متصل به لایسنس سالانه (حداکثر دو دستگاه).
class LicenseDevice {
  const LicenseDevice({
    required this.id,
    required this.name,
    required this.platform,
    required this.connectedAt,
    this.isCurrent = false,
  });
  final String id;
  final String name;
  final String platform;
  final DateTime connectedAt;
  final bool isCurrent;
  LicenseDevice copyWith({bool? isCurrent}) => LicenseDevice(
    id: id,
    name: name,
    platform: platform,
    connectedAt: connectedAt,
    isCurrent: isCurrent ?? this.isCurrent,
  );
  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'platform': platform,
    'connectedAt': connectedAt.toIso8601String(),
    'isCurrent': isCurrent,
  };
  static LicenseDevice fromJson(Map<String, dynamic> j) => LicenseDevice(
    id: j['id']?.toString() ?? '',
    name: j['name']?.toString() ?? 'دستگاه',
    platform: j['platform']?.toString() ?? '',
    connectedAt:
        DateTime.tryParse(j['connectedAt']?.toString() ?? '') ?? DateTime.now(),
    isCurrent: j['isCurrent'] == true,
  );
}

/// تنها طرح فروش: یک لایسنس سالانه، همه امکانات، حداکثر دو دستگاه.
class AnnualLicense {
  const AnnualLicense({
    this.keyMasked = '',
    this.activatedAt,
    this.expiresAt,
    this.annualPrice = 4900000,
    this.devices = const [],
    this.lastValidatedAt,
  });
  static const int maxDevices = 2;
  static const int durationDays = 365;
  static const int offlineGraceDays = 7;
  static const int renewalReminderDays = 30;
  final String keyMasked;
  final DateTime? activatedAt;
  final DateTime? expiresAt;
  final int annualPrice;
  final List<LicenseDevice> devices;
  final DateTime? lastValidatedAt;
  bool get isActive => expiresAt != null && expiresAt!.isAfter(DateTime.now());
  bool get isExpired => expiresAt != null && !isActive;
  int get daysLeft {
    if (expiresAt == null) return 0;
    final d = expiresAt!.difference(DateTime.now()).inDays;
    return d < 0 ? 0 : d;
  }

  int get daysUsed {
    if (activatedAt == null) return 0;
    final d = DateTime.now().difference(activatedAt!).inDays;
    return d < 0 ? 0 : (d > durationDays ? durationDays : d);
  }

  double get yearProgress => (daysUsed / durationDays).clamp(0, 1).toDouble();
  bool get renewalDue => isActive && daysLeft <= renewalReminderDays;
  bool get inOfflineGrace =>
      isActive &&
      lastValidatedAt != null &&
      DateTime.now().difference(lastValidatedAt!) <=
          const Duration(days: offlineGraceDays);
  AnnualLicense copyWith({
    String? keyMasked,
    DateTime? activatedAt,
    DateTime? expiresAt,
    int? annualPrice,
    List<LicenseDevice>? devices,
    DateTime? lastValidatedAt,
  }) => AnnualLicense(
    keyMasked: keyMasked ?? this.keyMasked,
    activatedAt: activatedAt ?? this.activatedAt,
    expiresAt: expiresAt ?? this.expiresAt,
    annualPrice: annualPrice ?? this.annualPrice,
    devices: devices ?? this.devices,
    lastValidatedAt: lastValidatedAt ?? this.lastValidatedAt,
  );
  Map<String, dynamic> toJson() => {
    'keyMasked': keyMasked,
    'activatedAt': activatedAt?.toIso8601String(),
    'expiresAt': expiresAt?.toIso8601String(),
    'annualPrice': annualPrice,
    'devices': devices.map((e) => e.toJson()).toList(),
    'lastValidatedAt': lastValidatedAt?.toIso8601String(),
  };
  static AnnualLicense fromJson(Map<String, dynamic> j) => AnnualLicense(
    keyMasked: j['keyMasked']?.toString() ?? '',
    activatedAt: DateTime.tryParse(j['activatedAt']?.toString() ?? ''),
    expiresAt: DateTime.tryParse(j['expiresAt']?.toString() ?? ''),
    annualPrice: (j['annualPrice'] as num?)?.toInt() ?? 4900000,
    devices: ((j['devices'] as List?) ?? const [])
        .map((e) => LicenseDevice.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList(),
    lastValidatedAt: DateTime.tryParse(j['lastValidatedAt']?.toString() ?? ''),
  );
}

// ---------------------------------------------------------------- سربرگ
enum LetterheadTemplate {
  clean('رسمی ساده', 'سفید مینیمال با باکس فروشنده/خریدار و جدول روشن'),
  formalQr(
    'رسمی با QR',
    'سربرگ مرکزی و خط نارنجی، جدول کامل، QR فاکتور و پرداخت',
  ),
  general('عمومی', 'سیاه‌وسفید ساده با پرداخت‌ها، جمع‌ها و امضا'),
  colorful('رنگی', 'سربرگ و جدول سبزآبی با پرداخت‌ها، جمع‌ها و امضا'),
  minimal('مینیمال مشکی/لایم', 'سربرگ تیره مینیمال با خط تأکید لایم'),
  classic('کلاسیک رسمی', 'قالب رسمی با حاشیه دوبل و جدول سنتی'),
  modernGlass('مدرن شیشه‌ای', 'گرادیان تیره و کارت‌های شیشه‌ای گرد'),
  compact('فشرده', 'چیدمان جمع‌وجور برای فاکتورهای کوتاه');

  const LetterheadTemplate(this.label, this.description);
  final String label;
  final String description;

  static LetterheadTemplate fromKey(String? key) => values.firstWhere(
    (t) => t.name == key,
    orElse: () => LetterheadTemplate.clean,
  );
}

// ---------------------------------------------------------------- پروفایل کسب‌وکار
class BusinessProfile {
  const BusinessProfile({
    this.name = '',
    this.address = '',
    this.phone = '',
    this.economicCode = '',
    this.nationalId = '',
    this.bankName = '',
    this.iban = '',
    this.logoDataUrl,
    this.stampDataUrl,
    this.signatureDataUrl,
    this.defaultLetterhead = LetterheadTemplate.clean,
  });

  final String name, address, phone, economicCode, nationalId, bankName, iban;

  /// تصاویر به‌صورت data URL (base64) یا لینک http ذخیره می‌شوند.
  final String? logoDataUrl, stampDataUrl, signatureDataUrl;
  final LetterheadTemplate defaultLetterhead;

  bool get isEmpty => name.trim().isEmpty;

  BusinessProfile copyWith({
    String? name,
    String? address,
    String? phone,
    String? economicCode,
    String? nationalId,
    String? bankName,
    String? iban,
    String? logoDataUrl,
    String? stampDataUrl,
    String? signatureDataUrl,
    LetterheadTemplate? defaultLetterhead,
    bool clearLogo = false,
    bool clearStamp = false,
    bool clearSignature = false,
  }) => BusinessProfile(
    name: name ?? this.name,
    address: address ?? this.address,
    phone: phone ?? this.phone,
    economicCode: economicCode ?? this.economicCode,
    nationalId: nationalId ?? this.nationalId,
    bankName: bankName ?? this.bankName,
    iban: iban ?? this.iban,
    logoDataUrl: clearLogo ? null : (logoDataUrl ?? this.logoDataUrl),
    stampDataUrl: clearStamp ? null : (stampDataUrl ?? this.stampDataUrl),
    signatureDataUrl: clearSignature
        ? null
        : (signatureDataUrl ?? this.signatureDataUrl),
    defaultLetterhead: defaultLetterhead ?? this.defaultLetterhead,
  );

  Map<String, dynamic> toJson() => {
    'name': name,
    'address': address,
    'phone': phone,
    'economicCode': economicCode,
    'nationalId': nationalId,
    'bankName': bankName,
    'iban': iban,
    'logo': logoDataUrl,
    'stamp': stampDataUrl,
    'signature': signatureDataUrl,
    'letterhead': defaultLetterhead.name,
  };

  factory BusinessProfile.fromJson(Map<String, dynamic> j) => BusinessProfile(
    name: j['name'] as String? ?? '',
    address: j['address'] as String? ?? '',
    phone: j['phone'] as String? ?? '',
    economicCode: j['economicCode'] as String? ?? '',
    nationalId: j['nationalId'] as String? ?? '',
    bankName: j['bankName'] as String? ?? '',
    iban: j['iban'] as String? ?? '',
    logoDataUrl: j['logo'] as String?,
    stampDataUrl: j['stamp'] as String?,
    signatureDataUrl: j['signature'] as String?,
    defaultLetterhead: LetterheadTemplate.fromKey(j['letterhead'] as String?),
  );
}

// ---------------------------------------------------------------- فاکتور
enum InvoiceStatus {
  draft('پیش‌نویس'),
  unpaid('پرداخت‌نشده'),
  partial('پرداخت جزئی'),
  paid('پرداخت‌شده');

  const InvoiceStatus(this.label);
  final String label;

  static InvoiceStatus fromKey(String? key) => values.firstWhere(
    (s) => s.name == key,
    orElse: () => InvoiceStatus.unpaid,
  );
}

class InvoiceItem {
  const InvoiceItem({
    required this.id,
    required this.name,
    this.qty = 1,
    this.unit = 'عدد',
    this.unitPrice = 0,
    this.discountPercent = 0,
    this.taxPercent = 0,
    this.inventoryItemId,
  });

  final String id, name, unit;
  final double qty;
  final num unitPrice, discountPercent, taxPercent;
  final String? inventoryItemId;

  num get gross => qty * unitPrice;
  num get discountAmount => gross * discountPercent / 100;
  num get taxable => gross - discountAmount;
  num get taxAmount => taxable * taxPercent / 100;
  num get total => taxable + taxAmount;

  InvoiceItem copyWith({
    String? name,
    double? qty,
    String? unit,
    num? unitPrice,
    num? discountPercent,
    num? taxPercent,
    String? inventoryItemId,
    bool clearInventoryItem = false,
  }) => InvoiceItem(
    id: id,
    name: name ?? this.name,
    qty: qty ?? this.qty,
    unit: unit ?? this.unit,
    unitPrice: unitPrice ?? this.unitPrice,
    discountPercent: discountPercent ?? this.discountPercent,
    taxPercent: taxPercent ?? this.taxPercent,
    inventoryItemId: clearInventoryItem
        ? null
        : (inventoryItemId ?? this.inventoryItemId),
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'qty': qty,
    'unit': unit,
    'unitPrice': unitPrice,
    'discountPercent': discountPercent,
    'taxPercent': taxPercent,
    'inventoryItemId': inventoryItemId,
  };

  factory InvoiceItem.fromJson(Map<String, dynamic> j) => InvoiceItem(
    id: j['id'] as String? ?? '',
    name: j['name'] as String? ?? '',
    qty: (j['qty'] as num?)?.toDouble() ?? 1,
    unit: j['unit'] as String? ?? 'عدد',
    unitPrice: j['unitPrice'] as num? ?? 0,
    discountPercent: j['discountPercent'] as num? ?? 0,
    taxPercent: j['taxPercent'] as num? ?? 0,
    inventoryItemId: j['inventoryItemId'] as String?,
  );
}

class InvoicePayment {
  const InvoicePayment({
    required this.id,
    required this.amount,
    required this.date,
    this.method = 'کارت‌به‌کارت',
    this.note = '',
  });

  final String id, method, note;
  final num amount;
  final DateTime date;

  Map<String, dynamic> toJson() => {
    'id': id,
    'amount': amount,
    'date': date.toIso8601String(),
    'method': method,
    'note': note,
  };

  factory InvoicePayment.fromJson(Map<String, dynamic> j) => InvoicePayment(
    id: j['id'] as String? ?? '',
    amount: j['amount'] as num? ?? 0,
    date: DateTime.tryParse(j['date'] as String? ?? '') ?? DateTime.now(),
    method: j['method'] as String? ?? 'کارت‌به‌کارت',
    note: j['note'] as String? ?? '',
  );
}

/// تگ رنگی فاکتور (مرحلهٔ ۲)؛ رنگ ثابت، برچسب فارسی.
enum InvoiceTag {
  none('بدون برچسب', 0xFF9E9E9E),
  urgent('فوری', 0xFFE05252),
  awaitingPayment('منتظر پرداخت', 0xFFE8A13A),
  followUp('پیگیری', 0xFF3A7BD5),
  settled('تسویه‌شده', 0xFF2E9E7B),
  proforma('پیش‌فاکتور', 0xFF8E6BC8),
  wholesale('عمده', 0xFF546E9E),
  internal('داخلی', 0xFF7A7A72);

  const InvoiceTag(this.label, this.colorValue);
  final String label;
  final int colorValue;

  static InvoiceTag fromKey(String? key) =>
      values.firstWhere((t) => t.name == key, orElse: () => InvoiceTag.none);
}

class Invoice {
  Invoice({
    required this.id,
    required this.number,
    required this.customerName,
    this.customerPhone = '',
    this.customerAddress = '',
    this.customerNationalId = '',
    required this.customerId,
    this.projectId,
    this.staffId,
    this.staffName = '',
    this.items = const [],
    this.totalDiscount = 0,
    this.shippingCost = 0,
    this.notes = '',
    this.paymentTerms = '',
    this.status = InvoiceStatus.unpaid,
    DateTime? issuedAt,
    this.dueAt,
    this.letterhead = LetterheadTemplate.clean,
    this.payments = const [],
    this.title = '',
    this.tag = InvoiceTag.none,
    this.taxPercent = 0,
    this.roundingUnit = 0,
    this.totalDiscountPercent = 0,
    this.isCashSale = false,
    this.settlementDays,
    DateTime? createdAt,
  }) : issuedAt = issuedAt ?? DateTime.now(),
       createdAt = createdAt ?? DateTime.now();

  final String id, number, customerName, customerPhone, customerAddress;
  final String customerNationalId, staffName, notes, paymentTerms;
  final String? staffId;
  final String customerId;
  final String? projectId;
  final List<InvoiceItem> items;
  final List<InvoicePayment> payments;
  final num totalDiscount, shippingCost;
  final InvoiceStatus status;
  final DateTime issuedAt, createdAt;
  final DateTime? dueAt;
  final LetterheadTemplate letterhead;

  /// عنوان فاکتور (مثلاً «فروش»)، تگ رنگی، مالیات کل٪، واحد رند شدن
  /// (۰ = بدون رند)، تخفیف کل درصدی (در کنار مبلغ تومانی totalDiscount)،
  /// فروش نقدی بدون مشتری ثبت‌شده و مدت تسویه به روز.
  final String title;
  final InvoiceTag tag;
  final num taxPercent, roundingUnit, totalDiscountPercent;
  final bool isCashSale;
  final int? settlementDays;

  String get displayTitle =>
      title.trim().isEmpty ? 'فاکتور فروش' : title.trim();

  num get subtotal => items.fold<num>(0, (s, i) => s + i.gross);
  num get itemsDiscount => items.fold<num>(0, (s, i) => s + i.discountAmount);
  num get itemsTax => items.fold<num>(0, (s, i) => s + i.taxAmount);

  /// مالیات کل روی مبلغ پس از تخفیف‌ها.
  num get invoiceTax {
    final base = subtotal - itemsDiscount - totalDiscount;
    return (base < 0 ? 0 : base) * taxPercent / 100;
  }

  num get rawTotal {
    final t =
        subtotal -
        itemsDiscount -
        totalDiscount +
        itemsTax +
        invoiceTax +
        shippingCost;
    return t < 0 ? 0 : t;
  }

  num get grandTotal {
    final t = rawTotal;
    if (roundingUnit <= 0) return t;
    return (t / roundingUnit).round() * roundingUnit;
  }

  /// اختلاف ناشی از رند شدن (مثبت/منفی).
  num get roundingAmount => grandTotal - rawTotal;

  num get paymentsSum => payments.fold<num>(0, (s, p) => s + p.amount);

  /// مبلغ پرداخت‌شده؛ اگر وضعیت «پرداخت‌شده» است و پرداختی ثبت نشده، کل مبلغ.
  num get paidAmount => payments.isEmpty && status == InvoiceStatus.paid
      ? grandTotal
      : paymentsSum;

  num get remaining {
    final r = grandTotal - paidAmount;
    return r < 0 ? 0 : r;
  }

  bool get isOverdue =>
      dueAt != null &&
      remaining > 0 &&
      status != InvoiceStatus.draft &&
      dueAt!.isBefore(DateTime.now());

  /// وضعیت مؤثر بر اساس پرداخت‌های ثبت‌شده.
  InvoiceStatus get effectiveStatus {
    if (status == InvoiceStatus.draft) return InvoiceStatus.draft;
    if (grandTotal > 0 && paidAmount >= grandTotal) return InvoiceStatus.paid;
    if (paidAmount > 0) return InvoiceStatus.partial;
    return InvoiceStatus.unpaid;
  }

  String get qrData =>
      'فاکتور $number | $customerName | مبلغ ${grandTotal.round()} تومان | مانده ${remaining.round()} تومان';

  Invoice copyWith({
    String? number,
    String? customerName,
    String? customerPhone,
    String? customerAddress,
    String? customerNationalId,
    String? staffId,
    bool clearStaff = false,
    String? staffName,
    String? customerId,
    bool clearCustomer = false,
    String? projectId,
    bool clearProject = false,
    List<InvoiceItem>? items,
    num? totalDiscount,
    num? shippingCost,
    String? notes,
    String? paymentTerms,
    InvoiceStatus? status,
    DateTime? issuedAt,
    DateTime? dueAt,
    bool clearDue = false,
    LetterheadTemplate? letterhead,
    List<InvoicePayment>? payments,
    String? title,
    InvoiceTag? tag,
    num? taxPercent,
    num? roundingUnit,
    num? totalDiscountPercent,
    bool? isCashSale,
    int? settlementDays,
    bool clearSettlementDays = false,
  }) => Invoice(
    id: id,
    number: number ?? this.number,
    customerName: customerName ?? this.customerName,
    customerPhone: customerPhone ?? this.customerPhone,
    customerAddress: customerAddress ?? this.customerAddress,
    customerNationalId: customerNationalId ?? this.customerNationalId,
    staffId: clearStaff ? null : (staffId ?? this.staffId),
    customerId: clearCustomer ? '' : (customerId ?? this.customerId),
    projectId: clearProject ? null : (projectId ?? this.projectId),
    staffName: staffName ?? this.staffName,
    items: items ?? this.items,
    totalDiscount: totalDiscount ?? this.totalDiscount,
    shippingCost: shippingCost ?? this.shippingCost,
    notes: notes ?? this.notes,
    paymentTerms: paymentTerms ?? this.paymentTerms,
    status: status ?? this.status,
    issuedAt: issuedAt ?? this.issuedAt,
    dueAt: clearDue ? null : (dueAt ?? this.dueAt),
    letterhead: letterhead ?? this.letterhead,
    payments: payments ?? this.payments,
    title: title ?? this.title,
    tag: tag ?? this.tag,
    taxPercent: taxPercent ?? this.taxPercent,
    roundingUnit: roundingUnit ?? this.roundingUnit,
    totalDiscountPercent: totalDiscountPercent ?? this.totalDiscountPercent,
    isCashSale: isCashSale ?? this.isCashSale,
    settlementDays: clearSettlementDays
        ? null
        : (settlementDays ?? this.settlementDays),
    createdAt: createdAt,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'number': number,
    'customerName': customerName,
    'customerPhone': customerPhone,
    'customerAddress': customerAddress,
    'customerNationalId': customerNationalId,
    'staffId': staffId,
    'staffName': staffName,
    'customerId': customerId,
    'projectId': projectId,
    'items': items.map((i) => i.toJson()).toList(),
    'totalDiscount': totalDiscount,
    'shippingCost': shippingCost,
    'notes': notes,
    'paymentTerms': paymentTerms,
    'status': status.name,
    'issuedAt': issuedAt.toIso8601String(),
    'dueAt': dueAt?.toIso8601String(),
    'letterhead': letterhead.name,
    'title': title,
    'tag': tag.name,
    'taxPercent': taxPercent,
    'roundingUnit': roundingUnit,
    'totalDiscountPercent': totalDiscountPercent,
    'isCashSale': isCashSale,
    'settlementDays': settlementDays,
    'payments': payments.map((p) => p.toJson()).toList(),
    'createdAt': createdAt.toIso8601String(),
  };

  factory Invoice.fromJson(Map<String, dynamic> j) => Invoice(
    id: j['id'] as String? ?? '',
    number: j['number'] as String? ?? '',
    customerName: j['customerName'] as String? ?? '',
    customerPhone: j['customerPhone'] as String? ?? '',
    customerAddress: j['customerAddress'] as String? ?? '',
    customerNationalId: j['customerNationalId'] as String? ?? '',
    staffId: j['staffId'] as String?,
    customerId: j['customerId'] as String? ?? '',
    projectId: j['projectId'] as String?,
    staffName: j['staffName'] as String? ?? '',
    items: ((j['items'] as List?) ?? const [])
        .map((e) => InvoiceItem.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList(),
    totalDiscount: j['totalDiscount'] as num? ?? 0,
    shippingCost: j['shippingCost'] as num? ?? 0,
    notes: j['notes'] as String? ?? '',
    paymentTerms: j['paymentTerms'] as String? ?? '',
    status: InvoiceStatus.fromKey(j['status'] as String?),
    issuedAt: DateTime.tryParse(j['issuedAt'] as String? ?? ''),
    dueAt: j['dueAt'] == null ? null : DateTime.tryParse(j['dueAt'] as String),
    letterhead: LetterheadTemplate.fromKey(j['letterhead'] as String?),
    title: j['title'] as String? ?? '',
    tag: InvoiceTag.fromKey(j['tag'] as String?),
    taxPercent: j['taxPercent'] as num? ?? 0,
    roundingUnit: j['roundingUnit'] as num? ?? 0,
    totalDiscountPercent: j['totalDiscountPercent'] as num? ?? 0,
    isCashSale: j['isCashSale'] as bool? ?? false,
    settlementDays: (j['settlementDays'] as num?)?.toInt(),
    payments: ((j['payments'] as List?) ?? const [])
        .map(
          (e) => InvoicePayment.fromJson(Map<String, dynamic>.from(e as Map)),
        )
        .toList(),
    createdAt: DateTime.tryParse(j['createdAt'] as String? ?? ''),
  );
}

// ---------------------------------------------------------------- حضور و غیاب
class AttendanceEntry {
  const AttendanceEntry({
    required this.id,
    required this.employeeId,
    required this.employeeName,
    required this.checkIn,
    this.checkOut,
    this.expectedStartMinutes = 9 * 60,
    this.expectedEndMinutes = 17 * 60,
    this.method = 'دستی',
  });

  final String id, employeeId, employeeName, method;
  final DateTime checkIn;
  final DateTime? checkOut;
  final int expectedStartMinutes, expectedEndMinutes;

  bool get isOpen => checkOut == null;

  int get lateMinutes {
    final start = checkIn.hour * 60 + checkIn.minute;
    final d = start - expectedStartMinutes;
    return d > 0 ? d : 0;
  }

  int get overtimeMinutes {
    final out = checkOut;
    if (out == null) return 0;
    final end = out.hour * 60 + out.minute;
    final d = end - expectedEndMinutes;
    return d > 0 ? d : 0;
  }

  int get earlyLeaveMinutes {
    final out = checkOut;
    if (out == null) return 0;
    final end = out.hour * 60 + out.minute;
    final d = expectedEndMinutes - end;
    return d > 0 ? d : 0;
  }

  int get workedMinutes =>
      checkOut == null ? 0 : checkOut!.difference(checkIn).inMinutes;

  AttendanceEntry copyWith({DateTime? checkOut}) => AttendanceEntry(
    id: id,
    employeeId: employeeId,
    employeeName: employeeName,
    checkIn: checkIn,
    checkOut: checkOut ?? this.checkOut,
    expectedStartMinutes: expectedStartMinutes,
    expectedEndMinutes: expectedEndMinutes,
    method: method,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'employeeId': employeeId,
    'employeeName': employeeName,
    'checkIn': checkIn.toIso8601String(),
    'checkOut': checkOut?.toIso8601String(),
    'expectedStart': expectedStartMinutes,
    'expectedEnd': expectedEndMinutes,
    'method': method,
  };

  factory AttendanceEntry.fromJson(Map<String, dynamic> j) => AttendanceEntry(
    id: j['id'] as String? ?? '',
    employeeId: j['employeeId'] as String? ?? '',
    employeeName: j['employeeName'] as String? ?? '',
    checkIn: DateTime.tryParse(j['checkIn'] as String? ?? '') ?? DateTime.now(),
    checkOut: j['checkOut'] == null
        ? null
        : DateTime.tryParse(j['checkOut'] as String),
    expectedStartMinutes: (j['expectedStart'] as num?)?.toInt() ?? 540,
    expectedEndMinutes: (j['expectedEnd'] as num?)?.toInt() ?? 1020,
    method: j['method'] as String? ?? 'دستی',
  );
}

// ---------------------------------------------------------------- درخواست شیفت/مرخصی
enum RequestKind {
  leave('مرخصی'),
  swap('جابه‌جایی شیفت');

  const RequestKind(this.label);
  final String label;
}

enum LeaveType {
  annual('استحقاقی'),
  sick('استعلاجی'),
  unpaid('بدون حقوق'),
  hourly('ساعتی');

  const LeaveType(this.label);
  final String label;
  static LeaveType fromKey(String? k) =>
      values.firstWhere((t) => t.name == k, orElse: () => LeaveType.annual);
}

enum RequestStatus {
  pending('در انتظار'),
  approved('تأیید شده'),
  rejected('رد شده');

  const RequestStatus(this.label);
  final String label;
}

class ShiftRequest {
  ShiftRequest({
    required this.id,
    required this.employeeId,
    required this.employeeName,
    required this.kind,
    required this.date,
    this.note = '',
    this.swapWithName = '',
    this.swapWithId = '',
    this.leaveType = LeaveType.annual,
    this.endDate,
    this.hours = 0,
    this.status = RequestStatus.pending,
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();

  final String id, employeeId, employeeName, note, swapWithName, swapWithId;
  final LeaveType leaveType;
  final DateTime? endDate;
  final num hours;
  final RequestKind kind;
  final RequestStatus status;
  final DateTime date, createdAt;

  /// روزهای مرخصی (ساعتی: هر ۸ ساعت = یک روز).
  num get leaveDays {
    if (kind != RequestKind.leave) return 0;
    if (leaveType == LeaveType.hourly) return hours / 8;
    final end = endDate ?? date;
    final d =
        DateTime(
          end.year,
          end.month,
          end.day,
        ).difference(DateTime(date.year, date.month, date.day)).inDays +
        1;
    return d < 1 ? 1 : d;
  }

  bool coversDay(DateTime day) {
    final d = DateTime(day.year, day.month, day.day);
    final start = DateTime(date.year, date.month, date.day);
    final endD = endDate ?? date;
    final end = DateTime(endD.year, endD.month, endD.day);
    return !d.isBefore(start) && !d.isAfter(end);
  }

  ShiftRequest copyWith({RequestStatus? status}) => ShiftRequest(
    id: id,
    employeeId: employeeId,
    employeeName: employeeName,
    kind: kind,
    date: date,
    note: note,
    swapWithName: swapWithName,
    swapWithId: swapWithId,
    leaveType: leaveType,
    endDate: endDate,
    hours: hours,
    status: status ?? this.status,
    createdAt: createdAt,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'employeeId': employeeId,
    'employeeName': employeeName,
    'kind': kind.name,
    'date': date.toIso8601String(),
    'note': note,
    'swapWithName': swapWithName,
    'swapWithId': swapWithId,
    'leaveType': leaveType.name,
    'endDate': endDate?.toIso8601String(),
    'hours': hours,
    'status': status.name,
    'createdAt': createdAt.toIso8601String(),
  };

  factory ShiftRequest.fromJson(Map<String, dynamic> j) => ShiftRequest(
    id: j['id'] as String? ?? '',
    employeeId: j['employeeId'] as String? ?? '',
    employeeName: j['employeeName'] as String? ?? '',
    kind: RequestKind.values.firstWhere(
      (k) => k.name == j['kind'],
      orElse: () => RequestKind.leave,
    ),
    date: DateTime.tryParse(j['date'] as String? ?? '') ?? DateTime.now(),
    note: j['note'] as String? ?? '',
    swapWithName: j['swapWithName'] as String? ?? '',
    swapWithId: j['swapWithId'] as String? ?? '',
    leaveType: LeaveType.fromKey(j['leaveType'] as String?),
    endDate: DateTime.tryParse(j['endDate'] as String? ?? ''),
    hours: j['hours'] as num? ?? 0,
    status: RequestStatus.values.firstWhere(
      (s) => s.name == j['status'],
      orElse: () => RequestStatus.pending,
    ),
    createdAt: DateTime.tryParse(j['createdAt'] as String? ?? ''),
  );
}

/// نام مستعار برای خوانایی در بخش مرخصی.
typedef LeaveRequest = ShiftRequest;

// ---------------------------------------------------------------- حقوق
class PayrollAdjustment {
  const PayrollAdjustment({
    required this.employeeId,
    this.baseSalary = 0,
    this.commissionRatePercent = 0,
    this.bonus = 0,
    this.deductions = 0,
    this.overtimeHourlyRate = 0,
    this.lateDeductionHourlyRate = 0,
    this.standardWorkHoursPerDay = 8,
    this.annualLeaveQuotaDays = 26,
    this.serviceCommissionRates = const {},
  });

  final String employeeId;
  final num baseSalary, commissionRatePercent, bonus, deductions;
  final num overtimeHourlyRate, annualLeaveQuotaDays;

  /// نرخ کسر تأخیر به ازای هر ساعت؛ صفر یعنی کسر تأخیر تنظیم نشده است.
  final num lateDeductionHourlyRate;

  /// ساعت کاری استاندارد روزانه برای تبدیل مرخصی ساعتی به مبلغ.
  final num standardWorkHoursPerDay;

  /// نرخ یک روز حقوق (مبنای شفاف فیش: حقوق ماهانه تقسیم بر ۳۰).
  num get dailyRate => baseSalary / 30;

  /// نرخ یک ساعت از حقوق ثابت.
  num get hourlyRate =>
      standardWorkHoursPerDay > 0 ? dailyRate / standardWorkHoursPerDay : 0;
  final Map<String, num> serviceCommissionRates;

  PayrollAdjustment copyWith({
    num? baseSalary,
    num? commissionRatePercent,
    num? bonus,
    num? deductions,
    num? overtimeHourlyRate,
    num? lateDeductionHourlyRate,
    num? standardWorkHoursPerDay,
    num? annualLeaveQuotaDays,
    Map<String, num>? serviceCommissionRates,
  }) => PayrollAdjustment(
    employeeId: employeeId,
    baseSalary: baseSalary ?? this.baseSalary,
    commissionRatePercent: commissionRatePercent ?? this.commissionRatePercent,
    bonus: bonus ?? this.bonus,
    deductions: deductions ?? this.deductions,
    overtimeHourlyRate: overtimeHourlyRate ?? this.overtimeHourlyRate,
    lateDeductionHourlyRate:
        lateDeductionHourlyRate ?? this.lateDeductionHourlyRate,
    standardWorkHoursPerDay:
        standardWorkHoursPerDay ?? this.standardWorkHoursPerDay,
    annualLeaveQuotaDays: annualLeaveQuotaDays ?? this.annualLeaveQuotaDays,
    serviceCommissionRates:
        serviceCommissionRates ?? this.serviceCommissionRates,
  );

  Map<String, dynamic> toJson() => {
    'employeeId': employeeId,
    'baseSalary': baseSalary,
    'commissionRatePercent': commissionRatePercent,
    'bonus': bonus,
    'deductions': deductions,
    'overtimeHourlyRate': overtimeHourlyRate,
    'lateDeductionHourlyRate': lateDeductionHourlyRate,
    'standardWorkHoursPerDay': standardWorkHoursPerDay,
    'annualLeaveQuotaDays': annualLeaveQuotaDays,
    'serviceCommissionRates': serviceCommissionRates,
  };

  factory PayrollAdjustment.fromJson(Map<String, dynamic> j) =>
      PayrollAdjustment(
        employeeId: j['employeeId'] as String? ?? '',
        baseSalary: j['baseSalary'] as num? ?? 0,
        commissionRatePercent: j['commissionRatePercent'] as num? ?? 0,
        bonus: j['bonus'] as num? ?? 0,
        deductions: j['deductions'] as num? ?? 0,
        overtimeHourlyRate: j['overtimeHourlyRate'] as num? ?? 0,
        lateDeductionHourlyRate: j['lateDeductionHourlyRate'] as num? ?? 0,
        standardWorkHoursPerDay: j['standardWorkHoursPerDay'] as num? ?? 8,
        annualLeaveQuotaDays: j['annualLeaveQuotaDays'] as num? ?? 26,
        serviceCommissionRates:
            (j['serviceCommissionRates'] as Map?)?.map(
              (k, v) => MapEntry('$k', (v as num?) ?? 0),
            ) ??
            const {},
      );
}

class PayrollResult {
  const PayrollResult({
    required this.baseSalary,
    required this.sales,
    required this.commission,
    required this.bonus,
    required this.deductions,
    required this.net,
    this.overtimePay = 0,
    this.overtimeMinutes = 0,
    this.unpaidLeaveDeduction = 0,
    this.presentDays = 0,
    this.absentDays = 0,
    this.absenceDeduction = 0,
    this.paidLeaveDays = 0,
    this.paidLeaveWithinQuotaDays = 0,
    this.paidLeaveExcessDays = 0,
    this.paidLeaveExcessDeduction = 0,
    this.unpaidLeaveDays = 0,
    this.hourlyLeaveHours = 0,
    this.hourlyLeaveDeduction = 0,
    this.lateMinutes = 0,
    this.lateDeduction = 0,
    this.dailyRate = 0,
  });

  final num baseSalary, sales, commission, bonus, deductions, net;
  final num overtimePay, unpaidLeaveDeduction;
  final int overtimeMinutes;

  /// ریز اثر حضور و غیاب و مرخصی ماه شمسی جاری روی حقوق.
  final int presentDays, absentDays, lateMinutes;
  final num absenceDeduction;
  final num paidLeaveDays, paidLeaveWithinQuotaDays, paidLeaveExcessDays;
  final num paidLeaveExcessDeduction;
  final num unpaidLeaveDays, hourlyLeaveHours, hourlyLeaveDeduction;
  final num lateDeduction, dailyRate;

  /// مجموع همه کسرهای ناشی از حضور و مرخصی (بدون کسورات دستی).
  num get attendanceDeductions =>
      absenceDeduction +
      unpaidLeaveDeduction +
      paidLeaveExcessDeduction +
      hourlyLeaveDeduction +
      lateDeduction;
}

/// محاسبه شفاف اثر حضور، غیبت و مرخصی روی حقوق یک ماه شمسی.
///
/// قواعد:
/// - نرخ روزانه = حقوق ثابت ÷ ۳۰ و نرخ ساعتی = نرخ روزانه ÷ ساعت استاندارد.
/// - غیبت: روز کاری گذشته (طبق شیفت هفتگی، غیرجمعه) بدون ورود و بدون
///   مرخصی تأییدشده؛ به ازای هر روز یک نرخ روزانه کسر می‌شود.
/// - مرخصی با حقوق (استحقاقی/استعلاجی) تا سقف سهمیه سالانه بدون کسر است و
///   روزهای مازاد بر سهمیه مثل مرخصی بدون حقوق کسر می‌شوند. سهمیه به ترتیب
///   زمانی روزهای سال شمسی مصرف می‌شود.
/// - مرخصی بدون حقوق: هر روز یک نرخ روزانه؛ مرخصی ساعتی متناسب با ساعت.
/// - اضافه‌کاری با نرخ ساعتی تنظیم‌شده اضافه و تأخیر فقط وقتی نرخ کسر
///   تأخیر تنظیم شده باشد کسر می‌شود.
class PayrollAttendanceCalculator {
  const PayrollAttendanceCalculator._();

  static PayrollResult calculate({
    required PayrollAdjustment adjustment,
    required num sales,
    required List<AttendanceEntry> attendance,
    required List<ShiftRequest> requests,
    Set<int> workWeekdays = const {},
    DateTime? inMonth,
    DateTime? asOf,
  }) {
    final now = asOf ?? DateTime.now();
    final ref = JalaliDate.fromDateTime(inMonth ?? now);
    final monthStart = JalaliDate(ref.year, ref.month, 1);
    final monthEnd = monthStart.addMonths(1); // انحصاری
    final yearStart = JalaliDate(ref.year, 1, 1);
    final today = JalaliDate.fromDateTime(now);

    bool inPayrollMonth(DateTime date) {
      final d = JalaliDate.fromDateTime(date);
      return !d.isBefore(monthStart) && d.isBefore(monthEnd);
    }

    final monthEntries = attendance
        .where(
          (e) =>
              e.employeeId == adjustment.employeeId &&
              inPayrollMonth(e.checkIn),
        )
        .toList();
    final presentDayKeys = <String>{
      for (final e in monthEntries) JalaliDate.fromDateTime(e.checkIn).iso,
    };
    final overtimeMinutes = monthEntries.fold<int>(
      0,
      (sum, e) => sum + e.overtimeMinutes,
    );
    final lateMinutes = monthEntries.fold<int>(
      0,
      (sum, e) => sum + e.lateMinutes,
    );

    final approvedLeaves = requests
        .where(
          (r) =>
              r.employeeId == adjustment.employeeId &&
              r.kind == RequestKind.leave &&
              r.status == RequestStatus.approved,
        )
        .toList();

    // روزهای مرخصی روزانه را روزبه‌روز باز می‌کنیم تا مرخصی‌های دو ماهه و
    // مصرف سهمیه سالانه دقیق و شفاف محاسبه شود.
    final paidDaysInYear = <JalaliDate>[];
    var unpaidDays = 0;
    num hourlyHours = 0;
    final leaveDayKeys = <String>{};
    for (final request in approvedLeaves) {
      if (request.leaveType == LeaveType.hourly) {
        if (inPayrollMonth(request.date)) {
          hourlyHours += request.hours;
          leaveDayKeys.add(JalaliDate.fromDateTime(request.date).iso);
        }
        continue;
      }
      var day = JalaliDate.fromDateTime(request.date);
      final end = JalaliDate.fromDateTime(request.endDate ?? request.date);
      while (!day.isAfter(end)) {
        leaveDayKeys.add(day.iso);
        if (request.leaveType == LeaveType.unpaid) {
          if (!day.isBefore(monthStart) && day.isBefore(monthEnd)) {
            unpaidDays++;
          }
        } else if (!day.isBefore(yearStart) && day.isBefore(monthEnd)) {
          paidDaysInYear.add(day);
        }
        day = day.addDays(1);
      }
    }
    paidDaysInYear.sort();
    var quotaLeft = adjustment.annualLeaveQuotaDays;
    var paidWithinQuota = 0;
    var paidExcess = 0;
    for (final day in paidDaysInYear) {
      final withinQuota = quotaLeft >= 1;
      if (withinQuota) quotaLeft -= 1;
      if (!day.isBefore(monthStart) && day.isBefore(monthEnd)) {
        if (withinQuota) {
          paidWithinQuota++;
        } else {
          paidExcess++;
        }
      }
    }

    var absentDays = 0;
    if (workWeekdays.isNotEmpty) {
      var day = monthStart;
      while (day.isBefore(monthEnd) && day.isBefore(today)) {
        final isWorkDay =
            day.weekday != 6 && workWeekdays.contains(day.weekday);
        if (isWorkDay &&
            !presentDayKeys.contains(day.iso) &&
            !leaveDayKeys.contains(day.iso)) {
          absentDays++;
        }
        day = day.addDays(1);
      }
    }

    final dailyRate = adjustment.dailyRate;
    final absenceDeduction = dailyRate * absentDays;
    final unpaidDeduction = dailyRate * unpaidDays;
    final paidExcessDeduction = dailyRate * paidExcess;
    final hourlyDeduction = adjustment.hourlyRate * hourlyHours;
    final overtimePay = overtimeMinutes / 60 * adjustment.overtimeHourlyRate;
    final lateDeduction = lateMinutes / 60 * adjustment.lateDeductionHourlyRate;
    final commission = sales * adjustment.commissionRatePercent / 100;
    final net =
        adjustment.baseSalary +
        commission +
        overtimePay +
        adjustment.bonus -
        adjustment.deductions -
        absenceDeduction -
        unpaidDeduction -
        paidExcessDeduction -
        hourlyDeduction -
        lateDeduction;

    return PayrollResult(
      baseSalary: adjustment.baseSalary,
      sales: sales,
      commission: commission,
      bonus: adjustment.bonus,
      deductions: adjustment.deductions,
      overtimePay: overtimePay,
      overtimeMinutes: overtimeMinutes,
      unpaidLeaveDeduction: unpaidDeduction,
      presentDays: presentDayKeys.length,
      absentDays: absentDays,
      absenceDeduction: absenceDeduction,
      paidLeaveDays: paidWithinQuota + paidExcess,
      paidLeaveWithinQuotaDays: paidWithinQuota,
      paidLeaveExcessDays: paidExcess,
      paidLeaveExcessDeduction: paidExcessDeduction,
      unpaidLeaveDays: unpaidDays,
      hourlyLeaveHours: hourlyHours,
      hourlyLeaveDeduction: hourlyDeduction,
      lateMinutes: lateMinutes,
      lateDeduction: lateDeduction,
      dailyRate: dailyRate,
      net: net,
    );
  }
}

// ---------------------------------------------------------------- هوش مصنوعی
/// ارائه‌دهندهٔ هوش مصنوعی با کلید خود کاربر (BYOK).
enum AiProvider {
  openai('OpenAI', 'gpt-4o-mini', 'https://api.openai.com/v1/chat/completions'),
  gemini(
    'Google Gemini',
    'gemini-2.0-flash',
    'https://generativelanguage.googleapis.com/v1beta/openai/chat/completions',
  ),
  anthropic(
    'Anthropic Claude',
    'claude-3-5-sonnet-latest',
    'https://api.anthropic.com/v1/messages',
  ),
  custom('سفارشی (سازگار با OpenAI)', '', '');

  const AiProvider(this.label, this.defaultModel, this.defaultEndpoint);
  final String label, defaultModel, defaultEndpoint;

  static AiProvider fromKey(String? key) =>
      values.firstWhere((p) => p.name == key, orElse: () => AiProvider.openai);
}

class AiSettings {
  const AiSettings({
    this.enabled = false,
    this.provider = AiProvider.openai,
    this.model = 'gpt-4o-mini',
    this.endpoint = 'https://api.openai.com/v1/chat/completions',
    this.temperature = 0.3,
    this.maxTokens = 1024,
    this.timeoutSeconds = 45,
    this.includeBusinessData = true,
    this.confirmBeforeSendingBusinessData = false,
  });

  /// سوییچ اصلی؛ پیش‌فرض خاموش. خاموش یعنی هیچ فراخوانی شبکه‌ای و
  /// پنهان شدن ورودی‌های دستیار؛ کلید ذخیره‌شده حفظ می‌شود.
  final bool enabled;
  final AiProvider provider;
  final String model, endpoint;

  /// خلاقیت پاسخ (۰ تا ۱)؛ برای فاکتور و گزارش مقدار پایین دقیق‌تر است.
  final double temperature;

  /// سقف توکن پاسخ مدل (۱۲۸ تا ۸۱۹۲).
  final int maxTokens;

  /// مهلت انتظار پاسخ سرویس به ثانیه (۱۰ تا ۱۲۰).
  final int timeoutSeconds;

  /// اگر خاموش باشد، دستیار فقط پرسش کاربر را می‌فرستد و خلاصهٔ
  /// داده‌های کسب‌وکار به مدل داده نمی‌شود.
  final bool includeBusinessData;

  /// پیش از ارسال خلاصهٔ دادهٔ کسب‌وکار، تأیید کاربر گرفته شود.
  final bool confirmBeforeSendingBusinessData;

  AiSettings copyWith({
    bool? enabled,
    AiProvider? provider,
    String? model,
    String? endpoint,
    double? temperature,
    int? maxTokens,
    int? timeoutSeconds,
    bool? includeBusinessData,
    bool? confirmBeforeSendingBusinessData,
  }) => AiSettings(
    enabled: enabled ?? this.enabled,
    provider: provider ?? this.provider,
    model: model ?? this.model,
    endpoint: endpoint ?? this.endpoint,
    temperature: (temperature ?? this.temperature).clamp(0, 1).toDouble(),
    maxTokens: (maxTokens ?? this.maxTokens).clamp(128, 8192),
    timeoutSeconds: (timeoutSeconds ?? this.timeoutSeconds).clamp(10, 120),
    includeBusinessData: includeBusinessData ?? this.includeBusinessData,
    confirmBeforeSendingBusinessData:
        confirmBeforeSendingBusinessData ??
        this.confirmBeforeSendingBusinessData,
  );

  Map<String, dynamic> toJson() => {
    'enabled': enabled,
    'provider': provider.name,
    'model': model,
    'endpoint': endpoint,
    'temperature': temperature,
    'maxTokens': maxTokens,
    'timeoutSeconds': timeoutSeconds,
    'includeBusinessData': includeBusinessData,
    'confirmBeforeSendingBusinessData': confirmBeforeSendingBusinessData,
  };

  factory AiSettings.fromJson(Map<String, dynamic> j) => AiSettings(
    enabled: j['enabled'] as bool? ?? false,
    provider: AiProvider.fromKey(j['provider'] as String?),
    model: j['model'] as String? ?? 'gpt-4o-mini',
    endpoint:
        j['endpoint'] as String? ??
        'https://api.openai.com/v1/chat/completions',
    temperature: ((j['temperature'] as num?) ?? 0.3).clamp(0, 1).toDouble(),
    maxTokens: ((j['maxTokens'] as num?) ?? 1024).toInt().clamp(128, 8192),
    timeoutSeconds: ((j['timeoutSeconds'] as num?) ?? 45).toInt().clamp(
      10,
      120,
    ),
    includeBusinessData: j['includeBusinessData'] as bool? ?? true,
    confirmBeforeSendingBusinessData:
        j['confirmBeforeSendingBusinessData'] as bool? ?? false,
  );

  /// اعتبارسنجی فارسی نشانی سرویس؛ null یعنی معتبر.
  /// HTTP فقط برای سرویس محلی روی همین دستگاه پذیرفته می‌شود.
  static String? validateEndpoint(String value) {
    final uri = Uri.tryParse(value.trim());
    if (uri == null || uri.host.isEmpty) {
      return 'نشانی سرویس معتبر نیست؛ نشانی کامل با https وارد کنید.';
    }
    final local =
        uri.host == 'localhost' || uri.host == '127.0.0.1' || uri.host == '::1';
    if (uri.scheme != 'https' && !(local && uri.scheme == 'http')) {
      return 'نشانی سرویس باید https باشد تا کلید API امن بماند.';
    }
    return null;
  }
}

// ---------------------------------------------------------------- مشتری
/// تگ رنگی مشتری؛ رنگ ثابت، برچسب فارسی.
enum CustomerTag {
  newCustomer('جدید', 0xFFE8A13A),
  badPayer('بدحساب', 0xFFE05252),
  vip('ویژه', 0xFF8E6BC8),
  wholesale('عمده‌فروش', 0xFF3A6EA5),
  regular('دائمی', 0xFF7BA23F),
  colleague('همکار', 0xFF2E9E9B),
  inactive('غیرفعال', 0xFF9E9E9E);

  const CustomerTag(this.label, this.colorValue);
  final String label;
  final int colorValue;

  static CustomerTag? fromKey(String? key) {
    for (final t in values) {
      if (t.name == key) return t;
    }
    return null;
  }
}

enum CustomerGender {
  unspecified('نامشخص'),
  male('آقا'),
  female('خانم');

  const CustomerGender(this.label);
  final String label;

  static CustomerGender fromKey(String? key) => values.firstWhere(
    (g) => g.name == key,
    orElse: () => CustomerGender.unspecified,
  );
}

class BizCustomer {
  BizCustomer({
    required this.id,
    String? name,
    this.firstName = '',
    this.lastName = '',
    this.phone = '',
    this.phone2 = '',
    this.gender = CustomerGender.unspecified,
    this.city = '',
    this.address = '',
    this.nationalId = '',
    this.email = '',
    this.postalCode = '',
    this.cardNumber = '',
    this.accountNumber = '',
    this.iban = '',
    this.tag,
    this.notes = '',
    DateTime? createdAt,
  }) : name = (name != null && name.trim().isNotEmpty)
           ? name.trim()
           : [
               firstName.trim(),
               lastName.trim(),
             ].where((e) => e.isNotEmpty).join(' '),
       createdAt = createdAt ?? DateTime.now();

  final String id;

  /// نام کامل؛ برای سازگاری با داده‌های قبلی همیشه پر است.
  final String name;
  final String firstName, lastName, phone, phone2, city, address;
  final String nationalId, email, postalCode;
  final String cardNumber, accountNumber, iban, notes;
  final CustomerGender gender;
  final CustomerTag? tag;
  final DateTime createdAt;

  String get displayFirstName =>
      firstName.isNotEmpty ? firstName : name.split(' ').first;
  String get displayLastName =>
      lastName.isNotEmpty ? lastName : name.split(' ').skip(1).join(' ');

  String get initials =>
      name.trim().isEmpty ? '؟' : String.fromCharCode(name.trim().runes.first);

  BizCustomer copyWith({
    String? name,
    String? firstName,
    String? lastName,
    String? phone,
    String? phone2,
    CustomerGender? gender,
    String? city,
    String? address,
    String? nationalId,
    String? email,
    String? postalCode,
    String? cardNumber,
    String? accountNumber,
    String? iban,
    CustomerTag? tag,
    bool clearTag = false,
    String? notes,
  }) {
    final first = firstName ?? this.firstName;
    final last = lastName ?? this.lastName;
    return BizCustomer(
      id: id,
      name:
          name ??
          ((firstName != null || lastName != null)
              ? [first.trim(), last.trim()].where((e) => e.isNotEmpty).join(' ')
              : this.name),
      firstName: first,
      lastName: last,
      phone: phone ?? this.phone,
      phone2: phone2 ?? this.phone2,
      gender: gender ?? this.gender,
      city: city ?? this.city,
      address: address ?? this.address,
      nationalId: nationalId ?? this.nationalId,
      email: email ?? this.email,
      postalCode: postalCode ?? this.postalCode,
      cardNumber: cardNumber ?? this.cardNumber,
      accountNumber: accountNumber ?? this.accountNumber,
      iban: iban ?? this.iban,
      tag: clearTag ? null : (tag ?? this.tag),
      notes: notes ?? this.notes,
      createdAt: createdAt,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'firstName': firstName,
    'lastName': lastName,
    'phone': phone,
    'phone2': phone2,
    'gender': gender.name,
    'city': city,
    'address': address,
    'nationalId': nationalId,
    'email': email,
    'postalCode': postalCode,
    'cardNumber': cardNumber,
    'accountNumber': accountNumber,
    'iban': iban,
    'tag': tag?.name,
    'notes': notes,
    'createdAt': createdAt.toIso8601String(),
  };

  factory BizCustomer.fromJson(Map<String, dynamic> j) {
    final full = j['name'] as String? ?? '';
    final parts = full.trim().split(RegExp(r'\s+'));
    return BizCustomer(
      id: j['id'] as String? ?? '',
      name: full,
      firstName:
          j['firstName'] as String? ??
          (parts.isEmpty || parts.first.isEmpty ? '' : parts.first),
      lastName: j['lastName'] as String? ?? parts.skip(1).join(' '),
      phone: j['phone'] as String? ?? '',
      phone2: j['phone2'] as String? ?? '',
      gender: CustomerGender.fromKey(j['gender'] as String?),
      city: j['city'] as String? ?? '',
      address: j['address'] as String? ?? '',
      nationalId: j['nationalId'] as String? ?? '',
      email: j['email'] as String? ?? '',
      postalCode: j['postalCode'] as String? ?? '',
      cardNumber: j['cardNumber'] as String? ?? '',
      accountNumber: j['accountNumber'] as String? ?? '',
      iban: j['iban'] as String? ?? '',
      tag: CustomerTag.fromKey(j['tag'] as String?),
      notes: j['notes'] as String? ?? '',
      createdAt: DateTime.tryParse(j['createdAt'] as String? ?? ''),
    );
  }
}

// ---------------------------------------------------------------- مبلغ به حروف
/// تبدیل عدد صحیح به حروف فارسی: ۱۲۵۰۰۰۰ → «یک میلیون و دویست و پنجاه هزار»
String numberToPersianWords(int value) {
  if (value == 0) return 'صفر';
  if (value < 0) return 'منفی ${numberToPersianWords(-value)}';
  const ones = [
    '',
    'یک',
    'دو',
    'سه',
    'چهار',
    'پنج',
    'شش',
    'هفت',
    'هشت',
    'نه',
    'ده',
    'یازده',
    'دوازده',
    'سیزده',
    'چهارده',
    'پانزده',
    'شانزده',
    'هفده',
    'هجده',
    'نوزده',
  ];
  const tens = [
    '',
    '',
    'بیست',
    'سی',
    'چهل',
    'پنجاه',
    'شصت',
    'هفتاد',
    'هشتاد',
    'نود',
  ];
  const hundreds = [
    '',
    'یکصد',
    'دویست',
    'سیصد',
    'چهارصد',
    'پانصد',
    'ششصد',
    'هفتصد',
    'هشتصد',
    'نهصد',
  ];
  const scales = [
    '',
    'هزار',
    'میلیون',
    'میلیارد',
    'هزار میلیارد',
    'میلیون میلیارد',
  ];

  String threeDigits(int n) {
    final parts = <String>[];
    final h = n ~/ 100;
    final rest = n % 100;
    if (h > 0) parts.add(hundreds[h]);
    if (rest >= 20) {
      parts.add(tens[rest ~/ 10]);
      if (rest % 10 > 0) parts.add(ones[rest % 10]);
    } else if (rest > 0) {
      parts.add(ones[rest]);
    }
    return parts.join(' و ');
  }

  final groups = <String>[];
  var remaining = value;
  var scale = 0;
  while (remaining > 0) {
    final chunk = remaining % 1000;
    if (chunk > 0) {
      final words = threeDigits(chunk);
      groups.insert(
        0,
        scale == 0
            ? words
            : '$words ${scales[scale.clamp(0, scales.length - 1)]}',
      );
    }
    remaining ~/= 1000;
    scale++;
  }
  return groups.join(' و ');
}

String moneyInWords(num amount, {String unit = 'تومان'}) =>
    '${numberToPersianWords(amount.round())} $unit';

// ---------------------------------------------------------------- پروژه
enum ProjectStatus {
  active('در حال اجرا'),
  done('تکمیل‌شده'),
  paused('متوقف'),
  cancelled('لغوشده');

  const ProjectStatus(this.label);
  final String label;

  static ProjectStatus fromKey(String? k) =>
      values.firstWhere((s) => s.name == k, orElse: () => ProjectStatus.active);
}

class ProjectMaterial {
  const ProjectMaterial({
    required this.id,
    required this.name,
    this.qty = 1,
    this.unit = 'عدد',
    this.unitCost = 0,
    this.supplier = '',
    this.wastePercent = 0,
    this.inventoryItemId,
  });

  final String id, name, unit, supplier;
  final String? inventoryItemId;
  final double qty;
  final num unitCost, wastePercent;

  num get baseCost => qty * unitCost;
  num get wasteCost => baseCost * wastePercent / 100;
  num get totalCost => baseCost + wasteCost;

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'qty': qty,
    'unit': unit,
    'unitCost': unitCost,
    'supplier': supplier,
    'wastePercent': wastePercent,
    'inventoryItemId': inventoryItemId,
  };

  factory ProjectMaterial.fromJson(Map<String, dynamic> j) => ProjectMaterial(
    id: j['id'] as String? ?? '',
    name: j['name'] as String? ?? '',
    qty: (j['qty'] as num?)?.toDouble() ?? 1,
    unit: j['unit'] as String? ?? 'عدد',
    unitCost: j['unitCost'] as num? ?? 0,
    supplier: j['supplier'] as String? ?? '',
    wastePercent: j['wastePercent'] as num? ?? 0,
    inventoryItemId: j['inventoryItemId'] as String?,
  );
}

class ProjectStaffCost {
  const ProjectStaffCost({
    required this.id,
    required this.staffId,
    required this.staffName,
    this.hours = 0,
    this.days = 0,
    this.rate = 0,
    this.salaryShare = 0,
    this.commission = 0,
  });

  final String id, staffId, staffName;
  final double hours, days;
  final num rate, salaryShare, commission;

  /// هزینه = (ساعت×نرخ) یا (روز×نرخ) + سهم حقوق + پورسانت.
  num get totalCost =>
      (hours > 0 ? hours * rate : days * rate) + salaryShare + commission;

  Map<String, dynamic> toJson() => {
    'id': id,
    'staffId': staffId,
    'staffName': staffName,
    'hours': hours,
    'days': days,
    'rate': rate,
    'salaryShare': salaryShare,
    'commission': commission,
  };

  factory ProjectStaffCost.fromJson(Map<String, dynamic> j) => ProjectStaffCost(
    id: j['id'] as String? ?? '',
    staffId: j['staffId'] as String? ?? '',
    staffName: j['staffName'] as String? ?? '',
    hours: (j['hours'] as num?)?.toDouble() ?? 0,
    days: (j['days'] as num?)?.toDouble() ?? 0,
    rate: j['rate'] as num? ?? 0,
    salaryShare: j['salaryShare'] as num? ?? 0,
    commission: j['commission'] as num? ?? 0,
  );
}

class ProjectExpense {
  const ProjectExpense({
    required this.id,
    required this.title,
    this.amount = 0,
    this.note = '',
  });

  final String id, title, note;
  final num amount;

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'amount': amount,
    'note': note,
  };

  factory ProjectExpense.fromJson(Map<String, dynamic> j) => ProjectExpense(
    id: j['id'] as String? ?? '',
    title: j['title'] as String? ?? '',
    amount: j['amount'] as num? ?? 0,
    note: j['note'] as String? ?? '',
  );
}

class BizProject {
  BizProject({
    required this.id,
    required this.name,
    this.customerId,
    this.customerName = '',
    this.status = ProjectStatus.active,
    DateTime? startAt,
    this.endAt,
    this.materials = const [],
    this.staffCosts = const [],
    this.expenses = const [],
    this.notes = '',
    DateTime? createdAt,
  }) : startAt = startAt ?? DateTime.now(),
       createdAt = createdAt ?? DateTime.now();

  final String id, name, customerName, notes;
  final String? customerId;
  final ProjectStatus status;
  final DateTime startAt, createdAt;
  final DateTime? endAt;
  final List<ProjectMaterial> materials;
  final List<ProjectStaffCost> staffCosts;
  final List<ProjectExpense> expenses;

  num get materialsCost => materials.fold<num>(0, (s, m) => s + m.totalCost);
  num get personnelCost => staffCosts.fold<num>(0, (s, c) => s + c.totalCost);
  num get otherCost => expenses.fold<num>(0, (s, e) => s + e.amount);
  num get totalCost => materialsCost + personnelCost + otherCost;

  BizProject copyWith({
    String? name,
    String? customerId,
    bool clearCustomer = false,
    String? customerName,
    ProjectStatus? status,
    DateTime? startAt,
    DateTime? endAt,
    bool clearEnd = false,
    List<ProjectMaterial>? materials,
    List<ProjectStaffCost>? staffCosts,
    List<ProjectExpense>? expenses,
    String? notes,
  }) => BizProject(
    id: id,
    name: name ?? this.name,
    customerId: clearCustomer ? null : (customerId ?? this.customerId),
    customerName: customerName ?? this.customerName,
    status: status ?? this.status,
    startAt: startAt ?? this.startAt,
    endAt: clearEnd ? null : (endAt ?? this.endAt),
    materials: materials ?? this.materials,
    staffCosts: staffCosts ?? this.staffCosts,
    expenses: expenses ?? this.expenses,
    notes: notes ?? this.notes,
    createdAt: createdAt,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'customerId': customerId,
    'customerName': customerName,
    'status': status.name,
    'startAt': startAt.toIso8601String(),
    'endAt': endAt?.toIso8601String(),
    'materials': materials.map((e) => e.toJson()).toList(),
    'staffCosts': staffCosts.map((e) => e.toJson()).toList(),
    'expenses': expenses.map((e) => e.toJson()).toList(),
    'notes': notes,
    'createdAt': createdAt.toIso8601String(),
  };

  factory BizProject.fromJson(Map<String, dynamic> j) => BizProject(
    id: j['id'] as String? ?? '',
    name: j['name'] as String? ?? '',
    customerId: j['customerId'] as String?,
    customerName: j['customerName'] as String? ?? '',
    status: ProjectStatus.fromKey(j['status'] as String?),
    startAt: DateTime.tryParse(j['startAt'] as String? ?? ''),
    endAt: j['endAt'] == null ? null : DateTime.tryParse(j['endAt'] as String),
    materials: ((j['materials'] as List?) ?? const [])
        .map(
          (e) => ProjectMaterial.fromJson(Map<String, dynamic>.from(e as Map)),
        )
        .toList(),
    staffCosts: ((j['staffCosts'] as List?) ?? const [])
        .map(
          (e) => ProjectStaffCost.fromJson(Map<String, dynamic>.from(e as Map)),
        )
        .toList(),
    expenses: ((j['expenses'] as List?) ?? const [])
        .map(
          (e) => ProjectExpense.fromJson(Map<String, dynamic>.from(e as Map)),
        )
        .toList(),
    notes: j['notes'] as String? ?? '',
    createdAt: DateTime.tryParse(j['createdAt'] as String? ?? ''),
  );
}

class ProjectFinance {
  const ProjectFinance({
    required this.project,
    required this.income,
    required this.collected,
  });

  final BizProject project;
  final num income;
  final num collected;

  num get profit => income - project.totalCost;
  double get marginPercent => income <= 0 ? 0 : profit / income * 100;
}

// ---------------------------------------------------------------- چک
enum CheckDirection {
  received('دریافتی'),
  issued('پرداختی');

  const CheckDirection(this.label);
  final String label;
}

enum CheckStatus {
  pending('در انتظار'),
  collected('وصول‌شده'),
  bounced('برگشتی'),
  transferred('واگذارشده');

  const CheckStatus(this.label);
  final String label;

  static CheckStatus fromKey(String? k) =>
      values.firstWhere((s) => s.name == k, orElse: () => CheckStatus.pending);
}

class BizCheck {
  BizCheck({
    required this.id,
    required this.direction,
    required this.amount,
    required this.dueAt,
    this.customerId,
    this.customerName = '',
    this.bank = '',
    this.checkNumber = '',
    this.status = CheckStatus.pending,
    this.invoiceId,
    this.projectId,
    this.photoDataUrl,
    this.note = '',
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();

  final String id, customerName, bank, checkNumber, note;
  final String? customerId, invoiceId, projectId, photoDataUrl;
  final CheckDirection direction;
  final CheckStatus status;
  final num amount;
  final DateTime dueAt, createdAt;

  int get daysUntilDue => DateTime(dueAt.year, dueAt.month, dueAt.day)
      .difference(
        DateTime(DateTime.now().year, DateTime.now().month, DateTime.now().day),
      )
      .inDays;

  /// سررسیدگذشته یعنی روز سررسید تمام شده؛ چکِ سررسید امروز گذشته نیست.
  bool get isOverdue => status == CheckStatus.pending && daysUntilDue < 0;

  /// نزدیک سررسید (امروز تا [days] روز آینده) و هنوز در انتظار.
  bool isDueWithin(int days) =>
      status == CheckStatus.pending &&
      daysUntilDue >= 0 &&
      daysUntilDue <= days;

  BizCheck copyWith({
    CheckDirection? direction,
    num? amount,
    DateTime? dueAt,
    String? customerId,
    bool clearCustomer = false,
    String? customerName,
    String? bank,
    String? checkNumber,
    CheckStatus? status,
    String? invoiceId,
    bool clearInvoice = false,
    String? projectId,
    bool clearProject = false,
    String? photoDataUrl,
    bool clearPhoto = false,
    String? note,
  }) => BizCheck(
    id: id,
    direction: direction ?? this.direction,
    amount: amount ?? this.amount,
    dueAt: dueAt ?? this.dueAt,
    customerId: clearCustomer ? null : (customerId ?? this.customerId),
    customerName: customerName ?? this.customerName,
    bank: bank ?? this.bank,
    checkNumber: checkNumber ?? this.checkNumber,
    status: status ?? this.status,
    invoiceId: clearInvoice ? null : (invoiceId ?? this.invoiceId),
    projectId: clearProject ? null : (projectId ?? this.projectId),
    photoDataUrl: clearPhoto ? null : (photoDataUrl ?? this.photoDataUrl),
    note: note ?? this.note,
    createdAt: createdAt,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'direction': direction.name,
    'amount': amount,
    'dueAt': dueAt.toIso8601String(),
    'customerId': customerId,
    'customerName': customerName,
    'bank': bank,
    'checkNumber': checkNumber,
    'status': status.name,
    'invoiceId': invoiceId,
    'projectId': projectId,
    'photo': photoDataUrl,
    'note': note,
    'createdAt': createdAt.toIso8601String(),
  };

  factory BizCheck.fromJson(Map<String, dynamic> j) => BizCheck(
    id: j['id'] as String? ?? '',
    direction: CheckDirection.values.firstWhere(
      (d) => d.name == j['direction'],
      orElse: () => CheckDirection.received,
    ),
    amount: j['amount'] as num? ?? 0,
    dueAt: DateTime.tryParse(j['dueAt'] as String? ?? '') ?? DateTime.now(),
    customerId: j['customerId'] as String?,
    customerName: j['customerName'] as String? ?? '',
    bank: j['bank'] as String? ?? '',
    checkNumber: j['checkNumber'] as String? ?? '',
    status: CheckStatus.fromKey(j['status'] as String?),
    invoiceId: j['invoiceId'] as String?,
    projectId: j['projectId'] as String?,
    photoDataUrl: j['photo'] as String?,
    note: j['note'] as String? ?? '',
    createdAt: DateTime.tryParse(j['createdAt'] as String? ?? ''),
  );
}

// ---------------------------------------------------------------- پیش‌فاکتور
enum QuotationStatus {
  draft('پیش‌نویس'),
  sent('ارسال‌شده'),
  accepted('پذیرفته‌شده'),
  rejected('ردشده'),
  expired('منقضی');

  const QuotationStatus(this.label);
  final String label;

  static QuotationStatus fromKey(String? k) => values.firstWhere(
    (s) => s.name == k,
    orElse: () => QuotationStatus.draft,
  );
}

class Quotation {
  Quotation({
    required this.id,
    required this.number,
    required this.customerId,
    required this.customerName,
    this.customerPhone = '',
    this.customerAddress = '',
    this.items = const [],
    this.totalDiscount = 0,
    this.shippingCost = 0,
    this.notes = '',
    this.status = QuotationStatus.draft,
    DateTime? issuedAt,
    this.validUntil,
    this.letterhead = LetterheadTemplate.clean,
    this.convertedInvoiceId,
    DateTime? createdAt,
  }) : issuedAt = issuedAt ?? DateTime.now(),
       createdAt = createdAt ?? DateTime.now();

  final String id, number, customerId, customerName, customerPhone;
  final String customerAddress, notes;
  final String? convertedInvoiceId;
  final List<InvoiceItem> items;
  final num totalDiscount, shippingCost;
  final QuotationStatus status;
  final DateTime issuedAt, createdAt;
  final DateTime? validUntil;
  final LetterheadTemplate letterhead;

  num get subtotal => items.fold<num>(0, (s, i) => s + i.gross);
  num get grandTotal {
    final t =
        subtotal -
        items.fold<num>(0, (s, i) => s + i.discountAmount) -
        totalDiscount +
        items.fold<num>(0, (s, i) => s + i.taxAmount) +
        shippingCost;
    return t < 0 ? 0 : t;
  }

  bool get isExpired =>
      validUntil != null &&
      validUntil!.isBefore(DateTime.now()) &&
      status != QuotationStatus.accepted &&
      status != QuotationStatus.rejected;

  QuotationStatus get effectiveStatus =>
      isExpired ? QuotationStatus.expired : status;

  /// نمایش/چاپ با همان سربرگ فاکتور.
  Invoice toInvoiceView() => Invoice(
    id: id,
    number: number,
    customerId: customerId,
    customerName: customerName,
    customerPhone: customerPhone,
    customerAddress: customerAddress,
    items: items,
    totalDiscount: totalDiscount,
    shippingCost: shippingCost,
    notes: notes,
    paymentTerms: validUntil == null
        ? ''
        : 'اعتبار پیش‌فاکتور تا تاریخ مشخص‌شده در سربرگ است.',
    status: InvoiceStatus.draft,
    issuedAt: issuedAt,
    dueAt: validUntil,
    letterhead: letterhead,
    title: 'پیش‌فاکتور',
    tag: InvoiceTag.proforma,
    createdAt: createdAt,
  );

  Quotation copyWith({
    String? number,
    String? customerId,
    String? customerName,
    String? customerPhone,
    String? customerAddress,
    List<InvoiceItem>? items,
    num? totalDiscount,
    num? shippingCost,
    String? notes,
    QuotationStatus? status,
    DateTime? issuedAt,
    DateTime? validUntil,
    bool clearValidUntil = false,
    LetterheadTemplate? letterhead,
    String? convertedInvoiceId,
  }) => Quotation(
    id: id,
    number: number ?? this.number,
    customerId: customerId ?? this.customerId,
    customerName: customerName ?? this.customerName,
    customerPhone: customerPhone ?? this.customerPhone,
    customerAddress: customerAddress ?? this.customerAddress,
    items: items ?? this.items,
    totalDiscount: totalDiscount ?? this.totalDiscount,
    shippingCost: shippingCost ?? this.shippingCost,
    notes: notes ?? this.notes,
    status: status ?? this.status,
    issuedAt: issuedAt ?? this.issuedAt,
    validUntil: clearValidUntil ? null : (validUntil ?? this.validUntil),
    letterhead: letterhead ?? this.letterhead,
    convertedInvoiceId: convertedInvoiceId ?? this.convertedInvoiceId,
    createdAt: createdAt,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'number': number,
    'customerId': customerId,
    'customerName': customerName,
    'customerPhone': customerPhone,
    'customerAddress': customerAddress,
    'items': items.map((e) => e.toJson()).toList(),
    'totalDiscount': totalDiscount,
    'shippingCost': shippingCost,
    'notes': notes,
    'status': status.name,
    'issuedAt': issuedAt.toIso8601String(),
    'validUntil': validUntil?.toIso8601String(),
    'letterhead': letterhead.name,
    'convertedInvoiceId': convertedInvoiceId,
    'createdAt': createdAt.toIso8601String(),
  };

  factory Quotation.fromJson(Map<String, dynamic> j) => Quotation(
    id: j['id'] as String? ?? '',
    number: j['number'] as String? ?? '',
    customerId: j['customerId'] as String? ?? '',
    customerName: j['customerName'] as String? ?? '',
    customerPhone: j['customerPhone'] as String? ?? '',
    customerAddress: j['customerAddress'] as String? ?? '',
    items: ((j['items'] as List?) ?? const [])
        .map((e) => InvoiceItem.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList(),
    totalDiscount: j['totalDiscount'] as num? ?? 0,
    shippingCost: j['shippingCost'] as num? ?? 0,
    notes: j['notes'] as String? ?? '',
    status: QuotationStatus.fromKey(j['status'] as String?),
    issuedAt: DateTime.tryParse(j['issuedAt'] as String? ?? ''),
    validUntil: j['validUntil'] == null
        ? null
        : DateTime.tryParse(j['validUntil'] as String),
    letterhead: LetterheadTemplate.fromKey(j['letterhead'] as String?),
    convertedInvoiceId: j['convertedInvoiceId'] as String?,
    createdAt: DateTime.tryParse(j['createdAt'] as String? ?? ''),
  );
}

// ---------------------------------------------------------------- واحدهای اندازه‌گیری
/// فهرست کامل واحدهای پیش‌فرض شمارش؛ واحد سفارشی کاربر به این‌ها اضافه می‌شود.
const List<String> defaultMeasurementUnits = [
  'عدد',
  'بسته',
  'کیلوگرم',
  'متر',
  'حلقه',
  'کارتن',
  'پاکت',
  'دستگاه',
  'مورد',
  'جعبه',
  'مترمربع',
  'گرم',
  'سانتی‌متر',
  'تن',
  'قطعه',
  'شاخه',
  'پکیج',
  'سیستم',
  'تخته',
  'جلد',
  'ماشین',
  'سرویس',
  'لیتر',
  'مترمکعب',
  'رول',
  'قالب',
  'دست',
  'جنس',
  'اشتراک',
  'سری',
  'مگابایت',
  'کیلوبایت',
  'گیگابایت',
];

// ---------------------------------------------------------------- کالا و انبارداری
/// پوشهٔ کالا برای دسته‌بندی (مثل مواد اولیه، بسته‌بندی، محصول نهایی).
class ProductFolder {
  ProductFolder({required this.id, required this.name, DateTime? createdAt})
    : createdAt = createdAt ?? DateTime.now();

  final String id, name;
  final DateTime createdAt;

  ProductFolder copyWith({String? name}) =>
      ProductFolder(id: id, name: name ?? this.name, createdAt: createdAt);

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'createdAt': createdAt.toIso8601String(),
  };

  factory ProductFolder.fromJson(Map<String, dynamic> j) => ProductFolder(
    id: j['id'] as String? ?? '',
    name: j['name'] as String? ?? '',
    createdAt: DateTime.tryParse(j['createdAt'] as String? ?? ''),
  );
}

/// سطح موجودی کالا نسبت به حداقل هشدار.
enum StockLevel {
  /// به حداقل رسیده یا کمتر (قرمز).
  low,

  /// نزدیک حداقل (کهربایی).
  near,

  /// موجودی کافی (سبز).
  ok,
}

class InventoryItem {
  const InventoryItem({
    required this.id,
    required this.name,
    this.sku = '',
    this.barcode = '',
    this.folderId,
    this.description = '',
    this.archived = false,
    this.stockQty = 0,
    this.unit = 'عدد',
    this.purchasePrice = 0,
    this.salePrice = 0,
    this.minStock = 0,
  });

  final String id, name, sku, barcode, description, unit;
  final String? folderId;
  final bool archived;
  final double stockQty, minStock;
  final num purchasePrice, salePrice;

  /// بارکد نمایشی؛ برای داده‌های قدیمی از SKU خوانده می‌شود.
  String get displayBarcode => barcode.isNotEmpty ? barcode : sku;

  bool get isLowStock => !archived && stockQty <= minStock;

  StockLevel get stockLevel {
    if (stockQty <= minStock) return StockLevel.low;
    final margin = minStock * 0.5 > 2 ? minStock * 0.5 : 2.0;
    if (stockQty <= minStock + margin) return StockLevel.near;
    return StockLevel.ok;
  }

  num get purchaseValue => stockQty * purchasePrice;
  num get saleValue => stockQty * salePrice;

  InventoryItem copyWith({
    String? name,
    String? sku,
    String? barcode,
    String? folderId,
    bool clearFolder = false,
    String? description,
    bool? archived,
    double? stockQty,
    String? unit,
    num? purchasePrice,
    num? salePrice,
    double? minStock,
  }) => InventoryItem(
    id: id,
    name: name ?? this.name,
    sku: sku ?? this.sku,
    barcode: barcode ?? this.barcode,
    folderId: clearFolder ? null : (folderId ?? this.folderId),
    description: description ?? this.description,
    archived: archived ?? this.archived,
    stockQty: stockQty ?? this.stockQty,
    unit: unit ?? this.unit,
    purchasePrice: purchasePrice ?? this.purchasePrice,
    salePrice: salePrice ?? this.salePrice,
    minStock: minStock ?? this.minStock,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'sku': sku,
    'barcode': barcode,
    'folderId': folderId,
    'description': description,
    'archived': archived,
    'stockQty': stockQty,
    'unit': unit,
    'purchasePrice': purchasePrice,
    'salePrice': salePrice,
    'minStock': minStock,
  };

  factory InventoryItem.fromJson(Map<String, dynamic> j) => InventoryItem(
    id: j['id'] as String? ?? '',
    name: j['name'] as String? ?? '',
    sku: j['sku'] as String? ?? '',
    barcode: j['barcode'] as String? ?? j['sku'] as String? ?? '',
    folderId: j['folderId'] as String?,
    description: j['description'] as String? ?? '',
    archived: j['archived'] as bool? ?? false,
    stockQty: (j['stockQty'] as num?)?.toDouble() ?? 0,
    unit: j['unit'] as String? ?? 'عدد',
    purchasePrice: j['purchasePrice'] as num? ?? 0,
    salePrice: j['salePrice'] as num? ?? 0,
    minStock: (j['minStock'] as num?)?.toDouble() ?? 0,
  );
}

enum StockMovementType {
  inStock('ورود'),
  outStock('خروج'),
  purchase('خرید'),
  sale('فروش'),
  projectUse('مصرف پروژه'),
  adjustment('تعدیل');

  const StockMovementType(this.label);
  final String label;

  /// خروج از انبار است؟ (خروج، فروش، مصرف پروژه)
  bool get isOut =>
      this == StockMovementType.outStock ||
      this == StockMovementType.sale ||
      this == StockMovementType.projectUse;

  static StockMovementType fromKey(String? key) => values.firstWhere(
    (t) => t.name == key,
    orElse: () => StockMovementType.adjustment,
  );
}

class StockMovement {
  StockMovement({
    required this.id,
    required this.itemId,
    required this.itemName,
    required this.type,
    required this.qty,
    this.note = '',
    this.reference = '',
    this.unit = '',
    this.balanceAfter,
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();

  final String id, itemId, itemName, note, reference, unit;
  final StockMovementType type;
  final double qty;

  /// ماندهٔ موجودی کالا بلافاصله بعد از این گردش (برای داده‌های قدیمی null).
  final double? balanceAfter;
  final DateTime createdAt;

  /// مقدار با علامت: ورود مثبت، خروج منفی (تعدیل بر اساس جهت ثبت‌شده).
  double get signedQty => type.isOut ? -qty : qty;

  Map<String, dynamic> toJson() => {
    'id': id,
    'itemId': itemId,
    'itemName': itemName,
    'type': type.name,
    'qty': qty,
    'note': note,
    'reference': reference,
    'unit': unit,
    'balanceAfter': balanceAfter,
    'createdAt': createdAt.toIso8601String(),
  };

  factory StockMovement.fromJson(Map<String, dynamic> j) => StockMovement(
    id: j['id'] as String? ?? '',
    itemId: j['itemId'] as String? ?? '',
    itemName: j['itemName'] as String? ?? '',
    type: StockMovementType.fromKey(j['type'] as String?),
    qty: (j['qty'] as num?)?.toDouble() ?? 0,
    note: j['note'] as String? ?? '',
    reference: j['reference'] as String? ?? '',
    unit: j['unit'] as String? ?? '',
    balanceAfter: (j['balanceAfter'] as num?)?.toDouble(),
    createdAt: DateTime.tryParse(j['createdAt'] as String? ?? ''),
  );
}

// ---------------------------------------------------------------- پیگیری مشتری
enum FollowUpStatus {
  pending('در انتظار'),
  successful('موفق'),
  unsuccessful('ناموفق'),
  followUp('پیگیری');

  const FollowUpStatus(this.label);
  final String label;

  /// وضعیت‌های باز که هنوز نیاز به اقدام دارند.
  bool get isOpen =>
      this == FollowUpStatus.pending || this == FollowUpStatus.followUp;

  static FollowUpStatus fromKey(String? k) => values.firstWhere(
    (s) => s.name == k,
    orElse: () => FollowUpStatus.pending,
  );
}

/// تگ رنگی پیگیری (مرحلهٔ ۶)؛ رنگ ثابت، برچسب پیش‌فرض فارسی و قابل ویرایش
/// در تنظیمات تگ رنگی.
enum FollowUpTag {
  important('مهم', 0xFFE05252),
  urgent('فوری', 0xFFF97316),
  followUp('پیگیری', 0xFF3A7BD5),
  agreed('توافق‌شده', 0xFF2E9E7B),
  negotiation('مذاکره', 0xFF8E6BC8),
  exhibition('نمایشگاه', 0xFFD84F9E),
  review('بررسی', 0xFF7A7A72);

  const FollowUpTag(this.label, this.colorValue);
  final String label;
  final int colorValue;

  static FollowUpTag? fromKey(String? key) {
    for (final t in values) {
      if (t.name == key) return t;
    }
    return null;
  }
}

/// یک پیگیری/بازدید مشتری با تاریخ و ساعت مشخص (نمایش جلالی در UI).
class CustomerFollowUp {
  CustomerFollowUp({
    required this.id,
    required this.customerName,
    this.customerId,
    required this.scheduledAt,
    this.status = FollowUpStatus.pending,
    this.tag,
    this.note = '',
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();

  final String id, customerName, note;
  final String? customerId;
  final DateTime scheduledAt, createdAt;
  final FollowUpStatus status;

  /// تگ رنگی پیگیری؛ در داده‌های قدیمی وجود ندارد و null خوانده می‌شود.
  final FollowUpTag? tag;

  CustomerFollowUp copyWith({
    String? customerName,
    String? customerId,
    bool clearCustomer = false,
    DateTime? scheduledAt,
    FollowUpStatus? status,
    FollowUpTag? tag,
    bool clearTag = false,
    String? note,
  }) => CustomerFollowUp(
    id: id,
    customerName: customerName ?? this.customerName,
    customerId: clearCustomer ? null : (customerId ?? this.customerId),
    scheduledAt: scheduledAt ?? this.scheduledAt,
    status: status ?? this.status,
    tag: clearTag ? null : (tag ?? this.tag),
    note: note ?? this.note,
    createdAt: createdAt,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'customerName': customerName,
    'customerId': customerId,
    'scheduledAt': scheduledAt.toIso8601String(),
    'status': status.name,
    'tag': tag?.name,
    'note': note,
    'createdAt': createdAt.toIso8601String(),
  };

  factory CustomerFollowUp.fromJson(Map<String, dynamic> j) => CustomerFollowUp(
    id: j['id'] as String? ?? '',
    customerName: j['customerName'] as String? ?? '',
    customerId: j['customerId'] as String?,
    scheduledAt:
        DateTime.tryParse(j['scheduledAt'] as String? ?? '') ?? DateTime.now(),
    status: FollowUpStatus.fromKey(j['status'] as String?),
    tag: FollowUpTag.fromKey(j['tag'] as String?),
    note: j['note'] as String? ?? '',
    createdAt: DateTime.tryParse(j['createdAt'] as String? ?? ''),
  );
}
