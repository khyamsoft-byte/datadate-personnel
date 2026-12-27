/// مدل‌های ماژول کسب‌وکار: فاکتور، حضور، درخواست‌ها، اشتراک و هوش مصنوعی.
/// همه داده‌ها واقعی و واردشده توسط کاربرند؛ هیچ داده نمونه‌ای وجود ندارد.
library;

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

// ---------------------------------------------------------------- سربرگ
enum LetterheadTemplate {
  minimal('مینیمال مشکی/لایم', 'سربرگ تیره مینیمال با خط تأکید لایم'),
  classic('کلاسیک رسمی', 'قالب رسمی با حاشیه دوبل و جدول سنتی'),
  modernGlass('مدرن شیشه‌ای', 'گرادیان تیره و کارت‌های شیشه‌ای گرد'),
  compact('فشرده', 'چیدمان جمع‌وجور برای فاکتورهای کوتاه');

  const LetterheadTemplate(this.label, this.description);
  final String label;
  final String description;

  static LetterheadTemplate fromKey(String? key) => values.firstWhere(
    (t) => t.name == key,
    orElse: () => LetterheadTemplate.minimal,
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
    this.defaultLetterhead = LetterheadTemplate.minimal,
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
  }) => InvoiceItem(
    id: id,
    name: name ?? this.name,
    qty: qty ?? this.qty,
    unit: unit ?? this.unit,
    unitPrice: unitPrice ?? this.unitPrice,
    discountPercent: discountPercent ?? this.discountPercent,
    taxPercent: taxPercent ?? this.taxPercent,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'qty': qty,
    'unit': unit,
    'unitPrice': unitPrice,
    'discountPercent': discountPercent,
    'taxPercent': taxPercent,
  };

  factory InvoiceItem.fromJson(Map<String, dynamic> j) => InvoiceItem(
    id: j['id'] as String? ?? '',
    name: j['name'] as String? ?? '',
    qty: (j['qty'] as num?)?.toDouble() ?? 1,
    unit: j['unit'] as String? ?? 'عدد',
    unitPrice: j['unitPrice'] as num? ?? 0,
    discountPercent: j['discountPercent'] as num? ?? 0,
    taxPercent: j['taxPercent'] as num? ?? 0,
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
    this.letterhead = LetterheadTemplate.minimal,
    this.payments = const [],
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

  num get subtotal => items.fold<num>(0, (s, i) => s + i.gross);
  num get itemsDiscount => items.fold<num>(0, (s, i) => s + i.discountAmount);
  num get itemsTax => items.fold<num>(0, (s, i) => s + i.taxAmount);
  num get grandTotal {
    final t =
        subtotal - itemsDiscount - totalDiscount + itemsTax + shippingCost;
    return t < 0 ? 0 : t;
  }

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
    this.status = RequestStatus.pending,
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();

  final String id, employeeId, employeeName, note, swapWithName;
  final RequestKind kind;
  final RequestStatus status;
  final DateTime date, createdAt;

  ShiftRequest copyWith({RequestStatus? status}) => ShiftRequest(
    id: id,
    employeeId: employeeId,
    employeeName: employeeName,
    kind: kind,
    date: date,
    note: note,
    swapWithName: swapWithName,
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
  });

  final String employeeId;
  final num baseSalary, commissionRatePercent, bonus, deductions;

  PayrollAdjustment copyWith({
    num? baseSalary,
    num? commissionRatePercent,
    num? bonus,
    num? deductions,
  }) => PayrollAdjustment(
    employeeId: employeeId,
    baseSalary: baseSalary ?? this.baseSalary,
    commissionRatePercent: commissionRatePercent ?? this.commissionRatePercent,
    bonus: bonus ?? this.bonus,
    deductions: deductions ?? this.deductions,
  );

  Map<String, dynamic> toJson() => {
    'employeeId': employeeId,
    'baseSalary': baseSalary,
    'commissionRatePercent': commissionRatePercent,
    'bonus': bonus,
    'deductions': deductions,
  };

  factory PayrollAdjustment.fromJson(Map<String, dynamic> j) =>
      PayrollAdjustment(
        employeeId: j['employeeId'] as String? ?? '',
        baseSalary: j['baseSalary'] as num? ?? 0,
        commissionRatePercent: j['commissionRatePercent'] as num? ?? 0,
        bonus: j['bonus'] as num? ?? 0,
        deductions: j['deductions'] as num? ?? 0,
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
  });

  final num baseSalary, sales, commission, bonus, deductions, net;
}

// ---------------------------------------------------------------- هوش مصنوعی
class AiSettings {
  const AiSettings({
    this.enabled = false,
    this.model = 'gpt-4o-mini',
    this.endpoint = 'https://api.openai.com/v1/chat/completions',
  });

  final bool enabled;
  final String model, endpoint;

  AiSettings copyWith({bool? enabled, String? model, String? endpoint}) =>
      AiSettings(
        enabled: enabled ?? this.enabled,
        model: model ?? this.model,
        endpoint: endpoint ?? this.endpoint,
      );

  Map<String, dynamic> toJson() => {
    'enabled': enabled,
    'model': model,
    'endpoint': endpoint,
  };

  factory AiSettings.fromJson(Map<String, dynamic> j) => AiSettings(
    enabled: j['enabled'] as bool? ?? false,
    model: j['model'] as String? ?? 'gpt-4o-mini',
    endpoint:
        j['endpoint'] as String? ??
        'https://api.openai.com/v1/chat/completions',
  );
}

// ---------------------------------------------------------------- مشتری
class BizCustomer {
  BizCustomer({
    required this.id,
    required this.name,
    this.phone = '',
    this.address = '',
    this.nationalId = '',
    this.notes = '',
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();

  final String id, name, phone, address, nationalId, notes;
  final DateTime createdAt;

  String get initials =>
      name.trim().isEmpty ? '؟' : String.fromCharCode(name.trim().runes.first);

  BizCustomer copyWith({
    String? name,
    String? phone,
    String? address,
    String? nationalId,
    String? notes,
  }) => BizCustomer(
    id: id,
    name: name ?? this.name,
    phone: phone ?? this.phone,
    address: address ?? this.address,
    nationalId: nationalId ?? this.nationalId,
    notes: notes ?? this.notes,
    createdAt: createdAt,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'phone': phone,
    'address': address,
    'nationalId': nationalId,
    'notes': notes,
    'createdAt': createdAt.toIso8601String(),
  };

  factory BizCustomer.fromJson(Map<String, dynamic> j) => BizCustomer(
    id: j['id'] as String? ?? '',
    name: j['name'] as String? ?? '',
    phone: j['phone'] as String? ?? '',
    address: j['address'] as String? ?? '',
    nationalId: j['nationalId'] as String? ?? '',
    notes: j['notes'] as String? ?? '',
    createdAt: DateTime.tryParse(j['createdAt'] as String? ?? ''),
  );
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
  };

  factory ProjectMaterial.fromJson(Map<String, dynamic> j) => ProjectMaterial(
    id: j['id'] as String? ?? '',
    name: j['name'] as String? ?? '',
    qty: (j['qty'] as num?)?.toDouble() ?? 1,
    unit: j['unit'] as String? ?? 'عدد',
    unitCost: j['unitCost'] as num? ?? 0,
    supplier: j['supplier'] as String? ?? '',
    wastePercent: j['wastePercent'] as num? ?? 0,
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

  bool get isOverdue =>
      status == CheckStatus.pending && dueAt.isBefore(DateTime.now());
  int get daysUntilDue => DateTime(dueAt.year, dueAt.month, dueAt.day)
      .difference(
        DateTime(DateTime.now().year, DateTime.now().month, DateTime.now().day),
      )
      .inDays;

  BizCheck copyWith({CheckStatus? status}) => BizCheck(
    id: id,
    direction: direction,
    amount: amount,
    dueAt: dueAt,
    customerId: customerId,
    customerName: customerName,
    bank: bank,
    checkNumber: checkNumber,
    status: status ?? this.status,
    invoiceId: invoiceId,
    projectId: projectId,
    photoDataUrl: photoDataUrl,
    note: note,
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
    this.letterhead = LetterheadTemplate.minimal,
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

// ---------------------------------------------------------------- انبارداری
class InventoryItem {
  const InventoryItem({
    required this.id,
    required this.name,
    this.sku = '',
    this.stockQty = 0,
    this.unit = 'عدد',
    this.purchasePrice = 0,
    this.salePrice = 0,
    this.minStock = 0,
  });

  final String id, name, sku, unit;
  final double stockQty, minStock;
  final num purchasePrice, salePrice;

  bool get isLowStock => stockQty <= minStock;
  num get purchaseValue => stockQty * purchasePrice;
  num get saleValue => stockQty * salePrice;

  InventoryItem copyWith({
    String? name,
    String? sku,
    double? stockQty,
    String? unit,
    num? purchasePrice,
    num? salePrice,
    double? minStock,
  }) => InventoryItem(
    id: id,
    name: name ?? this.name,
    sku: sku ?? this.sku,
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
  adjustment('تعدیل');

  const StockMovementType(this.label);
  final String label;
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
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();

  final String id, itemId, itemName, note, reference;
  final StockMovementType type;
  final double qty;
  final DateTime createdAt;

  Map<String, dynamic> toJson() => {
    'id': id,
    'itemId': itemId,
    'itemName': itemName,
    'type': type.name,
    'qty': qty,
    'note': note,
    'reference': reference,
    'createdAt': createdAt.toIso8601String(),
  };

  factory StockMovement.fromJson(Map<String, dynamic> j) => StockMovement(
    id: j['id'] as String? ?? '',
    itemId: j['itemId'] as String? ?? '',
    itemName: j['itemName'] as String? ?? '',
    type: StockMovementType.values.firstWhere(
      (t) => t.name == j['type'],
      orElse: () => StockMovementType.adjustment,
    ),
    qty: (j['qty'] as num?)?.toDouble() ?? 0,
    note: j['note'] as String? ?? '',
    reference: j['reference'] as String? ?? '',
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
  bool get isOpen => this == FollowUpStatus.pending || this == FollowUpStatus.followUp;

  static FollowUpStatus fromKey(String? k) => values.firstWhere(
    (s) => s.name == k,
    orElse: () => FollowUpStatus.pending,
  );
}

/// یک پیگیری/بازدید مشتری با تاریخ و ساعت مشخص (نمایش جلالی در UI).
class CustomerFollowUp {
  CustomerFollowUp({
    required this.id,
    required this.customerName,
    this.customerId,
    required this.scheduledAt,
    this.status = FollowUpStatus.pending,
    this.note = '',
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();

  final String id, customerName, note;
  final String? customerId;
  final DateTime scheduledAt, createdAt;
  final FollowUpStatus status;

  CustomerFollowUp copyWith({
    String? customerName,
    String? customerId,
    bool clearCustomer = false,
    DateTime? scheduledAt,
    FollowUpStatus? status,
    String? note,
  }) => CustomerFollowUp(
    id: id,
    customerName: customerName ?? this.customerName,
    customerId: clearCustomer ? null : (customerId ?? this.customerId),
    scheduledAt: scheduledAt ?? this.scheduledAt,
    status: status ?? this.status,
    note: note ?? this.note,
    createdAt: createdAt,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'customerName': customerName,
    'customerId': customerId,
    'scheduledAt': scheduledAt.toIso8601String(),
    'status': status.name,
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
    note: j['note'] as String? ?? '',
    createdAt: DateTime.tryParse(j['createdAt'] as String? ?? ''),
  );
}
