import 'package:flutter_test/flutter_test.dart';
import 'package:datetime/core/responsive/app_shell.dart';

void main() {
  test('context add mapping', () {
    expect(contextAddAction('/dashboard').route, '/invoices/new');
    expect(contextAddAction('/business-customers').label, 'مشتری جدید');
    expect(contextAddAction('/invoices').route, '/invoices/new');
    expect(contextAddAction('/products').label, 'کالای جدید');
    expect(contextAddAction('/inventory').label, 'کالای جدید');
    expect(contextAddAction('/inventory').route, '/inventory?add=product');
    expect(contextAddAction('/employees').route, '/employees/new');
    expect(contextAddAction('/follow-ups').label, 'پیگیری جدید');
    expect(
      contextAddAction('/follow-ups/calendar').route,
      '/follow-ups/calendar?add=1',
    );
    expect(contextAddAction('/projects').label, 'پروژه جدید');
    expect(contextAddAction('/checks').label, 'ثبت چک');
    expect(contextAddAction('/quotations').label, 'پیش‌فاکتور جدید');
    expect(contextAddAction('/settings').route, isNull);
  });
}
