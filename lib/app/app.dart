import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';

import '../features/settings/presentation/providers/settings_provider.dart';
import '../data/local/app_database.dart';
import 'router/app_router.dart';
import 'splash_screen.dart';
import 'theme/app_theme.dart';
import 'theme/theme_splash.dart';
import '../features/onboarding/help_center_page.dart';
import '../features/cloud/update_service.dart';
import 'package:url_launcher/url_launcher.dart';

/// ریشه برنامه با پشتیبانی کامل RTL و تم پویا.
class DataDateApp extends StatefulWidget {
  const DataDateApp({super.key});

  @override
  State<DataDateApp> createState() => _DataDateAppState();
}

class _DataDateAppState extends State<DataDateApp> {
  late final _router = buildRouter(context.read<AppDatabase>());
  bool _startupChecksDone = false;
  bool _splashDone = false;

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsProvider>();
    final palette = settings.palette;
    return MaterialApp.router(
      title: 'دیتادیت — مدیریت پرسنل و کسب‌وکار',
      debugShowCheckedModeBanner: false,
      routerConfig: _router,
      theme: AppTheme.build(palette, formAccentColor: settings.formAccentColor),
      themeAnimationDuration: const Duration(milliseconds: 650),
      themeAnimationCurve: Curves.easeInOutCubic,
      locale: const Locale('fa', 'IR'),
      supportedLocales: const [Locale('fa', 'IR'), Locale('en', 'US')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      builder: (context, child) {
        return Directionality(
          textDirection: TextDirection.rtl,
          child: MediaQuery.withClampedTextScaling(
            minScaleFactor: 1,
            maxScaleFactor: 1.2,
            child: Builder(
              builder: (inner) {
                if (_splashDone && !_startupChecksDone) {
                  _startupChecksDone = true;
                  WidgetsBinding.instance.addPostFrameCallback((_) async {
                    await maybeShowFirstLaunchOnboarding(inner);
                    if (inner.mounted) {
                      await UpdateService.instance.checkAndPrompt(
                        inner,
                        launcher: (url) => launchUrl(
                          Uri.parse(url),
                          mode: LaunchMode.externalApplication,
                        ),
                      );
                    }
                  });
                }
                return Stack(
                  children: [
                    child ?? const SizedBox.shrink(),
                    Positioned.fill(
                      child: ThemeSplash(
                        changeCount: settings.themeChangeCount,
                        origin: settings.themeSplashOrigin,
                        color: palette.background,
                      ),
                    ),
                    if (!_splashDone)
                      Positioned.fill(
                        child: DataDateSplash(
                          onDone: () {
                            if (mounted) setState(() => _splashDone = true);
                          },
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
        );
      },
    );
  }
}
