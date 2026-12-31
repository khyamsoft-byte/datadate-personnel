import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:hugeicons/hugeicons.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import '../../app/theme/app_palette.dart';
import '../../app/theme/app_tokens.dart';
import '../../core/utils/fa_num.dart';
import 'supabase_config_store.dart';
import 'update_launcher_stub.dart'
    if (dart.library.js_interop) 'update_launcher_web.dart'
    as launcher;

/// نسخه فعلی برنامه — تنها محل تعریف (هم‌زمان با pubspec به‌روز شود).
class AppVersion {
  const AppVersion._();

  /// معادل `version: 1.1.15+17` در pubspec.yaml؛ شمارهٔ ساخت باید با هر
  /// انتشار وب بالا برود تا version.json و آدرس فایل اصلی عوض شوند و
  /// کش قدیمی نسخهٔ تازه را پنهان نکند.
  static const String current = '1.1.15';
  static const int build = int.fromEnvironment('BUILD_NUMBER', defaultValue: 5);

  static String get displayFa =>
      'نسخه ${FaNum.convert(current)} (ساخت ${FaNum.ofInt(build)})';
}

/// اطلاعات آخرین نسخه منتشرشده.
class UpdateInfo {
  const UpdateInfo({
    required this.version,
    required this.build,
    required this.changelogFa,
    required this.downloadUrl,
    this.minSupported,
    this.forceUpdate = false,
  });

  final String version;
  final int build;
  final String changelogFa;
  final String downloadUrl;
  final String? minSupported;
  final bool forceUpdate;

  bool get isNewer =>
      UpdateService.compareSemver(version, AppVersion.current) > 0 ||
      (UpdateService.compareSemver(version, AppVersion.current) == 0 &&
          build > AppVersion.build);

  /// به‌روزرسانی اجباری: نسخه فعلی از حداقل پشتیبانی‌شده پایین‌تر است
  /// یا نسخه جدید با پرچم force منتشر شده است.
  bool get isForced =>
      (isNewer && forceUpdate) ||
      (minSupported != null &&
          UpdateService.compareSemver(AppVersion.current, minSupported!) < 0);

  static UpdateInfo? fromJson(Map<String, dynamic> json) {
    final version = json['version']?.toString() ?? '';
    if (version.isEmpty) return null;
    return UpdateInfo(
      version: version,
      build:
          (json['build'] as num?)?.toInt() ??
          int.tryParse('${json['build']}') ??
          0,
      changelogFa:
          json['changelog_fa']?.toString() ??
          json['changelogFa']?.toString() ??
          '',
      downloadUrl:
          json['download_url']?.toString() ??
          json['downloadUrl']?.toString() ??
          '',
      minSupported:
          json['min_supported']?.toString() ?? json['minSupported']?.toString(),
      forceUpdate: json['force_update'] == true || json['forceUpdate'] == true,
    );
  }
}

/// بازکننده لینک دانلود؛ والد می‌تواند url_launcher را تزریق کند:
/// `launcher: (url) => launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication)`
typedef UpdateLauncher = Future<bool> Function(String url);

/// بررسی به‌روزرسانی داخل برنامه.
///
/// منبع اول: جدول `app_versions` در Supabase (app = 'personnel').
/// منبع پشتیبان: آدرس JSON تنظیم‌شده در تنظیمات ابری
/// (SupabaseConfigStore.updateEndpointUrl) با همان فیلدها.
class UpdateService extends ChangeNotifier {
  UpdateService._();

  static final UpdateService instance = UpdateService._();

  static const String appKey = 'personnel';

  final SupabaseConfigStore _store = SupabaseConfigStore.instance;

  UpdateInfo? _latest;
  bool _checking = false;
  String? _lastErrorFa;
  DateTime? _lastCheckedAt;

  UpdateInfo? get latest => _latest;
  bool get checking => _checking;
  String? get lastErrorFa => _lastErrorFa;
  DateTime? get lastCheckedAt => _lastCheckedAt;
  bool get updateAvailable => _latest?.isNewer ?? false;
  bool get forceRequired => _latest?.isForced ?? false;

  /// مقایسه نسخه معنایی (semver)؛ خروجی منفی/صفر/مثبت.
  static int compareSemver(String a, String b) {
    List<int> parts(String v) => v
        .split('+')
        .first
        .split('-')
        .first
        .split('.')
        .map((p) => int.tryParse(p.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0)
        .toList();
    final pa = parts(a);
    final pb = parts(b);
    final len = pa.length > pb.length ? pa.length : pb.length;
    for (var i = 0; i < len; i++) {
      final x = i < pa.length ? pa[i] : 0;
      final y = i < pb.length ? pb[i] : 0;
      if (x != y) return x.compareTo(y);
    }
    return 0;
  }

  /// بررسی نسخه جدید؛ خروجی آخرین نسخه یافت‌شده یا null.
  Future<UpdateInfo?> checkForUpdate() async {
    if (_checking) return _latest;
    _checking = true;
    _lastErrorFa = null;
    notifyListeners();
    try {
      await _store.load();
      UpdateInfo? info;

      // ۰) وب: version.json خود سایت با دورزدن کش؛ اگر بیلد تازه منتشر
      // شده باشد، کاربر به بارگذاری مجدد هدایت می‌شود.
      if (kIsWeb) {
        try {
          final uri = Uri.base.resolve(
            'version.json?ts=${DateTime.now().millisecondsSinceEpoch}',
          );
          final res = await http
              .get(uri, headers: const {'Cache-Control': 'no-cache'})
              .timeout(const Duration(seconds: 8));
          if (res.statusCode >= 200 && res.statusCode < 300) {
            final decoded = jsonDecode(utf8.decode(res.bodyBytes));
            if (decoded is Map) {
              final remoteBuild =
                  int.tryParse('${decoded['build_number']}') ?? 0;
              if (remoteBuild > AppVersion.build) {
                info = UpdateInfo(
                  version: decoded['version']?.toString() ?? AppVersion.current,
                  build: remoteBuild,
                  changelogFa: 'نسخه تازه منتشر شده است.',
                  downloadUrl: '',
                );
              }
            }
          }
        } catch (_) {
          // بررسی وب اختیاری است؛ منابع دیگر ادامه می‌دهند.
        }
      }

      // ۱) Supabase
      if (_store.hasConfig) {
        await _store.initializeIfConfigured();
        final client = _store.client;
        if (client != null) {
          try {
            final row = await client
                .from('app_versions')
                .select(
                  'version, build, min_supported, changelog_fa, download_url, force_update',
                )
                .eq('app', appKey)
                .order('build', ascending: false)
                .limit(1)
                .maybeSingle()
                .timeout(const Duration(seconds: 12));
            if (row != null) info = UpdateInfo.fromJson(row);
          } catch (e) {
            _lastErrorFa = cloudErrorFa(e);
          }
        }
      }

      // ۲) نقطه پایانی JSON پشتیبان
      if (info == null && _store.updateEndpointUrl.isNotEmpty) {
        try {
          final res = await http
              .get(Uri.parse(_store.updateEndpointUrl))
              .timeout(const Duration(seconds: 12));
          if (res.statusCode >= 200 && res.statusCode < 300) {
            final decoded = jsonDecode(utf8.decode(res.bodyBytes));
            if (decoded is Map) {
              info = UpdateInfo.fromJson(decoded.cast<String, dynamic>());
            } else if (decoded is List && decoded.isNotEmpty) {
              final first = decoded.first;
              if (first is Map) {
                info = UpdateInfo.fromJson(first.cast<String, dynamic>());
              }
            }
          } else {
            _lastErrorFa = 'سرور به‌روزرسانی پاسخ نامعتبر داد.';
          }
        } catch (e) {
          _lastErrorFa = cloudErrorFa(e);
        }
      }

      if (info == null && _lastErrorFa == null) {
        _lastErrorFa = _store.hasConfig || _store.updateEndpointUrl.isNotEmpty
            ? 'اطلاعات نسخه جدیدی یافت نشد.'
            : 'برای بررسی به‌روزرسانی، اتصال ابری یا آدرس سرور به‌روزرسانی را تنظیم کنید.';
      }
      _latest = info ?? _latest;
      _lastCheckedAt = DateTime.now();
      return _latest;
    } finally {
      _checking = false;
      notifyListeners();
    }
  }

  /// بررسی و در صورت وجود نسخه جدید، نمایش دیالوگ (یا صفحه اجباری).
  /// [manual] برای دکمه دستی تنظیمات است تا «به‌روز هستید» هم گفته شود.
  Future<void> checkAndPrompt(
    BuildContext context, {
    UpdateLauncher? launcher,
    bool manual = false,
  }) async {
    final info = await checkForUpdate();
    if (!context.mounted) return;
    if (info == null || (!info.isNewer && !info.isForced)) {
      if (manual) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              _lastErrorFa ?? 'برنامه به‌روز است؛ ${AppVersion.displayFa}.',
            ),
          ),
        );
      }
      return;
    }
    if (info.isForced) {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          fullscreenDialog: true,
          builder: (_) => ForceUpdatePage(info: info, launcher: launcher),
        ),
      );
    } else {
      await showUpdateDialog(context, info: info, launcher: launcher);
    }
  }

  Future<void> _startUpdate(
    BuildContext context,
    UpdateInfo info,
    UpdateLauncher? customLauncher,
  ) async {
    if (kIsWeb) {
      // وب: بارگذاری مجدد برای گرفتن نسخه تازه (یا بازکردن لینک در همان زبانه)
      if (info.downloadUrl.isNotEmpty) {
        await launcher.openExternalUrl(info.downloadUrl);
      } else {
        launcher.reloadPage(info.build.toString());
      }
      return;
    }
    final url = info.downloadUrl;
    if (url.isEmpty) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('لینک دانلود نسخه جدید هنوز ثبت نشده است.'),
          ),
        );
      }
      return;
    }
    final opened = customLauncher != null
        ? await customLauncher(url)
        : await launcher.openExternalUrl(url);
    if (!opened && context.mounted) {
      // بدون url_launcher: لینک کپی می‌شود تا کاربر در مرورگر باز کند.
      await Clipboard.setData(ClipboardData(text: url));
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'لینک دانلود کپی شد؛ آن را در مرورگر باز کنید تا نسخه جدید نصب شود.',
            ),
          ),
        );
      }
    }
  }

  /// دیالوگ شیشه‌ای به‌روزرسانی با تغییرات نسخه و دکمه‌های بعداً/اکنون.
  Future<void> showUpdateDialog(
    BuildContext context, {
    required UpdateInfo info,
    UpdateLauncher? launcher,
  }) {
    final pal = context.pal;
    return showDialog<void>(
      context: context,
      barrierDismissible: !info.isForced,
      builder: (dialogContext) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 40),
        child: GlassContainer(
          useOwnLayer: true,
          padding: const EdgeInsets.all(22),
          shape: const LiquidRoundedSuperellipse(borderRadius: 28),
          child: Container(
            decoration: BoxDecoration(
              color: pal.backgroundAlt.withValues(alpha: 0.55),
              borderRadius: BorderRadius.circular(28),
              border: Border.all(color: Colors.white.withValues(alpha: 0.35)),
            ),
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Image.asset(
                    'assets/icons3d/subscription.webp',
                    width: 84,
                    height: 84,
                    cacheWidth: 168,
                    cacheHeight: 168,
                    errorBuilder: (_, __, ___) => HugeIcon(
                      icon: HugeIcons.strokeRoundedDownload01,
                      size: 56,
                      color: pal.primary,
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  'نسخه جدید آماده است',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'Lalezar',
                    fontSize: 22,
                    color: pal.textPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'نسخه ${FaNum.convert(info.version)} '
                  '(ساخت ${FaNum.ofInt(info.build)}) — '
                  'نسخه فعلی شما ${FaNum.convert(AppVersion.current)} است.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12.5,
                    color: pal.textSecondary,
                    height: 1.7,
                  ),
                ),
                if (info.changelogFa.trim().isNotEmpty) ...[
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: pal.surfaceAlt.withValues(alpha: 0.7),
                      borderRadius: BorderRadius.circular(AppRadius.md),
                      border: Border.all(color: pal.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'تغییرات این نسخه',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                            color: pal.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 6),
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxHeight: 180),
                          child: SingleChildScrollView(
                            child: Text(
                              info.changelogFa,
                              style: TextStyle(
                                fontSize: 12.5,
                                color: pal.textSecondary,
                                height: 1.9,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 18),
                FilledButton.icon(
                  onPressed: () async {
                    Navigator.of(dialogContext).pop();
                    await _startUpdate(context, info, launcher);
                  },
                  icon: HugeIcon(
                    icon: HugeIcons.strokeRoundedDownload01,
                    size: 18,
                    color: pal.onPrimary,
                  ),
                  label: Text(
                    kIsWeb ? 'بارگذاری نسخه جدید' : 'دانلود و نصب اکنون',
                  ),
                  style: FilledButton.styleFrom(
                    backgroundColor: pal.primary,
                    foregroundColor: pal.onPrimary,
                    minimumSize: const Size.fromHeight(50),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppRadius.md),
                    ),
                  ),
                ),
                if (!info.isForced) ...[
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: () => Navigator.of(dialogContext).pop(),
                    child: const Text('بعداً'),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// صفحه تمام‌صفحه به‌روزرسانی اجباری (قابل بستن نیست).
class ForceUpdatePage extends StatelessWidget {
  const ForceUpdatePage({super.key, required this.info, this.launcher});

  final UpdateInfo info;
  final UpdateLauncher? launcher;

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: pal.background,
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Image.asset(
                    'assets/icons3d/subscription.webp',
                    width: 120,
                    height: 120,
                    cacheWidth: 240,
                    cacheHeight: 240,
                    errorBuilder: (_, __, ___) => HugeIcon(
                      icon: HugeIcons.strokeRoundedAlertCircle,
                      size: 72,
                      color: pal.warning,
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                Text(
                  'به‌روزرسانی ضروری است',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'Lalezar',
                    fontSize: 26,
                    color: pal.textPrimary,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  'نسخه فعلی شما (${FaNum.convert(AppVersion.current)}) دیگر پشتیبانی نمی‌شود. '
                  'برای ادامه کار، نسخه ${FaNum.convert(info.version)} را نصب کنید.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13,
                    color: pal.textSecondary,
                    height: 1.9,
                  ),
                ),
                if (info.changelogFa.trim().isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: pal.surface,
                      borderRadius: BorderRadius.circular(AppRadius.lg),
                      border: Border.all(color: pal.border),
                    ),
                    child: Text(
                      info.changelogFa,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: pal.textSecondary,
                        height: 1.9,
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 24),
                FilledButton.icon(
                  onPressed: () => UpdateService.instance._startUpdate(
                    context,
                    info,
                    launcher,
                  ),
                  icon: HugeIcon(
                    icon: HugeIcons.strokeRoundedDownload01,
                    size: 18,
                    color: pal.onPrimary,
                  ),
                  label: Text(
                    kIsWeb ? 'بارگذاری نسخه جدید' : 'دانلود نسخه جدید',
                  ),
                  style: FilledButton.styleFrom(
                    backgroundColor: pal.primary,
                    foregroundColor: pal.onPrimary,
                    minimumSize: const Size.fromHeight(54),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppRadius.md),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// دکمه بررسی دستی به‌روزرسانی + نمایش نسخه فعلی (برای صفحه تنظیمات).
class UpdateCheckTile extends StatefulWidget {
  const UpdateCheckTile({super.key, this.launcher});

  final UpdateLauncher? launcher;

  @override
  State<UpdateCheckTile> createState() => _UpdateCheckTileState();
}

class _UpdateCheckTileState extends State<UpdateCheckTile> {
  final UpdateService _service = UpdateService.instance;

  @override
  void initState() {
    super.initState();
    _service.addListener(_onChanged);
  }

  @override
  void dispose() {
    _service.removeListener(_onChanged);
    super.dispose();
  }

  void _onChanged() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final latest = _service.latest;
    final subtitle = _service.checking
        ? 'در حال بررسی نسخه جدید…'
        : _service.updateAvailable
        ? 'نسخه ${FaNum.convert(latest!.version)} آماده نصب است.'
        : _service.lastErrorFa ?? AppVersion.displayFa;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: pal.surface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: pal.border),
      ),
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: pal.purpleSoft,
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            child: Center(
              child: HugeIcon(
                icon: HugeIcons.strokeRoundedDownload01,
                size: 22,
                color: pal.primaryDeep,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'به‌روزرسانی برنامه',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: pal.textPrimary,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontSize: 11.5,
                    color: pal.textMuted,
                    height: 1.6,
                  ),
                ),
                Text(
                  AppVersion.displayFa,
                  style: TextStyle(fontSize: 11, color: pal.textMuted),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          FilledButton(
            onPressed: _service.checking
                ? null
                : () => _service.checkAndPrompt(
                    context,
                    launcher: widget.launcher,
                    manual: true,
                  ),
            style: FilledButton.styleFrom(
              backgroundColor: pal.primaryDeep,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppRadius.md),
              ),
            ),
            child: _service.checking
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Text('بررسی'),
          ),
        ],
      ),
    );
  }
}
