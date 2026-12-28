import 'dart:io';
import 'dart:ui' as ui;

import 'package:datetime/data/local/app_database.dart';
import 'package:datetime/features/business/ai_settings_card.dart';
import 'package:datetime/features/business/backup_page.dart';
import 'package:datetime/features/business/business_provider.dart';
import 'package:datetime/features/business/pdf_template_settings_page.dart';
import 'package:datetime/features/business/subscription_page.dart';
import 'package:datetime/features/business/widgets.dart';
import 'package:datetime/core/widgets/app_page.dart';
import 'package:datetime/features/cloud/supabase_readiness.dart';
import 'package:datetime/features/employees/presentation/pages/employees_page.dart';
import 'package:datetime/features/notifications/push_notifications_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/seeded_database.dart';

Future<void> _fonts() async {
  for (final entry in {
    'Vazirmatn': [
      'assets/fonts/Vazirmatn-Regular.ttf',
      'assets/fonts/Vazirmatn-Bold.ttf',
    ],
    'Lalezar': ['assets/fonts/Lalezar-Regular.ttf'],
  }.entries) {
    final loader = FontLoader(entry.key);
    for (final path in entry.value) {
      final bytes = await File(path).readAsBytes();
      loader.addFont(Future.value(ByteData.view(bytes.buffer)));
    }
    await loader.load();
  }
}

Future<void> _capture(
  WidgetTester tester,
  GlobalKey key,
  String path, {
  double scroll = 0,
  String? tapText,
}) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 350)),
  );
  await tester.pump(const Duration(milliseconds: 900));
  await tester.pump(const Duration(milliseconds: 900));
  if (tapText != null) {
    await tester.tap(find.text(tapText));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 350)),
    );
    await tester.pump(const Duration(milliseconds: 900));
  }
  if (scroll != 0) {
    await tester.dragFrom(const Offset(195, 650), Offset(0, -scroll));
    await tester.pump(const Duration(milliseconds: 900));
    await tester.pump(const Duration(milliseconds: 900));
  }
  final boundary =
      key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 2);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    await File(path).writeAsBytes(bytes!.buffer.asUint8List());
  });
  expect(tester.takeException(), isNull, reason: path);
}

Widget _app({
  required BusinessSuiteProvider provider,
  required AppDatabase database,
  required GlobalKey key,
  required Widget page,
}) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider<BusinessSuiteProvider>.value(value: provider),
      ChangeNotifierProvider<AppDatabase>.value(value: database),
    ],
    child: MaterialApp.router(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(fontFamily: 'Vazirmatn'),
      routerConfig: GoRouter(
        routes: [
          GoRoute(
            path: '/',
            builder: (_, __) => Directionality(
              textDirection: TextDirection.rtl,
              child: RepaintBoundary(key: key, child: page),
            ),
          ),
          GoRoute(
            path: '/employees/:id',
            builder: (_, __) => const SizedBox.shrink(),
          ),
          GoRoute(
            path: '/business-profile',
            builder: (_, __) => const SizedBox.shrink(),
          ),
          GoRoute(path: '/ai', builder: (_, __) => const SizedBox.shrink()),
        ],
      ),
    ),
  );
}

void main() {
  testWidgets('capture tomorrow readiness pages', (tester) async {
    late BusinessSuiteProvider provider;
    late AppDatabase database;
    await tester.runAsync(() async {
      await _fonts();
      SharedPreferences.setMockInitialValues({'onboarding_seen': true});
      provider = BusinessSuiteProvider();
      database = seededTestDatabase();
      await Future<void>.delayed(const Duration(milliseconds: 120));
      await provider.checkIn(
        employeeId: 'emp-shima',
        employeeName: 'شیما کوه‌ساری',
        expectedStartMinutes: 540,
        expectedEndMinutes: 1080,
      );
      await provider.checkIn(
        employeeId: 'emp-zahra',
        employeeName: 'زهرا محمدی',
        expectedStartMinutes: 540,
        expectedEndMinutes: 1080,
      );
      await provider.checkIn(
        employeeId: 'emp-sara',
        employeeName: 'سارا احمدی',
        expectedStartMinutes: 540,
        expectedEndMinutes: 1080,
      );
    });
    tester.view.physicalSize = const Size(780, 1688);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);

    Future<void> shot(
      Widget page,
      String path, {
      double scroll = 0,
      String? tapText,
    }) async {
      final key = GlobalKey();
      await tester.pumpWidget(
        _app(provider: provider, database: database, key: key, page: page),
      );
      await _capture(tester, key, path, scroll: scroll, tapText: tapText);
    }

    await shot(
      const PushNotificationsPage(),
      'ui-preview/68-push-notifications-mobile.png',
    );
    await shot(
      const PdfTemplateSettingsPage(),
      'ui-preview/69-pdf-template-settings-mobile.png',
    );
    await shot(
      const PageScaffold(
        title: 'تنظیمات ابری',
        subtitle: 'اتصال، همگام‌سازی و پشتیبان‌گیری',
        showBackButton: true,
        showGlobalSearch: false,
        child: SupabaseReadinessCard(),
      ),
      'ui-preview/70-supabase-readiness-mobile.png',
      tapText: 'بررسی آمادگی اتصال',
    );
    await shot(
      const BackupPage(),
      'ui-preview/71-backup-integrity-mobile.png',
      scroll: 430,
    );
    await shot(
      BizScaffold(
        title: 'تنظیمات هوش مصنوعی',
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 36),
          children: const [AiSettingsCard(showAssistantLink: true)],
        ),
      ),
      'ui-preview/72-ai-settings-mobile.png',
      scroll: 520,
    );
    await shot(
      const SubscriptionPage(),
      'ui-preview/73-subscription-sales-mobile.png',
      scroll: 980,
    );
    await shot(
      const EmployeesPage(),
      'ui-preview/74-personnel-overlapping-profiles-mobile.png',
    );
  });
}
