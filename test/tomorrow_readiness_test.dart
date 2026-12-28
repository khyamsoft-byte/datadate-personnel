import 'dart:convert';
import 'dart:io';

import 'package:datetime/features/business/backup_integrity.dart';
import 'package:datetime/features/business/business_models.dart';
import 'package:datetime/features/business/business_provider.dart';
import 'package:datetime/features/business/invoice_pdf.dart';
import 'package:datetime/features/business/settings_models.dart';
import 'package:datetime/features/business/subscription_sales.dart';
import 'package:datetime/features/cloud/supabase_readiness.dart';
import 'package:datetime/features/notifications/push_notification_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('PDF template settings clamp, persist and build a specimen', () async {
    final settings = InvoiceSettings.fromJson({
      'pdfPageSize': 'a5',
      'pdfOrientation': 'landscape',
      'pdfMarginMm': 99,
      'pdfFontScale': 3,
      'pdfAccent': 'violet',
      'pdfShowPageNumber': false,
      'pdfWatermarkText': 'پرداخت شد',
      'pdfWatermarkOpacity': 1,
    });
    expect(settings.pdfPageSize, PdfPageSize.a5);
    expect(settings.pdfOrientation, PdfOrientation.landscape);
    expect(settings.pdfMarginMm, 24);
    expect(settings.pdfFontScale, 1.2);
    expect(settings.pdfAccent, PdfAccent.violet);
    expect(settings.pdfShowPageNumber, isFalse);
    expect(settings.pdfWatermarkOpacity, 0.2);
    expect(
      InvoiceSettings.fromJson(settings.toJson()).pdfWatermarkText,
      'پرداخت شد',
    );

    final bytes = await buildInvoicePdf(
      Invoice(
        id: 'specimen',
        number: 'نمونه قالب',
        customerName: '—',
        customerId: '',
        items: [],
        status: InvoiceStatus.draft,
      ),
      const BusinessProfile(name: 'دیتادیت'),
      settings: AppSettings(invoice: settings),
    );
    expect(bytes.length, greaterThan(1000));
    expect(String.fromCharCodes(bytes.take(4)), '%PDF');
  });

  test('AI settings default off, clamp and validate endpoint privacy', () {
    const defaults = AiSettings();
    expect(defaults.enabled, isFalse);
    expect(defaults.includeBusinessData, isTrue);
    expect(defaults.confirmBeforeSendingBusinessData, isFalse);

    final restored = AiSettings.fromJson({
      'enabled': true,
      'temperature': 4,
      'maxTokens': 99999,
      'timeoutSeconds': 1,
      'includeBusinessData': false,
      'confirmBeforeSendingBusinessData': true,
    });
    expect(restored.temperature, 1);
    expect(restored.maxTokens, 8192);
    expect(restored.timeoutSeconds, 10);
    expect(restored.includeBusinessData, isFalse);
    expect(restored.confirmBeforeSendingBusinessData, isTrue);
    expect(AiSettings.fromJson(restored.toJson()).maxTokens, 8192);

    expect(AiSettings.validateEndpoint('https://api.example.com/v1'), isNull);
    expect(AiSettings.validateEndpoint('http://localhost:11434/v1'), isNull);
    expect(
      AiSettings.validateEndpoint('http://api.example.com/v1'),
      contains('https'),
    );
    expect(AiSettings.validateEndpoint('not a url'), isNotNull);
  });

  test('backup v2 checksum detects tampering and v1 remains readable', () {
    final data = <String, dynamic>{
      'businessProfile': {'name': 'دیتادیت'},
      'invoices': [
        {'id': 'inv-1'},
      ],
      'customers': [
        {'id': 'cus-1'},
        {'id': 'cus-2'},
      ],
    };
    final wrapped = BackupIntegrity.wrap(
      data,
      createdAt: DateTime(2026, 12, 28),
    );
    final raw = jsonEncode(wrapped);
    final summary = BackupIntegrity.inspect(raw);
    expect(summary.schemaVersion, 2);
    expect(summary.checksumVerified, isTrue);
    expect(summary.counts['invoices'], 1);
    expect(summary.counts['customers'], 2);

    final tampered = jsonDecode(raw) as Map<String, dynamic>;
    ((tampered['data'] as Map)['invoices'] as List).add({'id': 'inv-2'});
    expect(
      () => BackupIntegrity.inspect(jsonEncode(tampered)),
      throwsA(isA<FormatException>()),
    );

    final manifestMismatch = jsonDecode(raw) as Map<String, dynamic>;
    ((manifestMismatch['manifest'] as Map)['counts'] as Map)['customers'] = 9;
    expect(
      () => BackupIntegrity.inspect(jsonEncode(manifestMismatch)),
      throwsA(isA<FormatException>()),
    );

    final legacy = BackupIntegrity.inspect(jsonEncode(data));
    expect(legacy.schemaVersion, 1);
    expect(legacy.checksumVerified, isFalse);

    final future = {...wrapped, 'schemaVersion': 99};
    expect(
      () => BackupIntegrity.inspect(jsonEncode(future)),
      throwsA(isA<FormatException>()),
    );
  });

  test('provider backup export/import preserves retention count', () async {
    SharedPreferences.setMockInitialValues({});
    final provider = BusinessSuiteProvider();
    await Future<void>.delayed(const Duration(milliseconds: 80));
    await provider.setBackupRetentionCount(20);
    final exported = provider.exportJson();
    final summary = provider.inspectBackup(exported);
    expect(summary.checksumVerified, isTrue);

    await provider.setBackupRetentionCount(3);
    await provider.importJson(exported);
    expect(provider.backupRetentionCount, 20);
  });

  test('push preferences quiet hours and JSON round-trip', () {
    const preferences = PushPreferences(
      quietStartHour: 22,
      quietEndHour: 8,
      reminderLeadDays: 7,
    );
    expect(preferences.isQuietAt(DateTime(2026, 1, 1, 23)), isTrue);
    expect(preferences.isQuietAt(DateTime(2026, 1, 1, 7)), isTrue);
    expect(preferences.isQuietAt(DateTime(2026, 1, 1, 12)), isFalse);
    final restored = PushPreferences.fromJson(preferences.toJson());
    expect(restored.quietStartHour, 22);
    expect(restored.reminderLeadDays, 7);
    expect(restored.categories, contains(PushCategory.checks));
  });

  test('sales plans keep all features and two devices for every duration', () {
    final plans = AnnualSalesPlan.catalog(4900000);
    expect(plans.map((plan) => plan.code), [
      'annual_1',
      'annual_2',
      'annual_3',
    ]);
    expect(plans.map((plan) => plan.total), [4900000, 9310000, 13230000]);
    expect(plans.map((plan) => plan.perYear), [4900000, 4655000, 4410000]);
    expect(plans.every((plan) => plan.maxDevices == 2), isTrue);
    expect(
      plans.last.summary(
        businessName: 'کسب‌وکار نمونه',
        customerName: 'امیر',
        customerPhone: '09120000000',
      ),
      contains('همهٔ امکانات'),
    );
  });

  test('Supabase readiness never marks missing setup as ready', () {
    final missing = SupabaseReadinessService.evaluate(
      hasConfig: false,
      urlValid: false,
      healthOk: null,
      initialized: false,
      needsRestart: false,
      signedIn: false,
      businessId: null,
      profileMatchesBusiness: null,
      server: null,
      serverErrorFa: null,
      realtimeActive: false,
      queueCount: 0,
      lastSyncAt: null,
    );
    expect(missing.where((item) => item.ready), isEmpty);

    final ready = SupabaseReadinessService.evaluate(
      hasConfig: true,
      urlValid: true,
      healthOk: true,
      initialized: true,
      needsRestart: false,
      signedIn: true,
      businessId: '11111111-1111-4111-8111-111111111111',
      profileMatchesBusiness: true,
      server: const {
        'schema_ready': true,
        'rls_ready': true,
        'realtime_ready': true,
        'push_ready': true,
        'orders_ready': true,
      },
      serverErrorFa: null,
      realtimeActive: true,
      queueCount: 0,
      lastSyncAt: DateTime(2026, 12, 28),
    );
    expect(ready.every((item) => item.ready), isTrue);
  });

  test('readiness SQL and web push assets are present', () {
    final migration = File(
      'supabase/migrations/20261228040000_datadate_readiness_push_orders.sql',
    ).readAsStringSync();
    expect(
      migration,
      contains('create table if not exists public.device_tokens'),
    );
    expect(
      migration,
      contains('create table if not exists public.subscription_orders'),
    );
    expect(migration, contains('datadate_readiness'));
    expect(migration, contains("'annual_3'"));
    expect(File('web/push-bridge.js').existsSync(), isTrue);
    expect(File('web/datadate-push-sw.js').existsSync(), isTrue);
    expect(
      File('web/index.html').readAsStringSync(),
      contains('datadate-push-sw.js'),
    );
  });
}
