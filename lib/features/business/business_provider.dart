import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../cloud/supabase_config_store.dart';
import '../cloud/sync_service.dart';
import '../../core/providers/async_load_guard.dart';
import '../../core/utils/jalali.dart';
import 'backup_integrity.dart';
import 'business_models.dart';
import 'excel_import.dart';
import 'report_export_filters.dart';
import 'settings_models.dart';

enum BackupSchedule {
  off('خاموش'),
  daily('روزانه'),
  weekly('هفتگی');

  const BackupSchedule(this.label);
  final String label;

  static BackupSchedule fromKey(String? k) =>
      values.firstWhere((s) => s.name == k, orElse: () => BackupSchedule.off);
}

/// وضعیت ماژول کسب‌وکار؛ ذخیره‌سازی محلی JSON در SharedPreferences.
/// کلید API هوش مصنوعی فقط در flutter_secure_storage نگهداری می‌شود.
class BusinessSuiteProvider extends ChangeNotifier {
  BusinessSuiteProvider() {
    load();
  }

  static const _kInvoices = 'biz_invoices';
  static const _kAttendance = 'biz_attendance';
  static const _kRequests = 'biz_requests';
  static const _kPlan = 'biz_plan';
  static const _kTrial = 'biz_trial_start';
  static const _kAi = 'biz_ai_settings';
  static const _kProfile = 'biz_profile';
  static const _kPayroll = 'biz_payroll';
  static const _kCustomers = 'biz_customers';
  static const _kProjects = 'biz_projects';
  static const _kChecks = 'biz_checks';
  static const _kCheckReminderDays = 'biz_check_reminder_days';
  static const _kQuotations = 'biz_quotations';
  static const _kInventory = 'biz_inventory';
  static const _kStockMovements = 'biz_stock_movements';
  static const _kBackupSchedule = 'biz_backup_schedule';
  static const _kLastBackup = 'biz_last_backup';
  static const _kBackupRetention = 'biz_backup_retention_count';
  static const _kApiKey = 'biz_ai_api_key';
  static const _kFollowUps = 'biz_follow_ups';
  static const _kProductFolders = 'biz_product_folders';
  static const _kAutoStockDeduction = 'biz_auto_stock_deduction';
  static const _kCustomUnits = 'biz_custom_units';
  static const _kDefaultUnit = 'biz_default_unit';
  static const _kQrAttendance = 'biz_qr_attendance_enabled';
  static const _kAppSettings = 'biz_app_settings';
  static const _kAnnualLicense = 'biz_annual_license';

  final FlutterSecureStorage _secure = const FlutterSecureStorage();

  /// یکی‌کردن بارگذاری‌های هم‌زمان و رد پاسخ قدیمی بعد از تغییر داده.
  final AsyncLoadGuard _loadGuard = AsyncLoadGuard();
  int _dataRevision = 0;
  bool _disposed = false;

  /// هر تغییر اعلام‌شده این عدد را بالا می‌برد؛ کش‌های وابسته و
  /// بارگذاری در حال اجرا با آن تشخیص می‌دهند داده عوض شده است.
  int get dataRevision => _dataRevision;

  @override
  void notifyListeners() {
    if (_disposed) return;
    _dataRevision++;
    super.notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _loadGuard.dispose();
    super.dispose();
  }

  bool loaded = false;
  bool loadError = false;
  List<Invoice> invoices = [];
  List<AttendanceEntry> attendance = [];
  List<ShiftRequest> requests = [];
  SubscriptionPlan plan = SubscriptionPlan.basic;
  DateTime? trialStartedAt;
  AnnualLicense annualLicense = const AnnualLicense();
  AiSettings aiSettings = const AiSettings();
  BusinessProfile profile = const BusinessProfile();
  Map<String, PayrollAdjustment> payrollAdjustments = {};
  List<BizCustomer> customers = [];
  List<BizProject> projects = [];
  List<BizCheck> checks = [];
  int checkReminderDays = 3;
  List<Quotation> quotations = [];
  List<InventoryItem> inventory = [];
  List<StockMovement> stockMovements = [];
  BackupSchedule backupSchedule = BackupSchedule.off;

  /// چند نسخهٔ آخر در Drive نگه داشته شود (۳ تا ۵۰؛ پیش‌فرض ۱۰).
  int backupRetentionCount = 10;
  DateTime? lastBackupAt;
  bool hasApiKey = false;
  List<CustomerFollowUp> followUps = [];
  List<ProductFolder> productFolders = [];

  /// کسر خودکار موجودی با ثبت فاکتور و مصرف مواد پروژه (پیش‌فرض روشن).
  bool autoStockDeduction = true;
  List<String> customUnits = [];
  String defaultUnit = 'عدد';

  /// ثبت حضور با QR؛ مدیر می‌تواند خاموشش کند (پیش‌فرض روشن).
  bool qrAttendanceEnabled = true;

  /// تنظیمات مرحلهٔ ۶: عمومی، فاکتور و برچسب تگ‌های رنگی.
  AppSettings appSettings = const AppSettings();

  GeneralSettings get generalSettings => appSettings.general;
  InvoiceSettings get invoiceSettings => appSettings.invoice;
  DashboardSettings get dashboardSettings => appSettings.dashboard;

  static String newId() =>
      '${DateTime.now().microsecondsSinceEpoch}-${DateTime.now().hashCode & 0xffff}';

  Future<void> load() {
    // تلاش دوباره و بارگذاری آغازین هم‌زمان فقط یک بار خوانده می‌شوند.
    return _loadGuard.run('business-load', (generation) async {
      loadError = false;
      final revisionAtStart = _dataRevision;
      try {
        await _load(generation, revisionAtStart);
      } catch (_) {
        if (!_loadGuard.isCurrent(generation)) return;
        loaded = false;
        loadError = true;
        notifyListeners();
      }
    });
  }

  Future<void> _load(int generation, int revisionAtStart) async {
    final p = await SharedPreferences.getInstance();
    if (!_loadGuard.isCurrent(generation)) return;
    if (_dataRevision != revisionAtStart) {
      // حین خواندن، دادهٔ تازه ثبت شده؛ عکس قدیمی حافظه نباید آن را
      // بازنویسی کند. یک بار با وضعیت تازه دوباره خوانده می‌شود.
      await _loadGuard.run(
        'business-load',
        (next) => _load(next, _dataRevision),
        force: true,
      );
      return;
    }
    invoices = _decodeList(p.getString(_kInvoices), Invoice.fromJson)
      ..sort((a, b) => b.issuedAt.compareTo(a.issuedAt));
    attendance = _decodeList(
      p.getString(_kAttendance),
      AttendanceEntry.fromJson,
    )..sort((a, b) => b.checkIn.compareTo(a.checkIn));
    requests = _decodeList(p.getString(_kRequests), ShiftRequest.fromJson)
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    plan = SubscriptionPlan.fromKey(p.getString(_kPlan));
    trialStartedAt = DateTime.tryParse(p.getString(_kTrial) ?? '');
    final licRaw = p.getString(_kAnnualLicense);
    if (licRaw != null) {
      try {
        annualLicense = AnnualLicense.fromJson(
          Map<String, dynamic>.from(jsonDecode(licRaw) as Map),
        );
      } catch (_) {}
    }
    final aiRaw = p.getString(_kAi);
    if (aiRaw != null) {
      try {
        aiSettings = AiSettings.fromJson(
          Map<String, dynamic>.from(jsonDecode(aiRaw) as Map),
        );
      } catch (_) {}
    }
    final profileRaw = p.getString(_kProfile);
    if (profileRaw != null) {
      try {
        profile = BusinessProfile.fromJson(
          Map<String, dynamic>.from(jsonDecode(profileRaw) as Map),
        );
      } catch (_) {}
    }
    payrollAdjustments = {};
    for (final adj in _decodeList(
      p.getString(_kPayroll),
      PayrollAdjustment.fromJson,
    )) {
      payrollAdjustments[adj.employeeId] = adj;
    }
    customers = _decodeList(p.getString(_kCustomers), BizCustomer.fromJson)
      ..sort((a, b) => a.name.compareTo(b.name));
    projects = _decodeList(p.getString(_kProjects), BizProject.fromJson)
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    checks = _decodeList(p.getString(_kChecks), BizCheck.fromJson)
      ..sort((a, b) => a.dueAt.compareTo(b.dueAt));
    checkReminderDays = p.getInt(_kCheckReminderDays) ?? 3;
    quotations = _decodeList(p.getString(_kQuotations), Quotation.fromJson)
      ..sort((a, b) => b.issuedAt.compareTo(a.issuedAt));
    inventory = _decodeList(p.getString(_kInventory), InventoryItem.fromJson)
      ..sort((a, b) => a.name.compareTo(b.name));
    stockMovements = _decodeList(
      p.getString(_kStockMovements),
      StockMovement.fromJson,
    )..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    followUps = _decodeList(p.getString(_kFollowUps), CustomerFollowUp.fromJson)
      ..sort((a, b) => a.scheduledAt.compareTo(b.scheduledAt));
    productFolders = _decodeList(
      p.getString(_kProductFolders),
      ProductFolder.fromJson,
    )..sort((a, b) => a.name.compareTo(b.name));
    autoStockDeduction = p.getBool(_kAutoStockDeduction) ?? true;
    try {
      customUnits = ((jsonDecode(p.getString(_kCustomUnits) ?? '[]') as List)
          .map((e) => '$e')
          .where((e) => e.trim().isNotEmpty)
          .toList());
    } catch (_) {
      customUnits = [];
    }
    defaultUnit = p.getString(_kDefaultUnit) ?? 'عدد';
    qrAttendanceEnabled = p.getBool(_kQrAttendance) ?? true;
    final appSettingsRaw = p.getString(_kAppSettings);
    if (appSettingsRaw != null) {
      try {
        appSettings = AppSettings.fromJson(
          Map<String, dynamic>.from(jsonDecode(appSettingsRaw) as Map),
        );
      } catch (_) {}
    }
    backupSchedule = BackupSchedule.fromKey(p.getString(_kBackupSchedule));
    backupRetentionCount = (p.getInt(_kBackupRetention) ?? 10).clamp(3, 50);
    lastBackupAt = DateTime.tryParse(p.getString(_kLastBackup) ?? '');
    // دادهٔ اصلی آماده است؛ خواندن کلید API نباید بازشدن پیشخوان را
    // معطل کند. نتیجه‌اش جداگانه و فقط اگر هنوز تازه باشد اعمال می‌شود.
    loaded = true;
    notifyListeners();
    unawaited(_loadApiKey(generation, _dataRevision));
  }

  Future<void> _loadApiKey(int generation, int revisionAtStart) async {
    bool loadedHasApiKey;
    try {
      loadedHasApiKey =
          (await _secure.read(key: _kApiKey))?.isNotEmpty ?? false;
    } catch (_) {
      loadedHasApiKey = false;
    }
    if (!_loadGuard.isCurrent(generation)) return;
    // اگر حین خواندن کلید، تنظیمات عوض شده باشد مقدار تازه حفظ می‌شود.
    if (_dataRevision != revisionAtStart) return;
    if (hasApiKey == loadedHasApiKey) return;
    hasApiKey = loadedHasApiKey;
    notifyListeners();
  }

  List<T> _decodeList<T>(
    String? raw,
    T Function(Map<String, dynamic>) fromJson,
  ) {
    if (raw == null || raw.isEmpty) return [];
    try {
      return (jsonDecode(raw) as List)
          .map((e) => fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> _save(String key, Object? value) async {
    final p = await SharedPreferences.getInstance();
    if (value == null) {
      await p.remove(key);
    } else if (value is String) {
      await p.setString(key, value);
    }
  }

  /// ذخیرهٔ محلی اول؛ اگر اتصال ابری تنظیم شده باشد رکوردها در صف
  /// آفلاین همگام‌سازی هم ثبت می‌شوند. در حالت محلی هیچ کاری نمی‌کند.
  Future<void> _persistAndSync(
    String key,
    List<Map<String, dynamic>> records,
    SyncCollection collection,
  ) async {
    await _save(key, jsonEncode(records));
    if (!SupabaseConfigStore.instance.hasConfig) return;
    for (final record in records) {
      unawaited(SyncService.instance.enqueueUpsert(collection, record));
    }
  }

  Future<void> _persistInvoices() => _persistAndSync(
    _kInvoices,
    invoices.map((e) => e.toJson()).toList(),
    SyncCollection.invoices,
  );
  Future<void> _persistAttendance() => _persistAndSync(
    _kAttendance,
    attendance.map((e) => e.toJson()).toList(),
    SyncCollection.attendance,
  );
  Future<void> _persistRequests() =>
      _save(_kRequests, jsonEncode(requests.map((e) => e.toJson()).toList()));
  Future<void> _persistPayroll() => _save(
    _kPayroll,
    jsonEncode(payrollAdjustments.values.map((e) => e.toJson()).toList()),
  );
  Future<void> _persistCustomers() => _persistAndSync(
    _kCustomers,
    customers.map((e) => e.toJson()).toList(),
    SyncCollection.customers,
  );
  Future<void> _persistProjects() => _persistAndSync(
    _kProjects,
    projects.map((e) => e.toJson()).toList(),
    SyncCollection.projects,
  );
  Future<void> _persistChecks() => _persistAndSync(
    _kChecks,
    checks.map((e) => e.toJson()).toList(),
    SyncCollection.checks,
  );
  Future<void> _persistQuotations() => _persistAndSync(
    _kQuotations,
    quotations.map((e) => e.toJson()).toList(),
    SyncCollection.quotations,
  );
  Future<void> _persistInventory() => _persistAndSync(
    _kInventory,
    inventory.map((e) => e.toJson()).toList(),
    SyncCollection.inventory,
  );
  Future<void> _persistFollowUps() =>
      _save(_kFollowUps, jsonEncode(followUps.map((e) => e.toJson()).toList()));
  Future<void> _persistMovements() => _save(
    _kStockMovements,
    jsonEncode(stockMovements.map((e) => e.toJson()).toList()),
  );
  Future<void> _persistProductFolders() => _save(
    _kProductFolders,
    jsonEncode(productFolders.map((e) => e.toJson()).toList()),
  );

  // ---------------------------------------------------------- اشتراک و دسترسی
  static const int trialDays = 14;

  bool get isTrialActive {
    final start = trialStartedAt;
    if (start == null) return false;
    return DateTime.now().difference(start).inDays < trialDays;
  }

  int get trialDaysLeft {
    final start = trialStartedAt;
    if (start == null) return 0;
    final left = trialDays - DateTime.now().difference(start).inDays;
    return left < 0 ? 0 : left;
  }

  bool get licenseActive => annualLicense.isActive;
  bool get aiAllowed => true;
  bool get reportsAllowed => true;
  bool get aiReady => aiAllowed && aiSettings.enabled;

  Future<void> _persistLicense() =>
      _save(_kAnnualLicense, jsonEncode(annualLicense.toJson()));

  Future<void> setAnnualPrice(int price) async {
    if (price <= 0) return;
    annualLicense = annualLicense.copyWith(annualPrice: price);
    await _persistLicense();
    notifyListeners();
  }

  /// فعال‌سازی محلی/پس از تأیید RPC: یک سال، دستگاه فعلی ثبت می‌شود.
  /// اگر دو دستگاه پر باشد و این دستگاه جدید باشد، پیام فارسی برمی‌گردد.
  Future<String?> activateAnnualLicense({
    required String key,
    required LicenseDevice currentDevice,
    DateTime? expiresAt,
  }) async {
    final devices = [...annualLicense.devices];
    final exists = devices.any((d) => d.id == currentDevice.id);
    if (!exists && devices.length >= AnnualLicense.maxDevices) {
      return 'این لایسنس روی دو دستگاه فعال است؛ برای اتصال دستگاه سوم، اول یکی از دستگاه‌ها را قطع کنید.';
    }
    if (!exists) devices.add(currentDevice.copyWith(isCurrent: true));
    final now = DateTime.now();
    final masked = key.length <= 6
        ? '••••'
        : '${key.substring(0, 3)}••••${key.substring(key.length - 3)}';
    annualLicense = annualLicense.copyWith(
      keyMasked: masked,
      activatedAt: annualLicense.activatedAt ?? now,
      expiresAt:
          expiresAt ??
          now.add(const Duration(days: AnnualLicense.durationDays)),
      devices: [
        for (final d in devices)
          d.copyWith(isCurrent: d.id == currentDevice.id),
      ],
      lastValidatedAt: now,
    );
    await _persistLicense();
    notifyListeners();
    return null;
  }

  Future<String?> addLicenseDevice(LicenseDevice device) async {
    if (annualLicense.devices.any((d) => d.id == device.id)) return null;
    if (annualLicense.devices.length >= AnnualLicense.maxDevices) {
      return 'این لایسنس روی دو دستگاه فعال است؛ دستگاه سوم قابل اتصال نیست. اول یکی از دستگاه‌ها را قطع کنید.';
    }
    annualLicense = annualLicense.copyWith(
      devices: [...annualLicense.devices, device],
    );
    await _persistLicense();
    notifyListeners();
    return null;
  }

  Future<void> disconnectLicenseDevice(String id) async {
    annualLicense = annualLicense.copyWith(
      devices: annualLicense.devices.where((d) => d.id != id).toList(),
    );
    await _persistLicense();
    notifyListeners();
  }

  Future<void> setPlan(SubscriptionPlan value) async {
    plan = value;
    await _save(_kPlan, value.name);
    notifyListeners();
  }

  Future<void> startTrial() async {
    if (trialStartedAt != null) return;
    trialStartedAt = DateTime.now();
    await _save(_kTrial, trialStartedAt!.toIso8601String());
    notifyListeners();
  }

  // ---------------------------------------------------------- پروفایل کسب‌وکار
  Future<void> updateProfile(BusinessProfile value) async {
    profile = value;
    await _save(_kProfile, jsonEncode(value.toJson()));
    notifyListeners();
  }

  // ---------------------------------------------------------- فاکتورها
  String nextInvoiceNumber() {
    var max = 1000;
    for (final inv in invoices) {
      final n = int.tryParse(inv.number.replaceAll(RegExp(r'[^0-9]'), ''));
      if (n != null && n >= max) max = n + 1;
    }
    return '$max';
  }

  /// شماره فاکتور تکراری است؟ (بدون در نظر گرفتن خود فاکتور در ویرایش)
  bool invoiceNumberExists(String number, {String? excludeId}) {
    final normalized = number.trim();
    return invoices.any(
      (inv) => inv.id != excludeId && inv.number.trim() == normalized,
    );
  }

  Invoice? invoiceById(String id) {
    for (final inv in invoices) {
      if (inv.id == id) return inv;
    }
    return null;
  }

  Future<void> addInvoice(Invoice invoice) async {
    invoices = [invoice, ...invoices];
    await _persistInvoices();
    await _applyStockDelta(
      oldQty: const {},
      newQty: _invoiceStockQty(invoice),
      reference: 'فاکتور ${invoice.number}',
      outType: StockMovementType.sale,
    );
    notifyListeners();
  }

  Future<void> updateInvoice(Invoice invoice) async {
    final i = invoices.indexWhere((e) => e.id == invoice.id);
    final old = i < 0 ? null : invoices[i];
    if (i < 0) {
      invoices = [invoice, ...invoices];
    } else {
      invoices = [...invoices]..[i] = invoice;
    }
    await _persistInvoices();
    await _applyStockDelta(
      oldQty: _invoiceStockQty(old),
      newQty: _invoiceStockQty(invoice),
      reference: 'فاکتور ${invoice.number}',
      outType: StockMovementType.sale,
    );
    notifyListeners();
  }

  Map<String, double> _invoiceStockQty(Invoice? invoice) {
    final map = <String, double>{};
    // پیش‌نویس از انبار کسر نمی‌شود؛ با قطعی‌شدن فاکتور کسر اعمال می‌شود.
    if (invoice == null || invoice.status == InvoiceStatus.draft) return map;
    for (final item in invoice.items) {
      final id = item.inventoryItemId;
      if (id != null) map[id] = (map[id] ?? 0) + item.qty;
    }
    return map;
  }

  Map<String, double> _projectStockQty(BizProject? project) {
    final map = <String, double>{};
    if (project == null) return map;
    for (final m in project.materials) {
      final id = m.inventoryItemId;
      if (id != null) {
        map[id] = (map[id] ?? 0) + m.qty * (1 + m.wastePercent / 100);
      }
    }
    return map;
  }

  /// کسر/برگشت موجودی بر اساس اختلاف مقدار قبلی و جدید.
  /// با خاموش بودن «کسر خودکار موجودی» هیچ تغییری اعمال نمی‌شود.
  Future<void> _applyStockDelta({
    required Map<String, double> oldQty,
    required Map<String, double> newQty,
    required String reference,
    required StockMovementType outType,
  }) async {
    if (!autoStockDeduction) return;
    final ids = {...oldQty.keys, ...newQty.keys};
    var changed = false;
    for (final id in ids) {
      final delta = (newQty[id] ?? 0) - (oldQty[id] ?? 0);
      if (delta == 0) continue;
      final index = inventory.indexWhere((e) => e.id == id);
      if (index < 0) continue;
      final item = inventory[index];
      final balance = item.stockQty - delta;
      inventory = [...inventory]..[index] = item.copyWith(stockQty: balance);
      stockMovements = [
        StockMovement(
          id: newId(),
          itemId: id,
          itemName: item.name,
          type: delta > 0 ? outType : StockMovementType.inStock,
          qty: delta.abs(),
          reference: reference,
          note: delta > 0 ? 'کسر خودکار موجودی' : 'برگشت موجودی',
          unit: item.unit,
          balanceAfter: balance,
        ),
        ...stockMovements,
      ];
      changed = true;
    }
    if (changed) {
      await _persistInventory();
      await _persistMovements();
    }
  }

  Future<void> deleteInvoice(String id) async {
    final old = invoiceById(id);
    invoices = invoices.where((e) => e.id != id).toList();
    await _persistInvoices();
    if (old != null) {
      await _applyStockDelta(
        oldQty: _invoiceStockQty(old),
        newQty: const {},
        reference: 'حذف فاکتور ${old.number}',
        outType: StockMovementType.sale,
      );
    }
    notifyListeners();
  }

  Future<Invoice> duplicateInvoice(String id) async {
    final src = invoiceById(id)!;
    final copy = Invoice(
      id: newId(),
      number: nextInvoiceNumber(),
      customerName: src.customerName,
      customerPhone: src.customerPhone,
      customerAddress: src.customerAddress,
      customerNationalId: src.customerNationalId,
      staffId: src.staffId,
      customerId: src.customerId,
      staffName: src.staffName,
      items: src.items
          .map(
            (i) => InvoiceItem(
              id: newId(),
              name: i.name,
              qty: i.qty,
              unit: i.unit,
              unitPrice: i.unitPrice,
              discountPercent: i.discountPercent,
              taxPercent: i.taxPercent,
              inventoryItemId: i.inventoryItemId,
            ),
          )
          .toList(),
      totalDiscount: src.totalDiscount,
      shippingCost: src.shippingCost,
      notes: src.notes,
      paymentTerms: src.paymentTerms,
      status: InvoiceStatus.draft,
      issuedAt: DateTime.now(),
      letterhead: src.letterhead,
      title: src.title,
      tag: src.tag,
      taxPercent: src.taxPercent,
      roundingUnit: src.roundingUnit,
      totalDiscountPercent: src.totalDiscountPercent,
      isCashSale: src.isCashSale,
      settlementDays: src.settlementDays,
    );
    await addInvoice(copy);
    return copy;
  }

  Future<void> addPayment(String invoiceId, InvoicePayment payment) async {
    final inv = invoiceById(invoiceId);
    if (inv == null) return;
    final payments = [...inv.payments, payment];
    final paid = payments.fold<num>(0, (s, p) => s + p.amount);
    final status = paid >= inv.grandTotal && inv.grandTotal > 0
        ? InvoiceStatus.paid
        : InvoiceStatus.partial;
    await updateInvoice(inv.copyWith(payments: payments, status: status));
  }

  Future<void> removePayment(String invoiceId, String paymentId) async {
    final inv = invoiceById(invoiceId);
    if (inv == null) return;
    final payments = inv.payments.where((p) => p.id != paymentId).toList();
    final paid = payments.fold<num>(0, (s, p) => s + p.amount);
    final status = paid <= 0
        ? InvoiceStatus.unpaid
        : (paid >= inv.grandTotal ? InvoiceStatus.paid : InvoiceStatus.partial);
    await updateInvoice(inv.copyWith(payments: payments, status: status));
  }

  Future<void> markInvoicePaid(String invoiceId) async {
    final inv = invoiceById(invoiceId);
    if (inv == null || inv.remaining <= 0) return;
    await addPayment(
      invoiceId,
      InvoicePayment(
        id: newId(),
        amount: inv.remaining,
        date: DateTime.now(),
        method: 'تسویه کامل',
      ),
    );
  }

  num get totalSales => invoices.fold<num>(0, (s, i) => s + i.grandTotal);
  num get totalCollected => invoices.fold<num>(0, (s, i) => s + i.paidAmount);
  num get totalReceivable => invoices.fold<num>(0, (s, i) => s + i.remaining);

  /// فروش پرداخت‌شده منتسب به یک پرسنل (مبنای پورسانت).
  num paidSalesForStaff(String staffId) => invoices
      .where((i) => i.staffId == staffId)
      .fold<num>(0, (s, i) => s + i.paidAmount);

  num salesForStaff(String staffId) => invoices
      .where((i) => i.staffId == staffId)
      .fold<num>(0, (s, i) => s + i.grandTotal);

  /// فروش منتسب به پرسنل در ماه شمسی جاری (مبنای عملکرد ماه).
  num monthSalesForStaff(String staffId, {DateTime? inMonth}) {
    final ref = inMonth ?? DateTime.now();
    return invoices
        .where(
          (i) =>
              i.staffId == staffId &&
              i.issuedAt.year == ref.year &&
              i.issuedAt.month == ref.month,
        )
        .fold<num>(0, (s, i) => s + i.grandTotal);
  }

  Future<void> setQrAttendanceEnabled(bool value) async {
    qrAttendanceEnabled = value;
    final p = await SharedPreferences.getInstance();
    await p.setBool(_kQrAttendance, value);
    notifyListeners();
  }

  // ---------------------------------------------------------- تنظیمات (مرحلهٔ ۶)
  Future<void> updateAppSettings(AppSettings value) async {
    appSettings = value;
    await _save(_kAppSettings, jsonEncode(value.toJson()));
    notifyListeners();
  }

  Future<void> updateGeneralSettings(GeneralSettings value) =>
      updateAppSettings(appSettings.copyWith(general: value));

  Future<void> updateInvoiceSettings(InvoiceSettings value) =>
      updateAppSettings(appSettings.copyWith(invoice: value));

  Future<void> updateDashboardSettings(DashboardSettings value) =>
      updateAppSettings(appSettings.copyWith(dashboard: value));

  Future<void> updateTagLabels(TagLabelSettings value) =>
      updateAppSettings(appSettings.copyWith(tags: value));

  /// برچسب نمایشی تگ‌ها با احترام به برچسب سفارشی تنظیمات.
  String invoiceTagLabel(InvoiceTag tag) => appSettings.invoiceTagLabel(tag);
  String customerTagLabel(CustomerTag tag) => appSettings.customerTagLabel(tag);
  String followUpTagLabel(FollowUpTag tag) => appSettings.followUpTagLabel(tag);

  /// ماندهٔ حساب مشتریِ یک فاکتور برای چاپ؛ اگر مشتری ثبت‌شده‌ای نیست
  /// یا فاکتور هنوز در فهرست نیست، دست‌کم ماندهٔ خود فاکتور برگردانده می‌شود.
  num customerBalanceForInvoice(Invoice invoice) {
    if (invoice.customerId.isEmpty) return invoice.remaining;
    final balance = customerBalance(invoice.customerId);
    return balance > invoice.remaining ? balance : invoice.remaining;
  }

  /// بارکد کالاهای انبار برای ردیف‌های فاکتور (کلید: شناسهٔ کالای انبار).
  Map<String, String> itemBarcodesFor(Invoice invoice) {
    final result = <String, String>{};
    for (final item in invoice.items) {
      final inventoryId = item.inventoryItemId;
      if (inventoryId == null || result.containsKey(inventoryId)) continue;
      for (final stock in inventory) {
        if (stock.id == inventoryId && stock.displayBarcode.isNotEmpty) {
          result[inventoryId] = stock.displayBarcode;
          break;
        }
      }
    }
    return result;
  }

  // ---------------------------------------------------------- مرخصی
  List<ShiftRequest> leaveRequestsFor(String employeeId) => requests
      .where((r) => r.employeeId == employeeId && r.kind == RequestKind.leave)
      .toList();

  /// روزهای مرخصی با حقوق تأییدشده (استحقاقی + استعلاجی) در سال شمسی جاری؛
  /// همین روزها سهمیه سالانه را مصرف می‌کنند.
  num leaveUsedDays(String employeeId) {
    final year = JalaliDate.today().year;
    var days = 0;
    for (final r in leaveRequestsFor(employeeId)) {
      if (r.status != RequestStatus.approved ||
          (r.leaveType != LeaveType.annual && r.leaveType != LeaveType.sick)) {
        continue;
      }
      var day = JalaliDate.fromDateTime(r.date);
      final end = JalaliDate.fromDateTime(r.endDate ?? r.date);
      while (!day.isAfter(end)) {
        if (day.year == year) days++;
        day = day.addDays(1);
      }
    }
    return days;
  }

  num leaveBalanceDays(String employeeId) =>
      payrollFor(employeeId).annualLeaveQuotaDays - leaveUsedDays(employeeId);

  bool isOnApprovedLeave(String employeeId, DateTime day) => leaveRequestsFor(
    employeeId,
  ).any((r) => r.status == RequestStatus.approved && r.coversDay(day));

  num unpaidLeaveDaysInMonth(String employeeId, {DateTime? inMonth}) =>
      payrollResultFor(employeeId, inMonth: inMonth).unpaidLeaveDays;

  int overtimeMinutesInMonth(String employeeId, {DateTime? inMonth}) =>
      payrollResultFor(employeeId, inMonth: inMonth).overtimeMinutes;

  int lateMinutesInMonth(String employeeId, {DateTime? inMonth}) =>
      payrollResultFor(employeeId, inMonth: inMonth).lateMinutes;

  // ---------------------------------------------------------- مشتریان
  BizCustomer? customerById(String? id) {
    if (id == null) return null;
    for (final c in customers) {
      if (c.id == id) return c;
    }
    return null;
  }

  Future<void> addCustomer(BizCustomer customer) async {
    customers = [...customers, customer]
      ..sort((a, b) => a.name.compareTo(b.name));
    await _persistCustomers();
    notifyListeners();
  }

  Future<void> updateCustomer(BizCustomer customer) async {
    final i = customers.indexWhere((c) => c.id == customer.id);
    if (i < 0) {
      await addCustomer(customer);
      return;
    }
    customers = [...customers]..[i] = customer;
    await _persistCustomers();
    notifyListeners();
  }

  /// ایمپورت گروهی مشتری (مرحلهٔ ۸)؛ تکراری‌ها بر اساس انتخاب کاربر
  /// رد یا به‌روزرسانی می‌شوند. خروجی: (افزوده، به‌روزشده، ردشده).
  Future<(int, int, int)> importCustomers(
    List<BizCustomer> incoming, {
    required bool updateDuplicates,
  }) async {
    var added = 0, updated = 0, skipped = 0;
    final byKey = <String, BizCustomer>{
      for (final c in customers)
        customerDuplicateKey(c.name, c.phone, c.nationalId): c,
    };
    for (final item in incoming) {
      final key = customerDuplicateKey(item.name, item.phone, item.nationalId);
      final existing = byKey[key];
      if (existing == null) {
        customers = [...customers, item];
        byKey[key] = item;
        added++;
      } else if (updateDuplicates) {
        final merged = BizCustomer(
          id: existing.id,
          name: item.name,
          firstName: item.firstName,
          lastName: item.lastName,
          phone: item.phone.isNotEmpty ? item.phone : existing.phone,
          phone2: item.phone2.isNotEmpty ? item.phone2 : existing.phone2,
          gender: existing.gender,
          city: item.city.isNotEmpty ? item.city : existing.city,
          address: item.address.isNotEmpty ? item.address : existing.address,
          nationalId: item.nationalId.isNotEmpty
              ? item.nationalId
              : existing.nationalId,
          email: item.email.isNotEmpty ? item.email : existing.email,
          postalCode: item.postalCode.isNotEmpty
              ? item.postalCode
              : existing.postalCode,
          cardNumber: existing.cardNumber,
          accountNumber: existing.accountNumber,
          iban: existing.iban,
          tag: existing.tag,
          notes: item.notes.isNotEmpty ? item.notes : existing.notes,
          createdAt: existing.createdAt,
        );
        customers = [
          for (final c in customers) c.id == existing.id ? merged : c,
        ];
        byKey[key] = merged;
        updated++;
      } else {
        skipped++;
      }
    }
    customers = [...customers]..sort((a, b) => a.name.compareTo(b.name));
    await _persistCustomers();
    notifyListeners();
    return (added, updated, skipped);
  }

  /// حذف مشتری؛ فاکتورها باقی می‌مانند ولی پیوند مشتری‌شان برداشته می‌شود.
  Future<void> deleteCustomer(String id) async {
    customers = customers.where((c) => c.id != id).toList();
    invoices = invoices
        .map(
          (inv) =>
              inv.customerId == id ? inv.copyWith(clearCustomer: true) : inv,
        )
        .toList();
    await _persistCustomers();
    await _persistInvoices();
    notifyListeners();
  }

  List<Invoice> invoicesForCustomer(String customerId) {
    final customer = customerById(customerId);
    return invoices
        .where(
          (inv) =>
              inv.customerId == customerId ||
              (inv.customerId.isEmpty &&
                  customer != null &&
                  inv.customerName == customer.name),
        )
        .toList()
      ..sort((a, b) => b.issuedAt.compareTo(a.issuedAt));
  }

  num customerTotalPurchased(String customerId) =>
      invoicesForCustomer(customerId).fold<num>(0, (s, i) => s + i.grandTotal);

  num customerBalance(String customerId) =>
      invoicesForCustomer(customerId).fold<num>(0, (s, i) => s + i.remaining);

  DateTime? customerLastVisit(String customerId) {
    final list = invoicesForCustomer(customerId);
    return list.isEmpty ? null : list.first.issuedAt;
  }

  /// پیگیری‌های یک مشتری (با شناسه یا نام ثبت‌شده).
  List<CustomerFollowUp> followUpsForCustomer(String customerId) {
    final customer = customerById(customerId);
    return followUps
        .where(
          (f) =>
              f.customerId == customerId ||
              (f.customerId == null &&
                  customer != null &&
                  f.customerName == customer.name),
        )
        .toList()
      ..sort((a, b) => b.scheduledAt.compareTo(a.scheduledAt));
  }

  /// چک‌های دریافتی/پرداختی یک مشتری.
  List<BizCheck> checksForCustomer(String customerId) {
    final customer = customerById(customerId);
    return checks
        .where(
          (c) =>
              c.customerId == customerId ||
              (c.customerId == null &&
                  customer != null &&
                  c.customerName == customer.name),
        )
        .toList()
      ..sort((a, b) => b.dueAt.compareTo(a.dueAt));
  }

  /// تعداد مشتریان بدهکار (مانده مثبت).
  int get debtorCustomersCount =>
      customers.where((c) => customerBalance(c.id) > 0).length;

  // ---------------------------------------------------------- حضور و غیاب
  List<AttendanceEntry> entriesForDay(DateTime day) => attendance
      .where(
        (e) =>
            e.checkIn.year == day.year &&
            e.checkIn.month == day.month &&
            e.checkIn.day == day.day,
      )
      .toList();

  List<AttendanceEntry> get todayEntries => entriesForDay(DateTime.now());

  AttendanceEntry? openEntryFor(String employeeId) {
    for (final e in attendance) {
      if (e.employeeId == employeeId && e.isOpen) return e;
    }
    return null;
  }

  Future<AttendanceEntry> checkIn({
    required String employeeId,
    required String employeeName,
    required int expectedStartMinutes,
    required int expectedEndMinutes,
    String method = 'دستی',
    DateTime? at,
  }) async {
    final entry = AttendanceEntry(
      id: newId(),
      employeeId: employeeId,
      employeeName: employeeName,
      checkIn: at ?? DateTime.now(),
      expectedStartMinutes: expectedStartMinutes,
      expectedEndMinutes: expectedEndMinutes,
      method: method,
    );
    attendance = [entry, ...attendance];
    await _persistAttendance();
    notifyListeners();
    return entry;
  }

  Future<AttendanceEntry?> checkOut(String employeeId, {DateTime? at}) async {
    final open = openEntryFor(employeeId);
    if (open == null) return null;
    final closed = open.copyWith(checkOut: at ?? DateTime.now());
    attendance = attendance.map((e) => e.id == open.id ? closed : e).toList();
    await _persistAttendance();
    notifyListeners();
    return closed;
  }

  Future<void> deleteAttendance(String id) async {
    attendance = attendance.where((e) => e.id != id).toList();
    await _persistAttendance();
    notifyListeners();
  }

  // ---------------------------------------------------------- درخواست‌ها
  List<ShiftRequest> get pendingRequests =>
      requests.where((r) => r.status == RequestStatus.pending).toList();

  Future<void> addRequest(ShiftRequest request) async {
    requests = [request, ...requests];
    await _persistRequests();
    notifyListeners();
  }

  Future<void> setRequestStatus(String id, RequestStatus status) async {
    requests = requests
        .map((r) => r.id == id ? r.copyWith(status: status) : r)
        .toList();
    await _persistRequests();
    notifyListeners();
  }

  Future<void> deleteRequest(String id) async {
    requests = requests.where((r) => r.id != id).toList();
    await _persistRequests();
    notifyListeners();
  }

  // ---------------------------------------------------------- حقوق و پورسانت
  PayrollAdjustment payrollFor(String employeeId) =>
      payrollAdjustments[employeeId] ??
      PayrollAdjustment(employeeId: employeeId);

  Future<void> setPayrollAdjustment(PayrollAdjustment adjustment) async {
    payrollAdjustments = {
      ...payrollAdjustments,
      adjustment.employeeId: adjustment,
    };
    await _persistPayroll();
    notifyListeners();
  }

  PayrollResult calcPayroll({
    required num baseSalary,
    required num commissionRatePercent,
    required num sales,
    num bonus = 0,
    num deductions = 0,
  }) {
    final commission = sales * commissionRatePercent / 100;
    return PayrollResult(
      baseSalary: baseSalary,
      sales: sales,
      commission: commission,
      bonus: bonus,
      deductions: deductions,
      net: baseSalary + commission + bonus - deductions,
    );
  }

  /// حقوق ماه شمسی جاری با اثر کامل حضور و غیاب و مرخصی.
  ///
  /// [workWeekdays] روزهای کاری هفته طبق شیفت پرسنل است (۰=شنبه تا ۶=جمعه)؛
  /// بدون آن غیبت قابل تشخیص نیست و فقط مرخصی/تأخیر/اضافه‌کاری اثر می‌گذارد.
  PayrollResult payrollResultFor(
    String employeeId, {
    num extraSales = 0,
    Set<int> workWeekdays = const {},
    DateTime? inMonth,
    DateTime? asOf,
  }) {
    return PayrollAttendanceCalculator.calculate(
      adjustment: payrollFor(employeeId),
      sales: paidSalesForStaff(employeeId) + extraSales,
      attendance: attendance,
      requests: requests,
      workWeekdays: workWeekdays,
      inMonth: inMonth,
      asOf: asOf,
    );
  }

  // ---------------------------------------------------------- هوش مصنوعی
  Future<void> setAiSettings(AiSettings value) async {
    aiSettings = value;
    await _save(_kAi, jsonEncode(value.toJson()));
    notifyListeners();
  }

  Future<void> saveApiKey(String key) async {
    if (key.trim().isEmpty) {
      await _secure.delete(key: _kApiKey);
      hasApiKey = false;
    } else {
      await _secure.write(key: _kApiKey, value: key.trim());
      hasApiKey = true;
    }
    notifyListeners();
  }

  Future<String?> readApiKey() async {
    try {
      return await _secure
          .read(key: _kApiKey)
          .timeout(const Duration(seconds: 2));
    } catch (_) {
      return null;
    }
  }

  // ---------------------------------------------------------- پشتیبان‌گیری
  Future<void> setBackupSchedule(BackupSchedule value) async {
    backupSchedule = value;
    await _save(_kBackupSchedule, value.name);
    notifyListeners();
  }

  Future<void> setBackupRetentionCount(int value) async {
    backupRetentionCount = value.clamp(3, 50);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_kBackupRetention, backupRetentionCount);
    notifyListeners();
  }

  Future<void> markBackupDone([DateTime? at]) async {
    lastBackupAt = at ?? DateTime.now();
    await _save(_kLastBackup, lastBackupAt!.toIso8601String());
    notifyListeners();
  }

  bool get backupDue {
    if (backupSchedule == BackupSchedule.off) return false;
    final last = lastBackupAt;
    if (last == null) return true;
    final days = backupSchedule == BackupSchedule.daily ? 1 : 7;
    return DateTime.now().difference(last).inDays >= days;
  }

  Map<String, dynamic> exportData() => {
    'invoices': invoices.map((e) => e.toJson()).toList(),
    'attendance': attendance.map((e) => e.toJson()).toList(),
    'requests': requests.map((e) => e.toJson()).toList(),
    'subscription': {
      'plan': plan.name,
      'trialStartedAt': trialStartedAt?.toIso8601String(),
      'annualLicense': annualLicense.toJson(),
    },
    'businessProfile': profile.toJson(),
    'customers': customers.map((e) => e.toJson()).toList(),
    'projects': projects.map((e) => e.toJson()).toList(),
    'checks': checks.map((e) => e.toJson()).toList(),
    'followUps': followUps.map((e) => e.toJson()).toList(),
    'inventory': inventory.map((e) => e.toJson()).toList(),
    'stockMovements': stockMovements.map((e) => e.toJson()).toList(),
    'productFolders': productFolders.map((e) => e.toJson()).toList(),
    'quotations': quotations.map((e) => e.toJson()).toList(),
    'payrollAdjustments': payrollAdjustments.values
        .map((e) => e.toJson())
        .toList(),
    'settings': {
      'ai': aiSettings.toJson(),
      'backupSchedule': backupSchedule.name,
      'backupRetentionCount': backupRetentionCount,
      'checkReminderDays': checkReminderDays,
      'autoStockDeduction': autoStockDeduction,
      'customUnits': customUnits,
      'defaultUnit': defaultUnit,
      'appSettings': appSettings.toJson(),
      'qrAttendanceEnabled': qrAttendanceEnabled,
      'lastBackupAt': lastBackupAt?.toIso8601String(),
    },
  };

  String exportJson() => jsonEncode(BackupIntegrity.wrap(exportData()));

  /// اعتبارسنجی و خلاصهٔ فایل پشتیبان بدون تغییر دادهٔ فعلی؛
  /// رابط کاربری پیش از تأیید بازیابی این خلاصه را نشان می‌دهد.
  BackupSummary inspectBackup(String raw) => BackupIntegrity.inspect(raw);

  /// بازیابی از JSON پشتیبان؛ داده فعلی جایگزین می‌شود. کلید API دست‌نخورده می‌ماند.
  Future<void> importJson(String raw) async {
    // چک‌سام و مانیفست پیش از هر تغییری بررسی می‌شود.
    BackupIntegrity.inspect(raw);
    final decoded = jsonDecode(raw);
    if (decoded is! Map) {
      throw const FormatException('فایل پشتیبان معتبر نیست.');
    }
    final root = Map<String, dynamic>.from(decoded);
    final data = root['data'] is Map
        ? Map<String, dynamic>.from(root['data'] as Map)
        : root;
    if (!data.containsKey('invoices') && !data.containsKey('businessProfile')) {
      throw const FormatException('ساختار فایل پشتیبان شناخته نشد.');
    }
    List<T> list<T>(String key, T Function(Map<String, dynamic>) f) =>
        ((data[key] as List?) ?? const [])
            .map((e) => f(Map<String, dynamic>.from(e as Map)))
            .toList();

    invoices = list('invoices', Invoice.fromJson);
    attendance = list('attendance', AttendanceEntry.fromJson);
    requests = list('requests', ShiftRequest.fromJson);
    final sub = data['subscription'] is Map
        ? Map<String, dynamic>.from(data['subscription'] as Map)
        : const <String, dynamic>{};
    plan = SubscriptionPlan.fromKey(sub['plan'] as String?);
    trialStartedAt = DateTime.tryParse(sub['trialStartedAt'] as String? ?? '');
    if (sub['annualLicense'] is Map)
      annualLicense = AnnualLicense.fromJson(
        Map<String, dynamic>.from(sub['annualLicense'] as Map),
      );
    if (data['businessProfile'] is Map) {
      profile = BusinessProfile.fromJson(
        Map<String, dynamic>.from(data['businessProfile'] as Map),
      );
    }
    customers = list('customers', BizCustomer.fromJson);
    projects = list('projects', BizProject.fromJson);
    checks = list('checks', BizCheck.fromJson);
    quotations = list('quotations', Quotation.fromJson);
    inventory = list('inventory', InventoryItem.fromJson);
    stockMovements = list('stockMovements', StockMovement.fromJson);
    followUps = list('followUps', CustomerFollowUp.fromJson);
    productFolders = list('productFolders', ProductFolder.fromJson);
    payrollAdjustments = {
      for (final a in list('payrollAdjustments', PayrollAdjustment.fromJson))
        a.employeeId: a,
    };
    final settings = data['settings'] is Map
        ? Map<String, dynamic>.from(data['settings'] as Map)
        : const <String, dynamic>{};
    if (settings['ai'] is Map) {
      aiSettings = AiSettings.fromJson(
        Map<String, dynamic>.from(settings['ai'] as Map),
      );
    }
    backupSchedule = BackupSchedule.fromKey(
      settings['backupSchedule'] as String?,
    );
    backupRetentionCount = ((settings['backupRetentionCount'] as num?) ?? 10)
        .toInt()
        .clamp(3, 50);
    checkReminderDays = (settings['checkReminderDays'] as num?)?.toInt() ?? 3;
    autoStockDeduction = settings['autoStockDeduction'] as bool? ?? true;
    customUnits = ((settings['customUnits'] as List?) ?? const [])
        .map((e) => '$e')
        .where((e) => e.trim().isNotEmpty)
        .toList();
    defaultUnit = settings['defaultUnit'] as String? ?? 'عدد';
    if (settings['appSettings'] is Map) {
      appSettings = AppSettings.fromJson(
        Map<String, dynamic>.from(settings['appSettings'] as Map),
      );
    }
    qrAttendanceEnabled = settings['qrAttendanceEnabled'] as bool? ?? true;
    lastBackupAt = DateTime.tryParse(settings['lastBackupAt'] as String? ?? '');

    await _persistInvoices();
    await _persistAttendance();
    await _persistRequests();
    await _persistPayroll();
    await _persistCustomers();
    await _persistProjects();
    await _persistChecks();
    await _persistQuotations();
    await _persistInventory();
    await _persistMovements();
    await _persistFollowUps();
    await _persistProductFolders();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_kCheckReminderDays, checkReminderDays);
    await prefs.setBool(_kAutoStockDeduction, autoStockDeduction);
    await prefs.setString(_kCustomUnits, jsonEncode(customUnits));
    await prefs.setString(_kDefaultUnit, defaultUnit);
    await _save(_kPlan, plan.name);
    await _save(_kTrial, trialStartedAt?.toIso8601String());
    await _persistLicense();
    await _save(_kAi, jsonEncode(aiSettings.toJson()));
    await _save(_kProfile, jsonEncode(profile.toJson()));
    await _save(_kAppSettings, jsonEncode(appSettings.toJson()));
    await prefs.setBool(_kQrAttendance, qrAttendanceEnabled);
    await _save(_kBackupSchedule, backupSchedule.name);
    await prefs.setInt(_kBackupRetention, backupRetentionCount);
    await _save(_kLastBackup, lastBackupAt?.toIso8601String());
    notifyListeners();
  }

  // ---------------------------------------------------------- پروژه‌ها
  BizProject? projectById(String? id) {
    if (id == null) return null;
    for (final project in projects) {
      if (project.id == id) return project;
    }
    return null;
  }

  Future<void> addProject(BizProject project) async {
    projects = [project, ...projects];
    await _persistProjects();
    await _applyStockDelta(
      oldQty: const {},
      newQty: _projectStockQty(project),
      reference: 'پروژه ${project.name}',
      outType: StockMovementType.projectUse,
    );
    notifyListeners();
  }

  Future<void> updateProject(BizProject project) async {
    final i = projects.indexWhere((e) => e.id == project.id);
    final old = i < 0 ? null : projects[i];
    if (i < 0) {
      projects = [project, ...projects];
    } else {
      projects = [...projects]..[i] = project;
    }
    await _persistProjects();
    await _applyStockDelta(
      oldQty: _projectStockQty(old),
      newQty: _projectStockQty(project),
      reference: 'پروژه ${project.name}',
      outType: StockMovementType.projectUse,
    );
    notifyListeners();
  }

  Future<void> deleteProject(String id) async {
    final oldProject = projectById(id);
    projects = projects.where((e) => e.id != id).toList();
    invoices = invoices
        .map(
          (inv) => inv.projectId == id ? inv.copyWith(clearProject: true) : inv,
        )
        .toList();
    await _persistProjects();
    await _persistInvoices();
    if (oldProject != null) {
      await _applyStockDelta(
        oldQty: _projectStockQty(oldProject),
        newQty: const {},
        reference: 'حذف پروژه ${oldProject.name}',
        outType: StockMovementType.projectUse,
      );
    }
    notifyListeners();
  }

  List<Invoice> invoicesForProject(String projectId) =>
      invoices.where((i) => i.projectId == projectId).toList();

  ProjectFinance projectFinance(BizProject project) {
    final linked = invoicesForProject(project.id);
    return ProjectFinance(
      project: project,
      income: linked.fold<num>(0, (s, i) => s + i.grandTotal),
      collected: linked.fold<num>(0, (s, i) => s + i.paidAmount),
    );
  }

  /// رتبه‌بندی سود پروژه‌ها برای داشبورد/گزارش.
  List<ProjectFinance> get projectProfitRanking {
    final list = projects.map(projectFinance).toList()
      ..sort((a, b) => b.profit.compareTo(a.profit));
    return list;
  }

  num get totalProjectsProfit =>
      projectProfitRanking.fold<num>(0, (s, f) => s + f.profit);

  /// جمع‌های هیروی صفحه پروژه‌ها (همه پروژه‌ها، از فاکتورهای مرتبط).
  num get totalProjectsIncome =>
      projectProfitRanking.fold<num>(0, (s, f) => s + f.income);
  num get totalProjectsMaterialsCost =>
      projects.fold<num>(0, (s, p) => s + p.materialsCost);
  num get totalProjectsPersonnelCost =>
      projects.fold<num>(0, (s, p) => s + p.personnelCost);
  num get totalProjectsOtherCost =>
      projects.fold<num>(0, (s, p) => s + p.otherCost);
  int get activeProjectsCount =>
      projects.where((p) => p.status == ProjectStatus.active).length;

  /// ردیف‌های گزارش پروژه‌ها به ترتیب سود (رتبه‌بندی سود).
  ///
  /// فیلتر زمانی بر اساس تاریخ شروع پروژه اعمال می‌شود و جمع‌ها فقط
  /// پروژه‌های همان بازه را شامل می‌شوند.
  List<List<Object?>> rowsProjectsReport({
    ReportExportRange range = ReportExportRange.all,
    DateTime? now,
  }) {
    final dateRange = range.resolve(now: now);
    final ranking =
        projects
            .where((project) => dateRange.contains(project.startAt))
            .map(projectFinance)
            .toList()
          ..sort((a, b) => b.profit.compareTo(a.profit));
    final income = ranking.fold<num>(0, (sum, f) => sum + f.income);
    final materials = ranking.fold<num>(
      0,
      (sum, f) => sum + f.project.materialsCost,
    );
    final personnel = ranking.fold<num>(
      0,
      (sum, f) => sum + f.project.personnelCost,
    );
    final other = ranking.fold<num>(0, (sum, f) => sum + f.project.otherCost);
    final profit = ranking.fold<num>(0, (sum, f) => sum + f.profit);
    return [
      [
        'رتبه',
        'پروژه',
        'مشتری',
        'وضعیت',
        'درآمد فاکتورها',
        'مواد اولیه',
        'هزینه پرسنل',
        'هزینه‌های دیگر',
        'سود',
        'حاشیه سود٪',
      ],
      for (var i = 0; i < ranking.length; i++)
        [
          i + 1,
          ranking[i].project.name,
          ranking[i].project.customerName,
          ranking[i].project.status.label,
          ranking[i].income.round(),
          ranking[i].project.materialsCost.round(),
          ranking[i].project.personnelCost.round(),
          ranking[i].project.otherCost.round(),
          ranking[i].profit.round(),
          ranking[i].marginPercent.toStringAsFixed(1),
        ],
      [],
      [
        '',
        'جمع کل',
        '',
        '',
        income.round(),
        materials.round(),
        personnel.round(),
        other.round(),
        profit.round(),
        '',
      ],
    ];
  }

  String csvProjectsReport({
    ReportExportRange range = ReportExportRange.all,
    DateTime? now,
  }) => _csv(rowsProjectsReport(range: range, now: now));
  Uint8List xlsxProjectsReport({
    ReportExportRange range = ReportExportRange.all,
    DateTime? now,
  }) => buildXlsx(
    rowsProjectsReport(range: range, now: now),
    sheetName: 'پروژه‌ها',
  );

  String csvProject(BizProject project) {
    final f = projectFinance(project);
    return _csv([
      ['پروژه', project.name],
      ['مشتری', project.customerName],
      ['وضعیت', project.status.label],
      [],
      ['نوع', 'شرح', 'جزئیات', 'مبلغ'],
      for (final m in project.materials)
        [
          'مواد اولیه',
          m.name,
          '${m.qty} ${m.unit} × ${m.unitCost.round()} + ضایعات ${m.wastePercent}٪ (${m.supplier})',
          m.totalCost.round(),
        ],
      for (final c in project.staffCosts)
        [
          'هزینه پرسنل',
          c.staffName,
          'ساعت ${c.hours} / روز ${c.days} × ${c.rate.round()} + سهم حقوق ${c.salaryShare.round()} + پورسانت ${c.commission.round()}',
          c.totalCost.round(),
        ],
      for (final e in project.expenses)
        ['هزینه دیگر', e.title, e.note, e.amount.round()],
      for (final inv in invoicesForProject(project.id))
        [
          'درآمد (فاکتور)',
          inv.number,
          inv.customerName,
          inv.grandTotal.round(),
        ],
      [],
      ['جمع درآمد', '', '', f.income.round()],
      ['جمع هزینه', '', '', project.totalCost.round()],
      ['سود', '', '', f.profit.round()],
      ['حاشیه سود٪', '', '', f.marginPercent.toStringAsFixed(1)],
    ]);
  }

  // ---------------------------------------------------------- چک‌ها
  Future<void> addCheck(BizCheck check) async {
    checks = [...checks, check]..sort((a, b) => a.dueAt.compareTo(b.dueAt));
    await _persistChecks();
    notifyListeners();
  }

  Future<void> updateCheck(BizCheck check) async {
    final i = checks.indexWhere((c) => c.id == check.id);
    if (i < 0) {
      await addCheck(check);
      return;
    }
    checks = [...checks]..[i] = check;
    await _persistChecks();
    notifyListeners();
  }

  Future<void> setCheckStatus(String id, CheckStatus status) async {
    checks = checks
        .map((c) => c.id == id ? c.copyWith(status: status) : c)
        .toList();
    await _persistChecks();
    notifyListeners();
  }

  Future<void> deleteCheck(String id) async {
    checks = checks.where((c) => c.id != id).toList();
    await _persistChecks();
    notifyListeners();
  }

  Future<void> setCheckReminderDays(int days) async {
    checkReminderDays = days.clamp(0, 60);
    final p = await SharedPreferences.getInstance();
    await p.setInt(_kCheckReminderDays, checkReminderDays);
    notifyListeners();
  }

  /// چک‌های در انتظار با سررسید نزدیک/گذشته (مرکز اعلان درون‌برنامه‌ای).
  List<BizCheck> get upcomingChecks =>
      checks
          .where(
            (c) =>
                c.status == CheckStatus.pending &&
                c.daysUntilDue <= checkReminderDays,
          )
          .toList()
        ..sort((a, b) => a.dueAt.compareTo(b.dueAt));

  num get upcomingChecksTotal =>
      upcomingChecks.fold<num>(0, (s, c) => s + c.amount);

  /// چک‌های سررسیدگذشتهٔ در انتظار (قدیمی‌ترین اول).
  List<BizCheck> get overdueChecks =>
      checks.where((c) => c.isOverdue).toList()
        ..sort((a, b) => a.dueAt.compareTo(b.dueAt));
  num get overdueChecksTotal =>
      overdueChecks.fold<num>(0, (s, c) => s + c.amount);

  /// چک‌های در انتظار که در [days] روز آینده سررسید می‌شوند (بدون گذشته‌ها).
  List<BizCheck> checksDueWithin(int days) =>
      checks.where((c) => c.isDueWithin(days)).toList()
        ..sort((a, b) => a.dueAt.compareTo(b.dueAt));
  num get pendingReceivedChecksTotal => checks
      .where(
        (c) =>
            c.status == CheckStatus.pending &&
            c.direction == CheckDirection.received,
      )
      .fold<num>(0, (s, c) => s + c.amount);
  num get pendingIssuedChecksTotal => checks
      .where(
        (c) =>
            c.status == CheckStatus.pending &&
            c.direction == CheckDirection.issued,
      )
      .fold<num>(0, (s, c) => s + c.amount);

  // ---------------------------------------------------------- پیگیری مشتری‌ها
  /// پیگیری‌های باز ۱۴ روز آینده (از امروز) برای پیشخوان.
  List<CustomerFollowUp> get upcomingFollowUps {
    final now = DateTime.now();
    final start = DateTime(now.year, now.month, now.day);
    final end = start.add(const Duration(days: 14));
    return followUps
        .where(
          (f) =>
              f.status.isOpen &&
              !f.scheduledAt.isBefore(start) &&
              f.scheduledAt.isBefore(end),
        )
        .toList()
      ..sort((a, b) => a.scheduledAt.compareTo(b.scheduledAt));
  }

  /// فاکتورهای دارای سررسید و ماندهٔ پرداخت‌نشده (برای تقویم پیگیری روزانه).
  List<Invoice> get invoicesWithDueBalance =>
      invoices
          .where(
            (i) =>
                i.dueAt != null &&
                i.remaining > 0 &&
                i.status != InvoiceStatus.draft,
          )
          .toList()
        ..sort((a, b) => a.dueAt!.compareTo(b.dueAt!));

  /// آخرین پیگیری‌ها بر اساس تاریخ (جدیدترین اول).
  List<CustomerFollowUp> get latestFollowUps =>
      [...followUps]..sort((a, b) => b.scheduledAt.compareTo(a.scheduledAt));

  Future<void> addFollowUp(CustomerFollowUp followUp) async {
    followUps = [...followUps, followUp]
      ..sort((a, b) => a.scheduledAt.compareTo(b.scheduledAt));
    await _persistFollowUps();
    notifyListeners();
  }

  Future<void> updateFollowUp(CustomerFollowUp followUp) async {
    final i = followUps.indexWhere((f) => f.id == followUp.id);
    if (i < 0) {
      await addFollowUp(followUp);
      return;
    }
    followUps = [...followUps]
      ..[i] = followUp
      ..sort((a, b) => a.scheduledAt.compareTo(b.scheduledAt));
    await _persistFollowUps();
    notifyListeners();
  }

  Future<void> setFollowUpStatus(String id, FollowUpStatus status) async {
    followUps = followUps
        .map((f) => f.id == id ? f.copyWith(status: status) : f)
        .toList();
    await _persistFollowUps();
    notifyListeners();
  }

  Future<void> deleteFollowUp(String id) async {
    followUps = followUps.where((f) => f.id != id).toList();
    await _persistFollowUps();
    notifyListeners();
  }

  // ---------------------------------------------------------- پیش‌فاکتورها
  String nextQuotationNumber() {
    var max = 2000;
    for (final q in quotations) {
      final n = int.tryParse(q.number.replaceAll(RegExp(r'[^0-9]'), ''));
      if (n != null && n >= max) max = n + 1;
    }
    return '$max';
  }

  Quotation? quotationById(String id) {
    for (final q in quotations) {
      if (q.id == id) return q;
    }
    return null;
  }

  Future<void> addQuotation(Quotation quotation) async {
    quotations = [quotation, ...quotations];
    await _persistQuotations();
    notifyListeners();
  }

  Future<void> updateQuotation(Quotation quotation) async {
    final i = quotations.indexWhere((e) => e.id == quotation.id);
    if (i < 0) {
      await addQuotation(quotation);
      return;
    }
    quotations = [...quotations]..[i] = quotation;
    await _persistQuotations();
    notifyListeners();
  }

  Future<void> deleteQuotation(String id) async {
    quotations = quotations.where((e) => e.id != id).toList();
    await _persistQuotations();
    notifyListeners();
  }

  /// تبدیل پیش‌فاکتور به فاکتور زیر همان مشتری و پذیرفته‌شدن پیش‌فاکتور.
  Future<Invoice> convertQuotationToInvoice(String id) async {
    final q = quotationById(id)!;
    final invoice = Invoice(
      id: newId(),
      number: nextInvoiceNumber(),
      customerId: q.customerId,
      customerName: q.customerName,
      customerPhone: q.customerPhone,
      customerAddress: q.customerAddress,
      items: q.items
          .map(
            (i) => InvoiceItem(
              id: newId(),
              name: i.name,
              qty: i.qty,
              unit: i.unit,
              unitPrice: i.unitPrice,
              discountPercent: i.discountPercent,
              taxPercent: i.taxPercent,
              inventoryItemId: i.inventoryItemId,
            ),
          )
          .toList(),
      totalDiscount: q.totalDiscount,
      shippingCost: q.shippingCost,
      notes: q.notes,
      status: InvoiceStatus.unpaid,
      issuedAt: DateTime.now(),
      letterhead: q.letterhead,
    );
    await updateInvoice(invoice);
    await updateQuotation(
      q.copyWith(
        status: QuotationStatus.accepted,
        convertedInvoiceId: invoice.id,
      ),
    );
    return invoice;
  }

  // ---------------------------------------------------------- انبارداری
  InventoryItem? inventoryById(String? id) {
    if (id == null) return null;
    for (final item in inventory) {
      if (item.id == id) return item;
    }
    return null;
  }

  List<InventoryItem> get activeInventory =>
      inventory.where((e) => !e.archived).toList();
  List<InventoryItem> get archivedInventory =>
      inventory.where((e) => e.archived).toList();

  ProductFolder? folderById(String? id) {
    if (id == null) return null;
    for (final f in productFolders) {
      if (f.id == id) return f;
    }
    return null;
  }

  String folderName(String? id) => folderById(id)?.name ?? 'بدون پوشه';

  int productCountInFolder(String? folderId) =>
      inventory.where((e) => e.folderId == folderId).length;

  /// نام پوشه تکراری است؟ (بدون در نظر گرفتن خود پوشه در ویرایش)
  bool folderNameExists(String name, {String? excludeId}) => productFolders.any(
    (f) => f.id != excludeId && f.name.trim() == name.trim(),
  );

  Future<ProductFolder> addProductFolder(String name) async {
    final folder = ProductFolder(id: newId(), name: name.trim());
    productFolders = [...productFolders, folder]
      ..sort((a, b) => a.name.compareTo(b.name));
    await _persistProductFolders();
    notifyListeners();
    return folder;
  }

  Future<void> renameProductFolder(String id, String name) async {
    productFolders = [
      for (final f in productFolders)
        f.id == id ? f.copyWith(name: name.trim()) : f,
    ]..sort((a, b) => a.name.compareTo(b.name));
    await _persistProductFolders();
    notifyListeners();
  }

  /// حذف پوشه؛ کالاهای آن «بدون پوشه» می‌شوند و حذف نمی‌شوند.
  Future<void> deleteProductFolder(String id) async {
    productFolders = productFolders.where((f) => f.id != id).toList();
    inventory = [
      for (final e in inventory)
        e.folderId == id ? e.copyWith(clearFolder: true) : e,
    ];
    await _persistProductFolders();
    await _persistInventory();
    notifyListeners();
  }

  /// بارکد تکراری است؟ (بدون در نظر گرفتن خود کالا در ویرایش)
  bool barcodeExists(String barcode, {String? excludeId}) {
    final code = barcode.trim();
    if (code.isEmpty) return false;
    return inventory.any(
      (e) => e.id != excludeId && e.displayBarcode.trim() == code,
    );
  }

  Future<void> setProductArchived(String id, bool archived) async {
    inventory = [
      for (final e in inventory)
        e.id == id ? e.copyWith(archived: archived) : e,
    ];
    await _persistInventory();
    notifyListeners();
  }

  Future<void> addInventoryItem(InventoryItem item) async {
    inventory = [...inventory, item]..sort((a, b) => a.name.compareTo(b.name));
    if (item.stockQty != 0) {
      stockMovements = [
        StockMovement(
          id: newId(),
          itemId: item.id,
          itemName: item.name,
          type: StockMovementType.inStock,
          qty: item.stockQty,
          note: 'موجودی اولیه',
          unit: item.unit,
          balanceAfter: item.stockQty,
        ),
        ...stockMovements,
      ];
      await _persistMovements();
    }
    await _persistInventory();
    notifyListeners();
  }

  Future<void> updateInventoryItem(InventoryItem item) async {
    final i = inventory.indexWhere((e) => e.id == item.id);
    if (i < 0) {
      await addInventoryItem(item);
      return;
    }
    final old = inventory[i];
    inventory = [...inventory]..[i] = item;
    if (old.stockQty != item.stockQty) {
      stockMovements = [
        StockMovement(
          id: newId(),
          itemId: item.id,
          itemName: item.name,
          type: StockMovementType.adjustment,
          qty: (item.stockQty - old.stockQty).abs(),
          note: item.stockQty > old.stockQty
              ? 'تعدیل موجودی (افزایش دستی)'
              : 'تعدیل موجودی (کاهش دستی)',
          unit: item.unit,
          balanceAfter: item.stockQty,
        ),
        ...stockMovements,
      ];
      await _persistMovements();
    }
    await _persistInventory();
    notifyListeners();
  }

  /// ایمپورت گروهی کالا (مرحلهٔ ۸)؛ پوشهٔ نام‌برده در فایل اگر نباشد ساخته
  /// می‌شود و برای موجودی اولیه گردش ورود ثبت می‌شود.
  /// خروجی: (افزوده، به‌روزشده، ردشده).
  Future<(int, int, int)> importProducts(
    List<(InventoryItem, String folderName)> incoming, {
    required bool updateDuplicates,
  }) async {
    var added = 0, updated = 0, skipped = 0;
    final byKey = <String, InventoryItem>{
      for (final e in inventory)
        productDuplicateKey(e.name, e.displayBarcode): e,
    };
    final newMovements = <StockMovement>[];
    Future<String?> folderIdFor(String name) async {
      if (name.trim().isEmpty) return null;
      for (final f in productFolders) {
        if (f.name.trim() == name.trim()) return f.id;
      }
      final folder = await addProductFolder(name.trim());
      return folder.id;
    }

    for (final (raw, folderName) in incoming) {
      final key = productDuplicateKey(raw.name, raw.displayBarcode);
      final existing = byKey[key];
      if (existing != null && !updateDuplicates) {
        skipped++;
        continue;
      }
      final folderId = await folderIdFor(folderName);
      if (existing == null) {
        final item = raw.copyWith(folderId: folderId);
        inventory = [...inventory, item];
        byKey[key] = item;
        added++;
        if (item.stockQty != 0) {
          newMovements.add(
            StockMovement(
              id: newId(),
              itemId: item.id,
              itemName: item.name,
              type: StockMovementType.inStock,
              qty: item.stockQty,
              note: 'موجودی اولیه (ایمپورت اکسل)',
              unit: item.unit,
              balanceAfter: item.stockQty,
            ),
          );
        }
      } else {
        final item = existing.copyWith(
          name: raw.name,
          barcode: raw.barcode.isNotEmpty ? raw.barcode : existing.barcode,
          folderId: folderId ?? existing.folderId,
          description: raw.description.isNotEmpty
              ? raw.description
              : existing.description,
          unit: raw.unit,
          salePrice: raw.salePrice != 0 ? raw.salePrice : existing.salePrice,
          purchasePrice: raw.purchasePrice != 0
              ? raw.purchasePrice
              : existing.purchasePrice,
          minStock: raw.minStock,
        );
        inventory = [for (final e in inventory) e.id == existing.id ? item : e];
        byKey[key] = item;
        updated++;
      }
    }
    inventory = [...inventory]..sort((a, b) => a.name.compareTo(b.name));
    if (newMovements.isNotEmpty) {
      stockMovements = [...newMovements, ...stockMovements];
      await _persistMovements();
    }
    await _persistInventory();
    notifyListeners();
    return (added, updated, skipped);
  }

  Future<void> setAutoStockDeduction(bool value) async {
    autoStockDeduction = value;
    final p = await SharedPreferences.getInstance();
    await p.setBool(_kAutoStockDeduction, value);
    notifyListeners();
  }

  // ---------------------------------------------------------- واحدهای اندازه‌گیری
  /// همه واحدها: پیش‌فرض‌ها + سفارشی‌های کاربر (بدون تکرار).
  List<String> get units => [
    ...defaultMeasurementUnits,
    for (final u in customUnits)
      if (!defaultMeasurementUnits.contains(u)) u,
  ];

  bool isCustomUnit(String unit) =>
      customUnits.contains(unit) && !defaultMeasurementUnits.contains(unit);

  /// افزودن واحد سفارشی؛ خروجی متن خطای فارسی یا null در صورت موفقیت.
  Future<String?> addCustomUnit(String raw) async {
    final unit = raw.trim();
    if (unit.isEmpty) return 'نام واحد را وارد کنید.';
    if (units.contains(unit)) return 'واحد «$unit» از قبل وجود دارد.';
    customUnits = [...customUnits, unit];
    final p = await SharedPreferences.getInstance();
    await p.setString(_kCustomUnits, jsonEncode(customUnits));
    notifyListeners();
    return null;
  }

  Future<void> removeCustomUnit(String unit) async {
    customUnits = customUnits.where((u) => u != unit).toList();
    if (defaultUnit == unit) defaultUnit = 'عدد';
    final p = await SharedPreferences.getInstance();
    await p.setString(_kCustomUnits, jsonEncode(customUnits));
    await p.setString(_kDefaultUnit, defaultUnit);
    notifyListeners();
  }

  Future<void> setDefaultUnit(String unit) async {
    if (!units.contains(unit)) return;
    defaultUnit = unit;
    final p = await SharedPreferences.getInstance();
    await p.setString(_kDefaultUnit, unit);
    notifyListeners();
  }

  Future<void> deleteInventoryItem(String id) async {
    inventory = inventory.where((e) => e.id != id).toList();
    await _persistInventory();
    notifyListeners();
  }

  /// ورود/خروج/خرید دستی موجودی با ثبت گردش و ماندهٔ بعد از آن.
  /// خروجی false یعنی کالا پیدا نشد یا مقدار نامعتبر/بیش از موجودی است.
  Future<bool> adjustStock(
    String itemId, {
    required StockMovementType type,
    required double qty,
    String note = '',
    String reference = '',
  }) async {
    final index = inventory.indexWhere((e) => e.id == itemId);
    if (index < 0 || qty <= 0) return false;
    final item = inventory[index];
    if (type.isOut && qty > item.stockQty) return false;
    final delta = type.isOut ? -qty : qty;
    final balance = item.stockQty + delta;
    inventory = [...inventory]..[index] = item.copyWith(stockQty: balance);
    stockMovements = [
      StockMovement(
        id: newId(),
        itemId: itemId,
        itemName: item.name,
        type: type,
        qty: qty,
        note: note,
        reference: reference,
        unit: item.unit,
        balanceAfter: balance,
      ),
      ...stockMovements,
    ];
    await _persistInventory();
    await _persistMovements();
    notifyListeners();
    return true;
  }

  List<InventoryItem> get lowStockItems =>
      inventory.where((e) => e.isLowStock).toList();
  num get inventoryPurchaseValue =>
      activeInventory.fold<num>(0, (s, e) => s + e.purchaseValue);
  num get inventorySaleValue =>
      activeInventory.fold<num>(0, (s, e) => s + e.saleValue);
  double get totalStockQty =>
      activeInventory.fold<double>(0, (s, e) => s + e.stockQty);

  /// ارزش انبار به تفکیک پوشه (فقط کالاهای فعال).
  List<({String folder, int count, double qty, num purchase, num sale})>
  get folderValueRows {
    final rows =
        <({String folder, int count, double qty, num purchase, num sale})>[];
    final folderIds = <String?>[
      for (final f in productFolders) f.id,
      if (activeInventory.any((e) => e.folderId == null)) null,
    ];
    for (final folderId in folderIds) {
      final items = activeInventory
          .where((e) => e.folderId == folderId)
          .toList();
      if (items.isEmpty) continue;
      rows.add((
        folder: folderName(folderId),
        count: items.length,
        qty: items.fold<double>(0, (sum, e) => sum + e.stockQty),
        purchase: items.fold<num>(0, (sum, e) => sum + e.purchaseValue),
        sale: items.fold<num>(0, (sum, e) => sum + e.saleValue),
      ));
    }
    rows.sort((a, b) => b.purchase.compareTo(a.purchase));
    return rows;
  }

  /// ردیف‌های خروجی انبار.
  ///
  /// خود کالا تاریخ ساخت/ویرایش ندارد؛ در بازه‌های محدود، کالاهایی
  /// می‌آیند که در آن بازه گردش انبار ثبت‌شده دارند. موجودی و ارزش‌ها
  /// وضعیت فعلی کالا هستند، نه موجودی تاریخی پایان بازه.
  List<List<Object?>> rowsInventory({
    ReportExportRange range = ReportExportRange.all,
    DateTime? now,
  }) {
    final dateRange = range.resolve(now: now);
    final movedItemIds = range == ReportExportRange.all
        ? null
        : stockMovements
              .where((movement) => dateRange.contains(movement.createdAt))
              .map((movement) => movement.itemId)
              .toSet();
    final items = movedItemIds == null
        ? inventory
        : inventory.where((item) => movedItemIds.contains(item.id)).toList();
    final activeItems = items.where((item) => !item.archived);
    final purchaseValue = activeItems.fold<num>(
      0,
      (sum, item) => sum + item.purchaseValue,
    );
    final saleValue = activeItems.fold<num>(
      0,
      (sum, item) => sum + item.saleValue,
    );
    return [
      [
        'نام',
        'بارکد',
        'پوشه',
        'وضعیت',
        'موجودی',
        'واحد',
        'قیمت خرید',
        'قیمت پیش‌فرض فروش',
        'حداقل موجودی',
        'ارزش خرید',
        'ارزش فروش',
      ],
      for (final e in items)
        [
          e.name,
          e.displayBarcode,
          folderName(e.folderId),
          e.archived ? 'بایگانی' : 'فعال',
          e.stockQty,
          e.unit,
          e.purchasePrice.round(),
          e.salePrice.round(),
          e.minStock,
          e.purchaseValue.round(),
          e.saleValue.round(),
        ],
      [],
      [
        'جمع ارزش خرید (فعال)',
        '',
        '',
        '',
        '',
        '',
        '',
        '',
        '',
        purchaseValue.round(),
        '',
      ],
      [
        'جمع ارزش فروش (فعال)',
        '',
        '',
        '',
        '',
        '',
        '',
        '',
        '',
        '',
        saleValue.round(),
      ],
    ];
  }

  /// گزارش ارزش انبار: جمع به تفکیک پوشه + ارزش هر کالا.
  String csvInventoryValueReport() => _csv([
    ['گزارش ارزش انبار'],
    [],
    ['پوشه', 'تعداد کالا', 'مجموع موجودی', 'ارزش خرید', 'ارزش فروش'],
    for (final r in folderValueRows)
      [r.folder, r.count, r.qty, r.purchase.round(), r.sale.round()],
    [
      'جمع کل',
      activeInventory.length,
      totalStockQty,
      inventoryPurchaseValue.round(),
      inventorySaleValue.round(),
    ],
    [],
    ['کالا', 'پوشه', 'موجودی', 'واحد', 'ارزش خرید', 'ارزش فروش'],
    for (final e in [
      ...activeInventory,
    ]..sort((a, b) => b.purchaseValue.compareTo(a.purchaseValue)))
      [
        e.name,
        folderName(e.folderId),
        e.stockQty,
        e.unit,
        e.purchaseValue.round(),
        e.saleValue.round(),
      ],
  ]);

  // ---------------------------------------------------------- خروجی CSV
  static String _csvCell(Object? v) {
    final s = '${v ?? ''}';
    return s.contains(RegExp(r'[",\n]')) ? '"${s.replaceAll('"', '""')}"' : s;
  }

  static String _csv(List<List<Object?>> rows) =>
      '\uFEFF${rows.map((r) => r.map(_csvCell).join(',')).join('\n')}';

  List<List<Object?>> rowsInvoices({
    ReportExportRange range = ReportExportRange.all,
    DateTime? now,
  }) {
    final dateRange = range.resolve(now: now);
    return [
      [
        'شماره',
        'مشتری',
        'تلفن',
        'پرسنل',
        'تاریخ صدور',
        'سررسید',
        'وضعیت',
        'جمع کل',
        'پرداخت‌شده',
        'مانده',
      ],
      for (final i in invoices.where((i) => dateRange.contains(i.issuedAt)))
        [
          i.number,
          i.customerName,
          i.customerPhone,
          i.staffName,
          i.issuedAt.toIso8601String().substring(0, 10),
          i.dueAt?.toIso8601String().substring(0, 10) ?? '',
          i.effectiveStatus.label,
          i.grandTotal.round(),
          i.paidAmount.round(),
          i.remaining.round(),
        ],
    ];
  }

  List<List<Object?>> rowsAttendance({
    ReportExportRange range = ReportExportRange.all,
    DateTime? now,
  }) {
    final dateRange = range.resolve(now: now);
    return [
      [
        'پرسنل',
        'ورود',
        'خروج',
        'تأخیر (دقیقه)',
        'اضافه‌کاری (دقیقه)',
        'کارکرد (دقیقه)',
        'روش',
      ],
      for (final e in attendance.where((e) => dateRange.contains(e.checkIn)))
        [
          e.employeeName,
          e.checkIn.toIso8601String(),
          e.checkOut?.toIso8601String() ?? '',
          e.lateMinutes,
          e.overtimeMinutes,
          e.workedMinutes,
          e.method,
        ],
    ];
  }

  /// حقوق ذاتاً تجمیع ماه شمسی جاری است؛ بازه امروز/هفته/همه برای آن
  /// اعمال نمی‌شود تا عدد ماهانه با برچسب بازه دیگری صادر نشود.
  List<List<Object?>> rowsPayroll(
    List<({String id, String name, Set<int> workWeekdays})> employees,
  ) => [
    [
      'پرسنل',
      'حقوق پایه',
      'نرخ روزانه',
      'روز حضور',
      'روز غیبت',
      'کسر غیبت',
      'مرخصی با حقوق (روز)',
      'مرخصی مازاد بر سهمیه (روز)',
      'کسر مازاد مرخصی',
      'مرخصی بدون حقوق (روز)',
      'کسر مرخصی بدون حقوق',
      'مرخصی ساعتی (ساعت)',
      'کسر مرخصی ساعتی',
      'تأخیر (دقیقه)',
      'کسر تأخیر',
      'اضافه‌کاری (دقیقه)',
      'مبلغ اضافه‌کاری',
      'فروش پرداخت‌شده',
      'پورسانت',
      'پاداش',
      'کسورات دستی',
      'خالص پرداختی',
    ],
    for (final emp in employees)
      () {
        final r = payrollResultFor(emp.id, workWeekdays: emp.workWeekdays);
        return <Object?>[
          emp.name,
          r.baseSalary.round(),
          r.dailyRate.round(),
          r.presentDays,
          r.absentDays,
          r.absenceDeduction.round(),
          r.paidLeaveDays,
          r.paidLeaveExcessDays,
          r.paidLeaveExcessDeduction.round(),
          r.unpaidLeaveDays,
          r.unpaidLeaveDeduction.round(),
          r.hourlyLeaveHours,
          r.hourlyLeaveDeduction.round(),
          r.lateMinutes,
          r.lateDeduction.round(),
          r.overtimeMinutes,
          r.overtimePay.round(),
          r.sales.round(),
          r.commission.round(),
          r.bonus.round(),
          r.deductions.round(),
          r.net.round(),
        ];
      }(),
  ];

  String csvInventory({
    ReportExportRange range = ReportExportRange.all,
    DateTime? now,
  }) => _csv(rowsInventory(range: range, now: now));
  Uint8List xlsxInventory({
    ReportExportRange range = ReportExportRange.all,
    DateTime? now,
  }) => buildXlsx(
    rowsInventory(range: range, now: now),
    sheetName: 'انبار',
  );
  String csvInvoices({
    ReportExportRange range = ReportExportRange.all,
    DateTime? now,
  }) => _csv(rowsInvoices(range: range, now: now));
  Uint8List xlsxInvoices({
    ReportExportRange range = ReportExportRange.all,
    DateTime? now,
  }) => buildXlsx(
    rowsInvoices(range: range, now: now),
    sheetName: 'فاکتورها',
  );
  String csvAttendance({
    ReportExportRange range = ReportExportRange.all,
    DateTime? now,
  }) => _csv(rowsAttendance(range: range, now: now));
  Uint8List xlsxAttendance({
    ReportExportRange range = ReportExportRange.all,
    DateTime? now,
  }) => buildXlsx(
    rowsAttendance(range: range, now: now),
    sheetName: 'حضور و غیاب',
  );
  String csvPayroll(
    List<({String id, String name, Set<int> workWeekdays})> employees,
  ) => _csv(rowsPayroll(employees));
  Uint8List xlsxPayroll(
    List<({String id, String name, Set<int> workWeekdays})> employees,
  ) => buildXlsx(rowsPayroll(employees), sheetName: 'حقوق');
}
