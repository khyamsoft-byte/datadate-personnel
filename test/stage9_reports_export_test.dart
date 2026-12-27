import 'dart:convert';

import 'package:archive/archive.dart';
import 'package:datetime/features/business/business_provider.dart';
import 'package:datetime/features/business/excel_import.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('xlsx واقعی ساخته و دوباره خوانده می‌شود', () {
    final bytes = buildXlsx([
      ['شماره', 'مشتری', 'جمع کل'],
      ['101', 'آقای رضایی', 620000],
      ['102', 'سارا احمدی', 300000],
    ], sheetName: 'فاکتورها');
    // امضای زیپ xlsx
    expect(bytes.sublist(0, 2), [0x50, 0x4B]);
    final rows = parseXlsx(bytes);
    expect(rows.first, ['شماره', 'مشتری', 'جمع کل']);
    expect(rows[1][1], 'آقای رضایی');
    expect(rows[1][2], '620000');
    // سلول عددی واقعاً عددی است، نه متن.
    final archive = ZipDecoder().decodeBytes(bytes);
    final sheet = archive.files.firstWhere(
      (f) => f.name == 'xl/worksheets/sheet1.xml',
    );
    final xml = utf8.decode(sheet.content as List<int>);
    expect(xml, contains('<v>620000</v>'));
    expect(xml, contains('rightToLeft="1"'));
  });

  test('خروجی‌های گزارش از یک منبع ردیف ساخته می‌شوند', () {
    final provider = BusinessSuiteProvider();
    expect(provider.csvInvoices(), contains('شماره'));
    expect(parseXlsx(provider.xlsxInvoices()).first, contains('مشتری'));
    expect(parseXlsx(provider.xlsxAttendance()).first, contains('پرسنل'));
    expect(
      parseXlsx(provider.xlsxPayroll(const [])).first,
      contains('خالص پرداختی'),
    );
    expect(parseXlsx(provider.xlsxProjectsReport()).first, contains('پروژه'));
    expect(parseXlsx(provider.xlsxInventory()).first, contains('بارکد'));
    expect(provider.csvProjectsReport(), contains('رتبه'));
    expect(provider.csvInventory(), contains('نام'));
  });
}
