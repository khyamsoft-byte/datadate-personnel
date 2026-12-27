import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';

import '../../core/utils/fa_num.dart';

/// ایمپورت اکسل/CSV مرحلهٔ ۸: تجزیهٔ فایل، تطبیق خودکار ستون‌ها و
/// تشخیص تکراری — همهٔ منطق خالص و قابل تست، بدون ذخیره تا تأیید کاربر.

enum ImportKind {
  products('کالا'),
  customers('مشتری');

  const ImportKind(this.label);
  final String label;
}

/// یک فیلد مقصد در ایمپورت با نام‌های مترادف فارسی/انگلیسی برای تطبیق خودکار.
class ImportField {
  const ImportField(
    this.key,
    this.label,
    this.synonyms, {
    this.required = false,
  });
  final String key;
  final String label;
  final List<String> synonyms;
  final bool required;
}

const productImportFields = <ImportField>[
  ImportField('name', 'نام کالا', [
    'نام کالا',
    'نام',
    'کالا',
    'عنوان',
    'name',
    'product',
    'title',
  ], required: true),
  ImportField('salePrice', 'قیمت فروش', [
    'قیمت فروش',
    'قیمت',
    'مبلغ',
    'price',
    'saleprice',
    'sale price',
  ]),
  ImportField('purchasePrice', 'قیمت خرید', [
    'قیمت خرید',
    'خرید',
    'purchaseprice',
    'purchase price',
    'cost',
  ]),
  ImportField('barcode', 'بارکد', [
    'بارکد',
    'کد',
    'کد کالا',
    'barcode',
    'sku',
    'code',
  ]),
  ImportField('unit', 'واحد شمارش', ['واحد شمارش', 'واحد', 'unit']),
  ImportField('folder', 'پوشه', [
    'پوشه',
    'دسته',
    'دسته‌بندی',
    'گروه',
    'folder',
    'category',
    'group',
  ]),
  ImportField('stockQty', 'موجودی', [
    'موجودی',
    'تعداد',
    'موجودی اولیه',
    'stock',
    'qty',
    'quantity',
    'inventory',
  ]),
  ImportField('minStock', 'حداقل موجودی', [
    'حداقل موجودی',
    'حداقل',
    'minstock',
    'min stock',
  ]),
  ImportField('description', 'توضیحات', [
    'توضیحات',
    'شرح',
    'description',
    'desc',
    'note',
  ]),
];

const customerImportFields = <ImportField>[
  ImportField('name', 'نام و نام خانوادگی', [
    'نام و نام خانوادگی',
    'نام کامل',
    'نام مشتری',
    'نام',
    'مشتری',
    'name',
    'customer',
    'fullname',
  ], required: true),
  ImportField('phone', 'شماره تماس', [
    'شماره تماس',
    'تماس',
    'موبایل',
    'تلفن',
    'phone',
    'mobile',
    'tel',
  ]),
  ImportField('phone2', 'تماس دوم', [
    'تماس دوم',
    'شماره دوم',
    'تلفن دوم',
    'phone2',
  ]),
  ImportField('nationalId', 'کد ملی/اقتصادی', [
    'کد ملی',
    'کدملی',
    'کد اقتصادی',
    'شناسه ملی',
    'nationalid',
    'national id',
  ]),
  ImportField('city', 'شهر', ['شهر', 'city']),
  ImportField('address', 'آدرس', ['آدرس', 'نشانی', 'address']),
  ImportField('email', 'ایمیل', ['ایمیل', 'پست الکترونیکی', 'email', 'mail']),
  ImportField('postalCode', 'کد پستی', [
    'کد پستی',
    'postalcode',
    'postal code',
    'zip',
  ]),
  ImportField('notes', 'یادداشت', [
    'یادداشت',
    'توضیحات',
    'notes',
    'note',
    'description',
  ]),
];

List<ImportField> importFieldsFor(ImportKind kind) =>
    kind == ImportKind.products ? productImportFields : customerImportFields;

class ImportException implements Exception {
  const ImportException(this.message);
  final String message;
  @override
  String toString() => message;
}

class ImportTable {
  const ImportTable({
    required this.headers,
    required this.rows,
    required this.fileName,
  });
  final List<String> headers;
  final List<List<String>> rows;
  final String fileName;
}

const maxImportRows = 2000;

String _norm(String s) => FaNum.toLatin(s)
    .trim()
    .toLowerCase()
    .replaceAll('ي', 'ی')
    .replaceAll('ك', 'ک')
    .replaceAll(RegExp(r'[\s_\-‌]+'), '');

/// تطبیق خودکار: برای هر فیلد مقصد، اندیس ستون فایل یا ‎-1‎.
Map<String, int> autoMapColumns(ImportKind kind, List<String> headers) {
  final normalized = headers.map(_norm).toList();
  final result = <String, int>{};
  final used = <int>{};
  for (final field in importFieldsFor(kind)) {
    var found = -1;
    for (final syn in field.synonyms) {
      final i = normalized.indexOf(_norm(syn));
      if (i >= 0 && !used.contains(i)) {
        found = i;
        break;
      }
    }
    if (found >= 0) used.add(found);
    result[field.key] = found;
  }
  return result;
}

/// تجزیهٔ CSV با پشتیبانی از کوتیشن، جداکنندهٔ کاما/نقطه‌ویرگول/تب و BOM.
List<List<String>> parseCsv(String text) {
  var src = text.replaceFirst('\uFEFF', '');
  if (src.trim().isEmpty) return const [];
  final firstLine = src.split(RegExp(r'\r?\n')).first;
  var delimiter = ',';
  var best = -1;
  for (final d in [',', ';', '\t']) {
    final count = d.allMatches(firstLine).length;
    if (count > best) {
      best = count;
      delimiter = d;
    }
  }
  final rows = <List<String>>[];
  var row = <String>[];
  final cell = StringBuffer();
  var inQuotes = false;
  for (var i = 0; i < src.length; i++) {
    final ch = src[i];
    if (inQuotes) {
      if (ch == '"') {
        if (i + 1 < src.length && src[i + 1] == '"') {
          cell.write('"');
          i++;
        } else {
          inQuotes = false;
        }
      } else {
        cell.write(ch);
      }
    } else if (ch == '"') {
      inQuotes = true;
    } else if (ch == delimiter) {
      row.add(cell.toString().trim());
      cell.clear();
    } else if (ch == '\n' || ch == '\r') {
      if (ch == '\r' && i + 1 < src.length && src[i + 1] == '\n') i++;
      row.add(cell.toString().trim());
      cell.clear();
      if (row.any((c) => c.isNotEmpty)) rows.add(row);
      row = <String>[];
    } else {
      cell.write(ch);
    }
  }
  row.add(cell.toString().trim());
  if (row.any((c) => c.isNotEmpty)) rows.add(row);
  return rows;
}

String _xmlUnescape(String s) => s
    .replaceAll('&lt;', '<')
    .replaceAll('&gt;', '>')
    .replaceAll('&quot;', '"')
    .replaceAll('&apos;', "'")
    .replaceAll('&amp;', '&');

int _columnIndex(String ref) {
  var index = 0;
  for (final unit in ref.codeUnits) {
    if (unit >= 65 && unit <= 90) {
      index = index * 26 + (unit - 64);
    } else {
      break;
    }
  }
  return index - 1;
}

/// تجزیهٔ xlsx (زیپ + XML شیت اول و رشته‌های مشترک) بدون پکیج اکسل.
List<List<String>> parseXlsx(Uint8List bytes) {
  final Archive archive;
  try {
    archive = ZipDecoder().decodeBytes(bytes);
  } catch (_) {
    throw const ImportException(
      'فایل اکسل خوانده نشد؛ فایل xlsx معتبر انتخاب کنید.',
    );
  }
  String? read(String path) {
    for (final f in archive.files) {
      if (f.name == path) return utf8.decode(f.content as List<int>);
    }
    return null;
  }

  final shared = <String>[];
  final sharedXml = read('xl/sharedStrings.xml');
  if (sharedXml != null) {
    for (final si in RegExp(
      r'<si>(.*?)</si>',
      dotAll: true,
    ).allMatches(sharedXml)) {
      final parts = RegExp(
        r'<t[^>]*>(.*?)</t>',
        dotAll: true,
      ).allMatches(si.group(1)!).map((m) => _xmlUnescape(m.group(1)!));
      shared.add(parts.join());
    }
  }
  String? sheetXml;
  for (final name in ['xl/worksheets/sheet1.xml']) {
    sheetXml = read(name);
    if (sheetXml != null) break;
  }
  if (sheetXml == null) {
    for (final f in archive.files) {
      if (f.name.startsWith('xl/worksheets/') && f.name.endsWith('.xml')) {
        sheetXml = utf8.decode(f.content as List<int>);
        break;
      }
    }
  }
  if (sheetXml == null) {
    throw const ImportException('در فایل اکسل شیتی پیدا نشد.');
  }
  final rows = <List<String>>[];
  for (final rowMatch in RegExp(
    r'<row[^>]*>(.*?)</row>',
    dotAll: true,
  ).allMatches(sheetXml)) {
    final cells = <int, String>{};
    var maxCol = -1;
    for (final c in RegExp(
      r'<c\s+([^>]*)>(.*?)</c>|<c\s+([^>]*)/>',
      dotAll: true,
    ).allMatches(rowMatch.group(1)!)) {
      final attrs = c.group(1) ?? c.group(3) ?? '';
      final inner = c.group(2) ?? '';
      final ref = RegExp(r'r="([A-Z]+)\d+"').firstMatch(attrs)?.group(1);
      final col = ref == null ? maxCol + 1 : _columnIndex(ref);
      final type = RegExp(r't="([^"]+)"').firstMatch(attrs)?.group(1);
      var value = '';
      if (type == 'inlineStr') {
        value = RegExp(
          r'<t[^>]*>(.*?)</t>',
          dotAll: true,
        ).allMatches(inner).map((m) => _xmlUnescape(m.group(1)!)).join();
      } else {
        final v = RegExp(
          r'<v>(.*?)</v>',
          dotAll: true,
        ).firstMatch(inner)?.group(1);
        if (v != null) {
          if (type == 's') {
            final i = int.tryParse(v) ?? -1;
            value = (i >= 0 && i < shared.length) ? shared[i] : '';
          } else {
            value = _xmlUnescape(v);
            // اعداد صحیح اکسل به‌صورت ۱۲۳.۰ می‌آیند.
            final n = num.tryParse(value);
            if (n != null && n == n.roundToDouble()) value = '${n.round()}';
          }
        }
      }
      cells[col] = value.trim();
      if (col > maxCol) maxCol = col;
    }
    if (maxCol < 0) continue;
    final row = [for (var i = 0; i <= maxCol; i++) cells[i] ?? ''];
    if (row.any((c) => c.isNotEmpty)) rows.add(row);
  }
  return rows;
}

/// خواندن فایل انتخاب‌شده بر اساس پسوند و ساخت جدول با سطر سرستون.
ImportTable parseImportFile(String fileName, Uint8List bytes) {
  final lower = fileName.toLowerCase();
  final List<List<String>> all;
  if (lower.endsWith('.xlsx')) {
    all = parseXlsx(bytes);
  } else if (lower.endsWith('.csv') || lower.endsWith('.txt')) {
    all = parseCsv(utf8.decode(bytes, allowMalformed: true));
  } else if (lower.endsWith('.xls')) {
    throw const ImportException(
      'فرمت قدیمی xls پشتیبانی نمی‌شود؛ فایل را در اکسل با Save As به xlsx یا CSV تبدیل کنید.',
    );
  } else {
    throw const ImportException('فقط فایل xlsx یا CSV قابل ایمپورت است.');
  }
  return tableFromRows(fileName, all);
}

ImportTable tableFromRows(String fileName, List<List<String>> all) {
  if (all.length < 2) {
    throw const ImportException(
      'فایل باید سطر سرستون و دست‌کم یک ردیف داده داشته باشد.',
    );
  }
  final headers = all.first;
  final rows = all
      .skip(1)
      .where((r) => r.any((c) => c.trim().isNotEmpty))
      .toList();
  if (rows.length > maxImportRows) {
    throw ImportException(
      'حداکثر ${FaNum.ofInt(maxImportRows)} ردیف در هر ایمپورت مجاز است؛ فایل ${FaNum.ofInt(rows.length)} ردیف دارد.',
    );
  }
  return ImportTable(headers: headers, rows: rows, fileName: fileName);
}

/// مقدار یک فیلد از ردیف بر اساس نگاشت ستون‌ها.
String cellValue(List<String> row, Map<String, int> mapping, String key) {
  final i = mapping[key] ?? -1;
  if (i < 0 || i >= row.length) return '';
  return row[i].trim();
}

num parseImportNumber(String raw) {
  final cleaned = FaNum.toLatin(raw)
      .replaceAll(RegExp(r'[,٬\s]'), '')
      .replaceAll('٫', '.')
      .replaceAll('تومان', '')
      .replaceAll('ریال', '');
  return num.tryParse(cleaned) ?? 0;
}

/// کلید تشخیص تکراری کالا: بارکد، وگرنه نام نرمال‌شده.
String productDuplicateKey(String name, String barcode) =>
    barcode.trim().isNotEmpty ? 'b:${_norm(barcode)}' : 'n:${_norm(name)}';

/// کلید تشخیص تکراری مشتری: موبایل، وگرنه کد ملی، وگرنه نام.
String customerDuplicateKey(String name, String phone, String nationalId) {
  final p = FaNum.toLatin(phone).replaceAll(RegExp(r'\D'), '');
  if (p.isNotEmpty) return 'p:$p';
  final n = FaNum.toLatin(nationalId).replaceAll(RegExp(r'\D'), '');
  if (n.isNotEmpty) return 'n:$n';
  return 'name:${_norm(name)}';
}

String templateCsv(ImportKind kind) {
  final fields = importFieldsFor(kind);
  final header = fields.map((f) => f.label).join(',');
  return '\uFEFF$header\n';
}

String _xmlEscape(String s) => s
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;');

String _columnName(int index) {
  var col = '';
  var n = index + 1;
  while (n > 0) {
    final r = (n - 1) % 26;
    col = String.fromCharCode(65 + r) + col;
    n = (n - 1) ~/ 26;
  }
  return col;
}

/// ساخت فایل Excel واقعی (xlsx) از ردیف‌های گزارش: عددها سلول عددی،
/// متن‌ها رشتهٔ درون‌خطی، شیت راست‌چین و سطر سرستون ثابت.
Uint8List buildXlsx(List<List<Object?>> rows, {String sheetName = 'گزارش'}) {
  final sheet = StringBuffer();
  for (var r = 0; r < rows.length; r++) {
    sheet.write('<row r="${r + 1}">');
    for (var c = 0; c < rows[r].length; c++) {
      final value = rows[r][c];
      if (value == null || value == '') continue;
      final ref = '${_columnName(c)}${r + 1}';
      if (value is num) {
        sheet.write('<c r="$ref"><v>$value</v></c>');
      } else {
        sheet.write(
          '<c r="$ref" t="inlineStr"><is><t>${_xmlEscape('$value')}</t></is></c>',
        );
      }
    }
    sheet.write('</row>');
  }
  final safeSheet = _xmlEscape(
    sheetName,
  ).replaceAll(RegExp(r'[\[\]:*?/\\]'), ' ');
  final files = <String, String>{
    '[Content_Types].xml':
        '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
        '<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">'
        '<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>'
        '<Default Extension="xml" ContentType="application/xml"/>'
        '<Override PartName="/xl/workbook.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/>'
        '<Override PartName="/xl/worksheets/sheet1.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/>'
        '</Types>',
    '_rels/.rels':
        '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
        '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
        '<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="xl/workbook.xml"/>'
        '</Relationships>',
    'xl/workbook.xml':
        '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
        '<workbook xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" '
        'xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships">'
        '<sheets><sheet name="$safeSheet" sheetId="1" r:id="rId1"/></sheets></workbook>',
    'xl/_rels/workbook.xml.rels':
        '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
        '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
        '<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet" Target="worksheets/sheet1.xml"/>'
        '</Relationships>',
    'xl/worksheets/sheet1.xml':
        '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
        '<worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">'
        '<sheetViews><sheetView workbookViewId="0" rightToLeft="1">'
        '<pane ySplit="1" topLeftCell="A2" activePane="bottomLeft" state="frozen"/>'
        '</sheetView></sheetViews>'
        '<sheetData>$sheet</sheetData></worksheet>',
  };
  final archive = Archive();
  files.forEach((name, content) {
    final bytes = utf8.encode(content);
    archive.addFile(ArchiveFile(name, bytes.length, bytes));
  });
  return Uint8List.fromList(ZipEncoder().encode(archive));
}

/// ساخت قالب نمونهٔ xlsx معتبر (شیت با سطر سرستون فارسی).
Uint8List templateXlsx(ImportKind kind) {
  final fields = importFieldsFor(kind);
  return buildXlsx([
    [for (final f in fields) f.label],
  ], sheetName: kind.label);
}
