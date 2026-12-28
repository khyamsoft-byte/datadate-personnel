import 'dart:convert';

import 'package:crypto/crypto.dart';

/// خلاصهٔ اعتبارسنجی فایل پشتیبان پیش از بازیابی.
///
/// نسخهٔ ۲ بکاپ شامل مانیفست شمار رکوردها و SHA-256 روی JSON
/// متعارف بخش `data` است. بکاپ‌های نسخهٔ ۱ همچنان پذیرفته می‌شوند،
/// اما در خلاصه روشن می‌شود که چک‌سام ندارند.
class BackupSummary {
  const BackupSummary({
    required this.schemaVersion,
    required this.createdAt,
    required this.counts,
    required this.checksumVerified,
    required this.checksum,
  });

  final int schemaVersion;
  final DateTime? createdAt;
  final Map<String, int> counts;
  final bool checksumVerified;
  final String checksum;

  int get totalRecords => counts.values.fold(0, (sum, value) => sum + value);

  String get checksumShort => checksum.isEmpty
      ? 'بدون چک‌سام (نسخهٔ قدیمی)'
      : '${checksum.substring(0, 8)}…${checksum.substring(checksum.length - 8)}';
}

class BackupIntegrity {
  const BackupIntegrity._();

  static const int currentSchemaVersion = 2;

  static const Map<String, String> countLabelsFa = {
    'invoices': 'فاکتور',
    'customers': 'مشتری',
    'projects': 'پروژه',
    'checks': 'چک',
    'quotations': 'پیش‌فاکتور',
    'inventory': 'کالا',
    'attendance': 'حضور',
    'followUps': 'پیگیری',
  };

  /// JSON متعارف: کلیدهای همهٔ Mapها مرتب می‌شوند تا چک‌سام مستقل
  /// از ترتیب درج کلیدها باشد.
  static String canonicalJson(Object? value) {
    if (value is Map) {
      final keys = value.keys.map((key) => '$key').toList()..sort();
      return '{${keys.map((key) => '${jsonEncode(key)}:${canonicalJson(value[key])}').join(',')}}';
    }
    if (value is List) {
      return '[${value.map(canonicalJson).join(',')}]';
    }
    return jsonEncode(value);
  }

  static String checksumForData(Map<String, dynamic> data) =>
      sha256.convert(utf8.encode(canonicalJson(data))).toString();

  static Map<String, int> countsForData(Map<String, dynamic> data) => {
    for (final key in countLabelsFa.keys)
      key: data[key] is List ? (data[key] as List).length : 0,
  };

  /// ساخت پوشهٔ نسخهٔ ۲ بکاپ از دادهٔ خام برنامه.
  static Map<String, dynamic> wrap(
    Map<String, dynamic> data, {
    DateTime? createdAt,
  }) {
    final at = createdAt ?? DateTime.now();
    return {
      'schemaVersion': currentSchemaVersion,
      'createdAt': at.toIso8601String(),
      'app': 'datadate-personnel',
      'manifest': {
        'counts': countsForData(data),
        'checksumAlgorithm': 'sha256',
        'checksum': checksumForData(data),
      },
      'data': data,
    };
  }

  /// بررسی فایل بدون تغییر دادهٔ فعلی. خطا با پیام فارسی برمی‌گردد.
  static BackupSummary inspect(String raw) {
    Object? decoded;
    try {
      decoded = jsonDecode(raw);
    } on FormatException {
      throw const FormatException('فایل پشتیبان JSON معتبر نیست.');
    }
    if (decoded is! Map) {
      throw const FormatException('فایل پشتیبان معتبر نیست.');
    }
    final root = Map<String, dynamic>.from(decoded);
    final app = root['app']?.toString();
    if (app != null && app.isNotEmpty && app != 'datadate-personnel') {
      throw const FormatException('این فایل پشتیبان دیتادیت نیست.');
    }
    final version = (root['schemaVersion'] as num?)?.toInt() ?? 1;
    if (version > currentSchemaVersion) {
      throw const FormatException(
        'این پشتیبان با نسخهٔ جدیدتری ساخته شده؛ اول برنامه را به‌روز کنید.',
      );
    }
    final dataRaw = root['data'];
    final data = dataRaw is Map ? Map<String, dynamic>.from(dataRaw) : root;
    if (!data.containsKey('invoices') && !data.containsKey('businessProfile')) {
      throw const FormatException('ساختار فایل پشتیبان شناخته نشد.');
    }
    final counts = countsForData(data);
    final manifest = root['manifest'] is Map
        ? Map<String, dynamic>.from(root['manifest'] as Map)
        : const <String, dynamic>{};
    final expected = manifest['checksum']?.toString() ?? '';
    var verified = false;
    if (expected.isNotEmpty) {
      if (manifest['checksumAlgorithm']?.toString() != 'sha256') {
        throw const FormatException('الگوریتم چک‌سام پشتیبان شناخته نشد.');
      }
      final actual = checksumForData(data);
      if (actual != expected.toLowerCase()) {
        throw const FormatException(
          'چک‌سام پشتیبان درست نیست؛ فایل خراب یا دست‌کاری شده و بازیابی نشد.',
        );
      }
      verified = true;
      final manifestCounts = manifest['counts'];
      if (manifestCounts is Map) {
        for (final entry in counts.entries) {
          final declared = (manifestCounts[entry.key] as num?)?.toInt();
          if (declared != null && declared != entry.value) {
            throw const FormatException(
              'مانیفست پشتیبان با محتوای فایل هم‌خوان نیست و بازیابی نشد.',
            );
          }
        }
      }
    } else if (version >= 2) {
      throw const FormatException(
        'پشتیبان نسخهٔ ۲ بدون چک‌سام است و برای امنیت بازیابی نشد.',
      );
    }
    return BackupSummary(
      schemaVersion: version,
      createdAt: DateTime.tryParse(root['createdAt']?.toString() ?? ''),
      counts: counts,
      checksumVerified: verified,
      checksum: expected.toLowerCase(),
    );
  }
}
