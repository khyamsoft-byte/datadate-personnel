import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'supabase_config_store.dart';

/// مجموعه‌های قابل همگام‌سازی و جدول متناظر در Supabase.
enum SyncCollection {
  personnel('personnel', 'پرسنل'),
  attendance('attendance', 'حضور و غیاب'),
  shifts('shifts', 'شیفت‌ها'),
  invoices('invoices', 'فاکتورها'),
  payroll('payrolls', 'حقوق و دستمزد'),
  customers('customers', 'مشتری‌ها'),
  checks('checks', 'چک‌ها'),
  projects('projects', 'پروژه‌ها'),
  inventory('inventory_items', 'کالا و انبارداری'),
  quotations('quotations', 'پیش‌فاکتورها'),
  businessProfile('businesses', 'پروفایل کسب‌وکار');

  const SyncCollection(this.table, this.labelFa);
  final String table;
  final String labelFa;
}

/// یک تغییر در صف ارسال آفلاین.
class SyncQueueItem {
  SyncQueueItem({
    required this.id,
    required this.collection,
    required this.localId,
    required this.payload,
    required this.isDelete,
    required this.queuedAt,
    this.attempts = 0,
  });

  final String id;
  final SyncCollection collection;
  final String localId;
  final Map<String, dynamic> payload;
  final bool isDelete;
  final DateTime queuedAt;
  int attempts;

  Map<String, dynamic> toJson() => {
    'id': id,
    'collection': collection.name,
    'localId': localId,
    'payload': payload,
    'isDelete': isDelete,
    'queuedAt': queuedAt.toIso8601String(),
    'attempts': attempts,
  };

  static SyncQueueItem? fromJson(Map<String, dynamic> json) {
    final collection = SyncCollection.values
        .where((c) => c.name == json['collection'])
        .firstOrNull;
    if (collection == null) return null;
    return SyncQueueItem(
      id: json['id']?.toString() ?? '',
      collection: collection,
      localId: json['localId']?.toString() ?? '',
      payload: (json['payload'] as Map?)?.cast<String, dynamic>() ?? {},
      isDelete: json['isDelete'] == true,
      queuedAt:
          DateTime.tryParse(json['queuedAt']?.toString() ?? '') ??
          DateTime.now(),
      attempts: (json['attempts'] as num?)?.toInt() ?? 0,
    );
  }
}

/// نتیجه یک دور همگام‌سازی.
class SyncResult {
  const SyncResult({
    required this.pushed,
    required this.pulled,
    required this.failed,
    required this.messageFa,
  });

  final int pushed;
  final int pulled;
  final int failed;
  final String messageFa;
  bool get ok => failed == 0;
}

/// همگام‌سازی آفلاین‌اول بین داده محلی (JSON) و جدول‌های Supabase.
///
/// قرارداد رکورد: هر رکورد یک Map با کلید `id` (شناسه محلی) است و کل
/// رکورد در ستون `payload` ذخیره می‌شود؛ ستون‌های تایپ‌دار جدول‌ها
/// (نام، مبلغ و…) اگر در رکورد باشند به‌صورت best-effort پر می‌شوند.
///
/// تغییرات هنگام آفلاین در صف پایدار (SharedPreferences) می‌مانند و با
/// [flushQueue] / [syncNow] با تلاش مجدد ارسال می‌شوند.
class SyncService extends ChangeNotifier {
  SyncService._();

  static final SyncService instance = SyncService._();

  static const String _queueKey = 'cloud_sync_queue_v1';
  static const String _businessIdKey = 'cloud_business_id';
  static const String _lastSyncKey = 'cloud_last_sync_at';
  static String _cacheKey(SyncCollection c) => 'cloud_cache_${c.name}';

  final SupabaseConfigStore _store = SupabaseConfigStore.instance;

  final List<SyncQueueItem> _queue = [];
  final Map<SyncCollection, List<Map<String, dynamic>>> _cache = {};
  String? _businessId;
  bool _loaded = false;
  bool _syncing = false;
  DateTime? _lastSyncAt;
  String? _lastErrorFa;
  RealtimeChannel? _channel;

  int get queueCount => _queue.length;
  List<SyncQueueItem> get queue => List.unmodifiable(_queue);
  bool get isSyncing => _syncing;
  bool get loaded => _loaded;
  String? get businessId => _businessId;
  DateTime? get lastSyncAt => _lastSyncAt;
  String? get lastErrorFa => _lastErrorFa;
  bool get realtimeActive => _channel != null;

  List<Map<String, dynamic>> cached(SyncCollection collection) =>
      List.unmodifiable(_cache[collection] ?? const []);

  Future<void> load() async {
    if (_loaded) return;
    final prefs = await SharedPreferences.getInstance();
    _businessId = prefs.getString(_businessIdKey);
    _lastSyncAt = DateTime.tryParse(prefs.getString(_lastSyncKey) ?? '');
    final rawQueue = prefs.getString(_queueKey);
    if (rawQueue != null && rawQueue.isNotEmpty) {
      try {
        final list = jsonDecode(rawQueue) as List;
        for (final item in list) {
          if (item is Map) {
            final parsed = SyncQueueItem.fromJson(item.cast<String, dynamic>());
            if (parsed != null) _queue.add(parsed);
          }
        }
      } catch (_) {
        _queue.clear();
      }
    }
    for (final c in SyncCollection.values) {
      final raw = prefs.getString(_cacheKey(c));
      if (raw == null || raw.isEmpty) continue;
      try {
        final list = jsonDecode(raw) as List;
        _cache[c] = list
            .whereType<Map>()
            .map((e) => e.cast<String, dynamic>())
            .toList();
      } catch (_) {
        _cache[c] = [];
      }
    }
    _loaded = true;
    notifyListeners();
  }

  Future<void> setBusinessId(String? id) async {
    _businessId = (id == null || id.trim().isEmpty) ? null : id.trim();
    final prefs = await SharedPreferences.getInstance();
    if (_businessId == null) {
      await prefs.remove(_businessIdKey);
    } else {
      await prefs.setString(_businessIdKey, _businessId!);
    }
    notifyListeners();
  }

  Future<void> _persistQueue() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _queueKey,
      jsonEncode(_queue.map((e) => e.toJson()).toList()),
    );
  }

  Future<void> _persistCache(SyncCollection c) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_cacheKey(c), jsonEncode(_cache[c] ?? []));
  }

  /// ثبت تغییر برای ارسال؛ اگر آنلاین باشیم بلافاصله تلاش می‌شود.
  Future<void> enqueueUpsert(
    SyncCollection collection,
    Map<String, dynamic> record,
  ) async {
    await load();
    final localId = record['id']?.toString() ?? '';
    if (localId.isEmpty) {
      _lastErrorFa = 'رکورد بدون شناسه قابل همگام‌سازی نیست.';
      notifyListeners();
      return;
    }
    _upsertCache(collection, record);
    await _persistCache(collection);
    _queue.removeWhere(
      (q) => q.collection == collection && q.localId == localId,
    );
    _queue.add(
      SyncQueueItem(
        id: '${collection.name}-$localId-${DateTime.now().microsecondsSinceEpoch}',
        collection: collection,
        localId: localId,
        payload: Map<String, dynamic>.from(record),
        isDelete: false,
        queuedAt: DateTime.now(),
      ),
    );
    await _persistQueue();
    notifyListeners();
    unawaited(flushQueue());
  }

  /// حذف نرم رکورد (tombstone) تا حذف به بقیه دستگاه‌ها هم برسد.
  Future<void> enqueueDelete(SyncCollection collection, String localId) async {
    await load();
    _cache[collection]?.removeWhere((r) => r['id']?.toString() == localId);
    await _persistCache(collection);
    _queue.removeWhere(
      (q) => q.collection == collection && q.localId == localId,
    );
    _queue.add(
      SyncQueueItem(
        id: '${collection.name}-$localId-${DateTime.now().microsecondsSinceEpoch}',
        collection: collection,
        localId: localId,
        payload: {'id': localId},
        isDelete: true,
        queuedAt: DateTime.now(),
      ),
    );
    await _persistQueue();
    notifyListeners();
    unawaited(flushQueue());
  }

  void _upsertCache(SyncCollection c, Map<String, dynamic> record) {
    final list = _cache.putIfAbsent(c, () => []);
    final idx = list.indexWhere(
      (r) => r['id']?.toString() == record['id']?.toString(),
    );
    if (idx >= 0) {
      list[idx] = Map<String, dynamic>.from(record);
    } else {
      list.add(Map<String, dynamic>.from(record));
    }
  }

  /// ستون‌های تایپ‌دار جدول را از روی رکورد پر می‌کند (best-effort).
  Map<String, dynamic> _typedColumns(SyncCollection c, Map<String, dynamic> r) {
    String? s(String key) => r[key]?.toString();
    String? iso(String key) {
      final v = s(key);
      return (v != null && DateTime.tryParse(v) != null) ? v : null;
    }

    num? n(String key) =>
        r[key] is num ? r[key] as num : num.tryParse('${r[key]}');
    return switch (c) {
      SyncCollection.personnel => {
        'full_name': s('fullName') ?? s('name'),
        'phone': s('phone'),
        'role_title': s('roleTitle') ?? s('role'),
      },
      SyncCollection.attendance => {
        'personnel_local_id': s('personnelId') ?? s('employeeId'),
        'work_date': iso('workDate') ?? iso('date'),
        'check_in_at': iso('checkInAt'),
        'check_out_at': iso('checkOutAt'),
      },
      SyncCollection.shifts => {
        'personnel_local_id': s('personnelId') ?? s('employeeId'),
        'title': s('title'),
        'starts_at': iso('startsAt') ?? iso('startAt'),
        'ends_at': iso('endsAt') ?? iso('endAt'),
      },
      SyncCollection.invoices => {
        if (_isUuid(s('customerId'))) 'customer_id': s('customerId'),
        if (_isUuid(s('projectId'))) 'project_id': s('projectId'),
        'number': s('number'),
        'customer_name': s('customerName'),
        'customer_phone': s('customerPhone'),
        'total': n('total') ?? 0,
        'paid_amount': n('paidAmount') ?? 0,
        'issued_at': iso('issuedAt'),
      },
      SyncCollection.payroll => {
        'personnel_local_id': s('personnelId') ?? s('employeeId'),
        'period': s('period'),
        'gross_amount': n('grossAmount') ?? 0,
        'deductions': n('deductions') ?? 0,
        'net_amount': n('netAmount') ?? 0,
      },
      SyncCollection.customers => {
        'name': s('name') ?? 'مشتری',
        'phone': s('phone'),
        'address': s('address'),
        'national_id': s('nationalId'),
        'notes': s('notes'),
      },
      SyncCollection.checks => {
        'kind': s('direction') == 'issued' ? 'issued' : 'received',
        'amount': n('amount') ?? 0,
        'bank': s('bank'),
        'check_number': s('checkNumber'),
        'due_date': iso('dueAt')?.substring(0, 10),
        'status': switch (s('status')) {
          'collected' => 'cleared',
          'bounced' => 'bounced',
          _ => 'pending',
        },
        'note': s('note'),
      },
      SyncCollection.projects => {
        'title': s('name') ?? 'پروژه',
        'status': switch (s('status')) {
          'done' => 'done',
          'paused' => 'on_hold',
          'cancelled' => 'cancelled',
          _ => 'active',
        },
      },
      SyncCollection.inventory => {
        'name': s('name') ?? 'کالا',
        'sku': s('barcode'),
        'unit': s('unit'),
        'stock_qty': n('stockQty') ?? 0,
        'min_stock': n('minStock') ?? 0,
        'purchase_price': n('purchasePrice') ?? 0,
        'sale_price': n('salePrice') ?? 0,
      },
      SyncCollection.quotations => {
        'number': s('number'),
        'status': switch (s('status')) {
          'sent' || 'accepted' || 'rejected' || 'expired' => s('status'),
          _ => 'draft',
        },
        'total': n('total') ?? n('grandTotal') ?? 0,
        'notes': s('notes'),
      },
      SyncCollection.businessProfile => {
        'name': s('name'),
        'phone': s('phone'),
        'address': s('address'),
      },
    };
  }

  static bool _isUuid(String? v) =>
      v != null &&
      RegExp(
        r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
      ).hasMatch(v);

  String? _preconditionError() {
    if (!_store.hasConfig) {
      return 'اتصال ابری تنظیم نشده است؛ تغییرات در صف آفلاین می‌مانند.';
    }
    if (_store.client == null) {
      return 'کلاینت ابری آماده نیست؛ تنظیمات را ذخیره و اتصال را تست کنید.';
    }
    if (_businessId == null || _businessId!.isEmpty) {
      return 'شناسه کسب‌وکار ابری مشخص نیست؛ در تنظیمات ابری آن را وارد کنید.';
    }
    return null;
  }

  /// ارسال صف آفلاین با تلاش مجدد محدود برای هر رکورد.
  /// برمی‌گرداند: (ارسال‌شده، ناموفق)
  Future<(int, int)> flushQueue({int maxAttemptsPerItem = 3}) async {
    await load();
    if (_queue.isEmpty) return (0, 0);
    final error = _preconditionError();
    if (error != null) {
      _lastErrorFa = error;
      notifyListeners();
      return (0, _queue.length);
    }
    final client = _store.client!;
    var pushed = 0;
    var failed = 0;
    for (final item in List<SyncQueueItem>.from(_queue)) {
      var done = false;
      while (!done && item.attempts < maxAttemptsPerItem) {
        try {
          if (item.collection == SyncCollection.businessProfile) {
            await client
                .from('businesses')
                .update({
                  ..._typedColumns(item.collection, item.payload)
                    ..removeWhere((_, v) => v == null),
                  'payload': item.payload,
                })
                .eq('id', _businessId!);
          } else {
            await client.from(item.collection.table).upsert({
              'business_id': _businessId,
              'local_id': item.localId,
              ..._typedColumns(item.collection, item.payload),
              'payload': item.payload,
              'deleted_at': item.isDelete
                  ? DateTime.now().toUtc().toIso8601String()
                  : null,
            }, onConflict: 'business_id,local_id');
          }
          done = true;
        } catch (e) {
          item.attempts++;
          _lastErrorFa = cloudErrorFa(e);
          if (item.attempts < maxAttemptsPerItem) {
            await Future<void>.delayed(
              Duration(milliseconds: 600 * item.attempts),
            );
          }
        }
      }
      if (done) {
        _queue.remove(item);
        pushed++;
      } else {
        failed++;
      }
      await _persistQueue();
      notifyListeners();
    }
    if (pushed > 0 && failed == 0) _lastErrorFa = null;
    return (pushed, failed);
  }

  /// دریافت یک مجموعه از سرور و ذخیره در کش محلی.
  Future<List<Map<String, dynamic>>> pull(SyncCollection collection) async {
    await load();
    final error = _preconditionError();
    if (error != null) {
      _lastErrorFa = error;
      notifyListeners();
      return cached(collection);
    }
    final client = _store.client!;
    try {
      if (collection == SyncCollection.businessProfile) {
        final row = await client
            .from('businesses')
            .select('id, name, phone, address, settings, payload, updated_at')
            .eq('id', _businessId!)
            .maybeSingle();
        if (row == null) return cached(collection);
        final payload = (row['payload'] as Map?)?.cast<String, dynamic>() ?? {};
        final record = <String, dynamic>{
          ...payload,
          'id': row['id'],
          'name': row['name'],
          'phone': row['phone'],
          'address': row['address'],
        };
        _cache[collection] = [record];
        await _persistCache(collection);
        notifyListeners();
        return cached(collection);
      }
      final rows = await client
          .from(collection.table)
          .select('local_id, payload, updated_at, deleted_at')
          .eq('business_id', _businessId!)
          .order('updated_at', ascending: true);
      final records = <Map<String, dynamic>>[];
      for (final row in rows) {
        if (row['deleted_at'] != null) continue;
        final payload = (row['payload'] as Map?)?.cast<String, dynamic>() ?? {};
        records.add({...payload, 'id': payload['id'] ?? row['local_id']});
      }
      _cache[collection] = records;
      await _persistCache(collection);
      _lastErrorFa = null;
      notifyListeners();
      return cached(collection);
    } catch (e) {
      _lastErrorFa = cloudErrorFa(e);
      notifyListeners();
      return cached(collection);
    }
  }

  /// همگام‌سازی کامل: اول ارسال صف، بعد دریافت همه مجموعه‌ها.
  Future<SyncResult> syncNow() async {
    await load();
    if (_syncing) {
      return const SyncResult(
        pushed: 0,
        pulled: 0,
        failed: 0,
        messageFa: 'همگام‌سازی در حال انجام است…',
      );
    }
    _syncing = true;
    notifyListeners();
    try {
      final (pushed, failed) = await flushQueue();
      var pulled = 0;
      if (_preconditionError() == null) {
        for (final c in SyncCollection.values) {
          pulled += (await pull(c)).length;
        }
        _lastSyncAt = DateTime.now();
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(_lastSyncKey, _lastSyncAt!.toIso8601String());
      }
      final message =
          _lastErrorFa ??
          (failed > 0
              ? '$pushed تغییر ارسال شد؛ $failed تغییر هنوز در صف است.'
              : 'همگام‌سازی کامل شد.');
      return SyncResult(
        pushed: pushed,
        pulled: pulled,
        failed: failed,
        messageFa: message,
      );
    } finally {
      _syncing = false;
      notifyListeners();
    }
  }

  /// اشتراک زنده روی فاکتورها و حضور و غیاب همان کسب‌وکار.
  /// [onChange] با نام جدول و رکورد جدید (یا null هنگام حذف) صدا زده می‌شود.
  Future<bool> subscribeRealtime({
    required void Function(String table, Map<String, dynamic>? record) onChange,
  }) async {
    await load();
    if (_preconditionError() != null) return false;
    await unsubscribeRealtime();
    final client = _store.client!;
    final filter = PostgresChangeFilter(
      type: PostgresChangeFilterType.eq,
      column: 'business_id',
      value: _businessId,
    );
    void handle(String table, PostgresChangePayload payload) {
      final row = payload.newRecord.isNotEmpty
          ? payload.newRecord
          : payload.oldRecord;
      if (row['deleted_at'] != null ||
          payload.eventType == PostgresChangeEvent.delete) {
        onChange(table, null);
        return;
      }
      final payloadMap =
          (row['payload'] as Map?)?.cast<String, dynamic>() ?? {};
      onChange(table, {
        ...payloadMap,
        'id': payloadMap['id'] ?? row['local_id'],
      });
    }

    _channel = client
        .channel('cloud-sync-$_businessId')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'invoices',
          filter: filter,
          callback: (p) => handle('invoices', p),
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'attendance',
          filter: filter,
          callback: (p) => handle('attendance', p),
        )
        .subscribe();
    notifyListeners();
    return true;
  }

  Future<void> unsubscribeRealtime() async {
    final channel = _channel;
    _channel = null;
    if (channel != null) {
      try {
        await _store.client?.removeChannel(channel);
      } catch (_) {
        /* کانال قبلاً بسته شده است */
      }
    }
    notifyListeners();
  }
}
