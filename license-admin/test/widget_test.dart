import 'package:flutter_test/flutter_test.dart';
import 'package:license_admin/main.dart';

void main() {
  test('کلید لایسنس با قالب DD-XXXX-XXXX-XXXX ساخته می‌شود', () {
    for (var i = 0; i < 50; i++) {
      expect(generateLicenseKey(),
          matches(RegExp(r'^DD-[A-Z0-9]{4}-[A-Z0-9]{4}-[A-Z0-9]{4}$')));
    }
  });

  test('مقایسه نسخه و بیلد', () {
    expect(compareVersion('1.0.0', 1, '1.0.1', 1), lessThan(0));
    expect(compareVersion('1.2.0', 3, '1.2.0', 2), greaterThan(0));
    expect(compareVersion('2.0.0', 1, '1.9.9', 99), greaterThan(0));
  });

  test('تبدیل تاریخ جلالی', () {
    // 2026-03-21 = 1405/01/01
    expect(faDate(DateTime(2026, 3, 21)), '۱۴۰۵/۰۱/۰۱');
  });

  test('وضعیت لایسنس از تاریخ انقضا و تعلیق', () {
    final expired = License({
      'status': 'active',
      'expires_at': DateTime.now().subtract(const Duration(days: 1)).toIso8601String(),
    });
    expect(expired.status, LicStatus.expired);
    final suspended = License({'status': 'suspended'});
    expect(suspended.status, LicStatus.suspended);
  });
}
