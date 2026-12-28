import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:datetime/features/business/business_models.dart';
import 'package:datetime/features/business/business_provider.dart';
import 'package:datetime/features/business/subscription_page.dart';

void main() {
  test('annual license: two devices max, third blocked in Persian', () async {
    SharedPreferences.setMockInitialValues({});
    final provider = BusinessSuiteProvider();
    await Future<void>.delayed(const Duration(milliseconds: 50));
    LicenseDevice dev(String id, {bool current = false}) => LicenseDevice(
          id: id,
          name: 'گوشی $id',
          platform: 'android',
          connectedAt: DateTime.now(),
          isCurrent: current,
        );
    expect(
      await provider.activateAnnualLicense(
          key: 'DD-TEST-1234', currentDevice: dev('1', current: true)),
      isNull,
    );
    expect(provider.annualLicense.isActive, isTrue);
    expect(provider.annualLicense.daysLeft, greaterThan(360));
    expect(await provider.addLicenseDevice(dev('2')), isNull);
    final blocked = await provider.addLicenseDevice(dev('3'));
    expect(blocked, contains('دو دستگاه'));
    expect(provider.annualLicense.devices.length, 2);
    await provider.disconnectLicenseDevice('2');
    expect(await provider.addLicenseDevice(dev('3')), isNull);
    expect(AnnualLicense.maxDevices, 2);
  });

  testWidgets('capture annual license page mobile', (tester) async {
    late BusinessSuiteProvider provider;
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
    SharedPreferences.setMockInitialValues({});
    provider = BusinessSuiteProvider();
    await Future<void>.delayed(const Duration(milliseconds: 50));
    await provider.activateAnnualLicense(
      key: 'DD-TEST-7K2P',
      currentDevice: LicenseDevice(
        id: 'dev-1',
        name: 'همین گوشی',
        platform: 'android',
        connectedAt: DateTime.now(),
        isCurrent: true,
      ),
    );
    });
    tester.view.physicalSize = const Size(780, 1688);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final key = GlobalKey();
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: provider,
        child: MaterialApp.router(
          debugShowCheckedModeBanner: false,
          routerConfig: GoRouter(routes: [
            GoRoute(path: '/', builder: (_, __) => Directionality(
            textDirection: TextDirection.rtl,
            child: RepaintBoundary(key: key, child: const SubscriptionPage()),
          )),
          ]),
        ),
      ),
    );
    await tester.runAsync(() async {
      for (final a in ['license-diamond','license-ticket','license-key']) {
        await rootBundle.load('assets/icons3d/$a.webp');
      }
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.pump(const Duration(milliseconds: 900));
    await tester.pump(const Duration(milliseconds: 900));
    expect(find.text('لایسنس سالانه'), findsWidgets);
    expect(find.textContaining('دستگاه ۱'), findsOneWidget);
    expect(find.textContaining('دستگاه ۲'), findsOneWidget);
    final boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 2);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      await File('ui-preview/25-annual-license-mobile.png')
          .writeAsBytes(bytes!.buffer.asUint8List());
    });
  });
}
