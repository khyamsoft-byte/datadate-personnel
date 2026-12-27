import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';

import '../features/settings/presentation/providers/settings_provider.dart';
import '../data/mock/app_database.dart';
import 'router/app_router.dart';
import 'theme/app_theme.dart';
import '../features/onboarding/help_center_page.dart';
import '../features/cloud/update_service.dart';
import 'package:url_launcher/url_launcher.dart';

/// ریشه برنامه با پشتیبانی کامل RTL و تم پویا.
class DateTimeApp extends StatefulWidget {
  const DateTimeApp({super.key});

  @override
  State<DateTimeApp> createState() => _DateTimeAppState();
}

class _DateTimeAppState extends State<DateTimeApp> {
  late final _router = buildRouter(context.read<AppDatabase>());
  bool _startupChecksDone = false;

  @override
  Widget build(BuildContext context) {
    final palette = context.watch<SettingsProvider>().palette;
    return MaterialApp.router(
      title: 'دیتادیت — مدیریت پرسنل و کسب‌وکار',
      debugShowCheckedModeBanner: false,
      routerConfig: _router,
      theme: AppTheme.build(palette, formAccentColor: context.watch<SettingsProvider>().formAccentColor),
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
            child: Builder(builder: (inner) {
              if (!_startupChecksDone) {
                _startupChecksDone = true;
                WidgetsBinding.instance.addPostFrameCallback((_) async {
                  await maybeShowFirstLaunchOnboarding(inner);
                  if (inner.mounted) {
                    await UpdateService.instance.checkAndPrompt(inner,
                        launcher: (url) => launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication));
                  }
                });
              }
              return child ?? const SizedBox.shrink();
            }),
          ),
        );
      },
    );
  }
}
