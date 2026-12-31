import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:datetime/app/theme/app_palette.dart';
import 'package:datetime/app/theme/app_theme.dart';
import 'package:datetime/core/widgets/cube_clock.dart';
import 'package:datetime/data/local/app_database.dart';
import 'package:datetime/data/repositories/settings_repository.dart';
import 'package:datetime/features/business/business_provider.dart';
import 'package:datetime/features/business/settings_models.dart';
import 'package:datetime/features/dashboard/market_prices.dart';
import 'package:datetime/features/dashboard/presentation/pages/dashboard_page.dart';
import 'package:datetime/features/dashboard/presentation/providers/dashboard_provider.dart';
import 'package:datetime/features/settings/presentation/pages/settings_page.dart';
import 'package:datetime/features/settings/presentation/providers/settings_provider.dart';

const _payload = '''
{"data":[
 {"symbol":"USD","price":294940,"unit":"toman","change_percent":0.49,"updated_at":"2026-12-31T18:42:53+03:30"},
 {"symbol":"AYAR18","price":25330800,"unit":"toman","change_percent":0.29,"updated_at":"2026-12-31T18:42:53+03:30"},
 {"symbol":"EUR","price":315560,"unit":"toman","change_percent":0.85,"updated_at":"2026-12-31T18:42:53+03:30"}
],"count":2}
''';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('dashboard settings defaults and JSON round trip', () {
    const defaults = DashboardSettings();
    expect(defaults.showGoldPrice, isTrue);
    expect(defaults.showDollarPrice, isTrue);
    expect(defaults.showSilverPrice, isTrue);
    expect(defaults.showEuroPrice, isTrue);
    expect(defaults.cubeClockEnabled, isTrue);
    expect(defaults.marketRefresh, MarketRefreshInterval.minutes15);
    const custom = AppSettings(
      dashboard: DashboardSettings(
        showGoldPrice: false,
        showSilverPrice: false,
        cubeClockSpeed: CubeClockSpeed.fast,
        marketRefresh: MarketRefreshInterval.manual,
      ),
    );
    final restored = AppSettings.fromJson(
      Map<String, dynamic>.from(jsonDecode(jsonEncode(custom.toJson())) as Map),
    );
    expect(restored.dashboard.showGoldPrice, isFalse);
    expect(restored.dashboard.showSilverPrice, isFalse);
    expect(restored.dashboard.cubeClockSpeed, CubeClockSpeed.fast);
    expect(restored.dashboard.marketRefresh, MarketRefreshInterval.manual);
  });

  test('market parser, formatting, cache and failure keep last price', () async {
    SharedPreferences.setMockInitialValues({});
    final parsed = MarketPriceService.parse(_payload);
    expect(parsed.gold18?.priceToman, 25330800);
    expect(parsed.dollar?.priceToman, 294940);
    expect(parsed.euro?.priceToman, 315560);
    final silver = MarketPriceService.parseSilver(
      '{"item":{"id":"silver-999","price":438210,"change_pct":6.17,"updated_utc":"2026-12-31T15:13:27"}}',
    );
    expect(silver?.priceToman, 438210);
    expect(formatMarketPrice(25330800), '۲۵٬۳۳۰٬۸۰۰ تومان');

    var fail = false;
    final service = MarketPriceService(
      fetchBody: () async {
        if (fail) throw StateError('offline');
        return _payload;
      },
    );
    await service.refresh(force: true);
    expect(service.prices.hasAny, isTrue);
    fail = true;
    await service.refresh(force: true);
    expect(service.failed, isTrue);
    expect(service.prices.dollar?.priceToman, 294940);

    final cachedService = MarketPriceService(fetchBody: () async => _payload);
    await cachedService.loadCache();
    expect(cachedService.prices.fromCache, isTrue);
    expect(cachedService.prices.gold18?.priceToman, 25330800);
  });

  testWidgets('cube clock and market cards render; capture dashboard/settings', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.runAsync(() async {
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
    });
    tester.view.physicalSize = const Size(780, 1688);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);

    final db = AppDatabase();
    final business = BusinessSuiteProvider()..loaded = true;
    final dashboard = DashboardProvider(business, db);
    final settings = SettingsProvider(LocalSettingsRepository(db), db);
    addTearDown(dashboard.dispose);
    final key = GlobalKey();

    // قیمت نمونه فقط داخل تست/اسکرین‌شات است و از پاسخ واقعی منبع در
    // زمان پیاده‌سازی گرفته شده؛ اپ واقعی آن را از شبکه/کش می‌خواند.
    final parsed = MarketPriceService.parse(_payload);
    MarketPriceService.instance.prices = MarketPrices(
      gold18: parsed.gold18,
      dollar: parsed.dollar,
      euro: parsed.euro,
      silver999: MarketPriceService.parseSilver(
        '{"item":{"id":"silver-999","price":438210,"change_pct":6.17,"updated_utc":"2026-12-31T15:13:27"}}',
      ),
      fetchedAt: parsed.fetchedAt,
    );

    Widget app(AppPalette pal, Widget home) => MultiProvider(
      providers: [
        ChangeNotifierProvider<AppDatabase>.value(value: db),
        ChangeNotifierProvider<BusinessSuiteProvider>.value(value: business),
        ChangeNotifierProvider<DashboardProvider>.value(value: dashboard),
        ChangeNotifierProvider<SettingsProvider>.value(value: settings),
      ],
      child: MaterialApp.router(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.build(pal),
        routerConfig: GoRouter(
          routes: [
            GoRoute(
              path: '/',
              builder: (context, state) => Directionality(
                textDirection: TextDirection.rtl,
                child: RepaintBoundary(
                  key: key,
                  child: ColoredBox(color: pal.background, child: home),
                ),
              ),
            ),
          ],
        ),
      ),
    );

    Future<void> capture(String name) async {
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 450)),
      );
      await tester.pump(const Duration(milliseconds: 900));
      final boundary =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      await tester.runAsync(() async {
        final image = await boundary.toImage(pixelRatio: 2);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        await File(
          'ui-preview/$name.png',
        ).writeAsBytes(bytes!.buffer.asUint8List());
      });
    }

    for (final pal in AppPalette.all) {
      final tag = pal.isDark ? 'dark' : 'light';
      await tester.pumpWidget(app(pal, const DashboardPage()));
      await tester.pump(const Duration(milliseconds: 900));
      expect(find.byType(CubeClock), findsOneWidget);
      expect(
        find.byKey(const ValueKey('dashboard-market-prices')),
        findsOneWidget,
      );
      expect(find.text('طلای ۱۸ عیار'), findsOneWidget);
      expect(find.text('دلار'), findsOneWidget);
      expect(find.text('نقره ۹۹۹'), findsOneWidget);
      expect(find.text('یورو'), findsOneWidget);
      await capture('120-dashboard-market-cube-$tag');
      await tester.scrollUntilVisible(
        find.text('فاکتورهای سررسیدگذشته'),
        350,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('فاکتورهای سررسیدگذشته'), findsOneWidget);
      await capture('122-overdue-invoices-red-glass-$tag');

      await tester.pumpWidget(app(pal, const SettingsPage()));
      await tester.pump(const Duration(milliseconds: 500));
      await tester.scrollUntilVisible(
        find.text('چرخش ساعت مکعبی'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('قیمت طلای ۱۸ عیار'), findsOneWidget);
      expect(find.text('قیمت نقره ۹۹۹'), findsOneWidget);
      expect(find.text('قیمت یورو'), findsOneWidget);
      expect(find.text('به‌روزرسانی قیمت‌ها'), findsOneWidget);
      await capture('121-dashboard-market-settings-$tag');
    }
  });
}
