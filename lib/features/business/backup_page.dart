import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../app/theme/app_palette.dart';
import '../../core/utils/fa_num.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/jalali.dart';
import 'backup_integrity.dart';
import 'backup_service.dart';
import 'business_provider.dart';
import 'image_picker_helper.dart';
import 'invoice_pdf.dart';
import 'widgets.dart';

/// پشتیبان‌گیری گوگل درایو + خروجی/ورودی فایل JSON محلی.
class BackupPage extends StatefulWidget {
  const BackupPage({super.key});

  @override
  State<BackupPage> createState() => _BackupPageState();
}

class _BackupPageState extends State<BackupPage> {
  final _service = BackupService.instance;
  List<DriveBackupFile> _backups = [];
  bool _busy = false;
  bool _checking = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    await _service.signInSilently();
    if (!mounted) return;
    setState(() => _checking = false);
    if (_service.isConnected) {
      await _refreshList();
      await _maybeAutoBackup();
    }
  }

  Future<void> _maybeAutoBackup() async {
    final provider = context.read<BusinessSuiteProvider>();
    if (!provider.backupDue || !_service.isConnected) return;
    try {
      await _service.uploadBackup(provider.exportJson());
      await provider.markBackupDone();
      await _service.pruneBackups(keep: provider.backupRetentionCount);
      if (mounted) {
        showBizSnack(context, 'پشتیبان‌گیری خودکار انجام شد.');
        await _refreshList();
      }
    } catch (_) {
      // پشتیبان خودکار بی‌صداست؛ خطا در تلاش دستی نمایش داده می‌شود.
    }
  }

  Future<void> _refreshList() async {
    if (!_service.isConnected) return;
    try {
      final list = await _service.listBackups();
      if (mounted) {
        setState(() {
          _backups = list;
          _error = null;
        });
      }
    } on BackupException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
    } on BackupException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) {
        setState(
          () =>
              _error = 'عملیات انجام نشد؛ اینترنت را بررسی و دوباره تلاش کنید.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<bool> _confirmRestore(BackupSummary summary, String source) async {
    final counts = BackupIntegrity.countLabelsFa.entries
        .where((entry) => (summary.counts[entry.key] ?? 0) > 0)
        .map(
          (entry) =>
              '${entry.value}: ${FaNum.ofInt(summary.counts[entry.key] ?? 0)}',
        )
        .join('، ');
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('بازیابی پشتیبان', style: lalezar(18, ctx.pal.textPrimary)),
        content: Text(
          'منبع: $source\n'
          'نسخهٔ قالب: ${FaNum.ofInt(summary.schemaVersion)}'
          '${summary.createdAt == null ? '' : '\nتاریخ ساخت: ${Fmt.jalaliDateTime(summary.createdAt!)}'}\n'
          'رکوردها: ${counts.isEmpty ? 'بدون رکورد اصلی' : counts}\n'
          'یکپارچگی: ${summary.checksumVerified ? 'چک‌سام SHA-256 تأیید شد' : summary.checksumShort}\n\n'
          'داده‌های فعلی این دستگاه با این پشتیبان جایگزین می‌شود. ادامه می‌دهید؟',
          style: vazir(13.5, ctx.pal.textPrimary, height: 1.8),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text('لغو', style: vazir(13, ctx.pal.textSecondary)),
          ),
          BizButton(
            label: 'بازیابی و جایگزینی',
            onPressed: () => Navigator.pop(ctx, true),
          ),
        ],
      ),
    );
    return confirmed == true;
  }

  Future<void> _restore(DriveBackupFile file) async {
    await _run(() async {
      final json = await _service.downloadBackup(file.id);
      if (!mounted) return;
      final provider = context.read<BusinessSuiteProvider>();
      final summary = provider.inspectBackup(json);
      if (!await _confirmRestore(summary, file.name) || !mounted) return;
      await provider.importJson(json);
      if (mounted) showBizSnack(context, 'پشتیبان بازیابی شد.');
    });
  }

  Future<void> _importFromPaste() async {
    final controller = TextEditingController();
    final text = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          'ورود فایل پشتیبان',
          style: lalezar(18, ctx.pal.textPrimary),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'متن JSON پشتیبان را بچسبانید؛ پیش از جایگزینی، خلاصه و چک‌سام آن بررسی می‌شود.',
              style: vazir(12.5, ctx.pal.textSecondary),
            ),
            const SizedBox(height: 10),
            BizTextField(
              controller: controller,
              label: 'متن JSON',
              maxLines: 6,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text('لغو', style: vazir(13, ctx.pal.textSecondary)),
          ),
          BizButton(
            label: 'بررسی فایل',
            onPressed: () => Navigator.pop(ctx, controller.text),
          ),
        ],
      ),
    );
    if (text == null || text.trim().isEmpty || !mounted) return;
    await _importJson(text);
  }

  Future<void> _importJson(String text) async {
    await _run(() async {
      try {
        final provider = context.read<BusinessSuiteProvider>();
        final summary = provider.inspectBackup(text.trim());
        if (!await _confirmRestore(summary, 'فایل محلی JSON') || !mounted) {
          return;
        }
        await provider.importJson(text.trim());
      } on FormatException catch (e) {
        throw BackupException(e.message);
      }
      if (mounted) showBizSnack(context, 'پشتیبان محلی بازیابی شد.');
    });
  }

  Widget _heroStat(String label, String value) {
    return GlassPanel(
      dark: true,
      radius: 16,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
      child: Column(
        children: [
          Text(
            value,
            style: vazir(13, Colors.white, weight: FontWeight.w800),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 3),
          Text(
            label,
            style: vazir(11, Colors.white70),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  String _sizeLabel(int? bytes) {
    if (bytes == null) return 'حجم نامشخص';
    if (bytes < 1024) return '${FaNum.ofInt(bytes)} بایت';
    return '${FaNum.convert((bytes / 1024).toStringAsFixed(1).replaceAll('.', '٫'))} کیلوبایت';
  }

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final provider = context.watch<BusinessSuiteProvider>();
    final connected = _service.isConnected;

    return BizScaffold(
      title: 'پشتیبان‌گیری',
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 36),
        children: [
          BizHero(
            title: 'پشتیبان امن در گوگل درایو',
            subtitle: 'فاکتورها، مشتری‌ها، کالا، حضور، چک‌ها و تنظیمات',
            trailing: const Biz3dIcon('backup', size: 88),
            child: Row(
              children: [
                Expanded(
                  child: _heroStat(
                    'آخرین بکاپ',
                    provider.lastBackupAt == null
                        ? 'هنوز نگرفته‌ای'
                        : Fmt.jalaliDate(provider.lastBackupAt!),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _heroStat(
                    'بکاپ خودکار',
                    provider.backupSchedule.label,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _heroStat(
                    'نسخه‌های درایو',
                    FaNum.ofInt(_backups.length),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          if (_checking)
            const SizedBox(height: 240, child: BizSkeletonList(count: 2))
          else ...[
            BizCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      HugeIcon(
                        icon: connected
                            ? HugeIcons.strokeRoundedCheckmarkCircle02
                            : HugeIcons.strokeRoundedLock,
                        color: connected ? pal.success : pal.warning,
                        size: 24,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              connected ? 'متصل به گوگل درایو' : 'متصل نیستید',
                              style: vazir(
                                14.5,
                                pal.textPrimary,
                                weight: FontWeight.w800,
                              ),
                            ),
                            if (connected)
                              Align(
                                alignment: Alignment.centerRight,
                                child: LtrText(
                                  _service.email ?? '',
                                  style: vazir(12.5, pal.textSecondary),
                                ),
                              )
                            else
                              Text(
                                'برای پشتیبان‌گیری ابری، حساب گوگل را متصل کنید.',
                                style: vazir(12.5, pal.textSecondary),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  if (!connected)
                    BizButton(
                      label: 'اتصال حساب گوگل',
                      icon: HugeIcons.strokeRoundedLogin03,
                      expand: true,
                      onPressed: _busy
                          ? null
                          : () => _run(() async {
                              await _service.connect();
                              if (mounted) setState(() {});
                              await _refreshList();
                              await _maybeAutoBackup();
                            }),
                    )
                  else
                    Row(
                      children: [
                        Expanded(
                          child: BizButton(
                            label: 'پشتیبان‌گیری اکنون',
                            icon: HugeIcons.strokeRoundedUpload04,
                            expand: true,
                            onPressed: _busy
                                ? null
                                : () => _run(() async {
                                    await _service.uploadBackup(
                                      provider.exportJson(),
                                    );
                                    await provider.markBackupDone();
                                    final pruned = await _service.pruneBackups(
                                      keep: provider.backupRetentionCount,
                                    );
                                    await _refreshList();
                                    if (pruned > 0 && context.mounted) {
                                      showBizSnack(
                                        context,
                                        '${FaNum.ofInt(pruned)} نسخهٔ قدیمی طبق سیاست نگهداری حذف شد.',
                                      );
                                    }
                                    if (context.mounted) {
                                      showBizSnack(
                                        context,
                                        'پشتیبان در درایو ذخیره شد.',
                                      );
                                    }
                                  }),
                          ),
                        ),
                        const SizedBox(width: 10),
                        BizButton(
                          label: 'قطع اتصال',
                          icon: HugeIcons.strokeRoundedLogout03,
                          dark: true,
                          onPressed: _busy
                              ? null
                              : () => _run(() async {
                                  await _service.disconnect();
                                  if (mounted) {
                                    setState(() => _backups = []);
                                  }
                                }),
                        ),
                      ],
                    ),
                  if (provider.lastBackupAt != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: Text(
                        'آخرین پشتیبان: ${Fmt.jalaliDateTime(provider.lastBackupAt!)}',
                        style: vazir(12.5, pal.textSecondary),
                      ),
                    ),
                ],
              ),
            ),
            const SectionTitle('پشتیبان‌گیری خودکار'),
            BizCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final schedule in BackupSchedule.values)
                        BizChip(
                          label: schedule.label,
                          color: BizColors.limeDeep,
                          selected: provider.backupSchedule == schedule,
                          onTap: () => provider.setBackupSchedule(schedule),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'هنگام باز شدن برنامه، اگر موعد پشتیبان رسیده و حساب متصل باشد، پشتیبان به‌صورت خودکار گرفته می‌شود.',
                    style: vazir(12, pal.textSecondary),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'نگهداری نسخه‌های درایو',
                    style: vazir(
                      13.5,
                      pal.textPrimary,
                      weight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final keep in const [3, 5, 10, 20, 50])
                        BizChip(
                          label: '${FaNum.ofInt(keep)} نسخهٔ آخر',
                          color: BizColors.limeDeep,
                          selected: provider.backupRetentionCount == keep,
                          onTap: () => provider.setBackupRetentionCount(keep),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'پس از هر پشتیبان‌گیری موفق، نسخه‌های قدیمی‌تر از این تعداد از پوشهٔ پنهان برنامه در درایو حذف می‌شوند.',
                    style: vazir(12, pal.textSecondary, height: 1.7),
                  ),
                ],
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 14),
              BizErrorRetry(message: _error!, onRetry: _refreshList),
            ],
            if (_busy)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 16),
                child: Center(
                  child: CircularProgressIndicator(color: BizColors.limeDeep),
                ),
              ),
            const SectionTitle('پشتیبان‌های درایو'),
            if (!connected)
              const SizedBox(
                height: 320,
                child: BizEmptyState(
                  icon3d: 'backup',
                  title: 'برای دیدن پشتیبان‌ها متصل شوید',
                  message:
                      'پشتیبان‌ها در پوشه پنهان برنامه در گوگل درایو شما نگهداری می‌شوند.',
                ),
              )
            else if (_backups.isEmpty)
              const SizedBox(
                height: 320,
                child: BizEmptyState(
                  icon3d: 'backup',
                  title: 'هنوز پشتیبانی در درایو نیست',
                  message: 'با دکمه «پشتیبان‌گیری اکنون» اولین نسخه را بسازید.',
                ),
              )
            else
              for (final file in _backups)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: BizCard(
                    child: Row(
                      children: [
                        const Biz3dIcon('backup', size: 52),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                file.name,
                                style: vazir(
                                  12.5,
                                  pal.textPrimary,
                                  weight: FontWeight.w700,
                                ),
                              ),
                              Text(
                                '${file.modifiedTime == null ? '' : Fmt.jalaliDateTime(file.modifiedTime!)} | ${_sizeLabel(file.sizeBytes)}',
                                style: vazir(12, pal.textSecondary),
                              ),
                            ],
                          ),
                        ),
                        BizChip(
                          label: 'بازیابی',
                          color: BizColors.limeDeep,
                          onTap: _busy ? null : () => _restore(file),
                        ),
                        IconButton(
                          tooltip: 'حذف پشتیبان',
                          onPressed: _busy
                              ? null
                              : () => _run(() async {
                                  await _service.deleteBackup(file.id);
                                  await _refreshList();
                                  if (context.mounted) {
                                    showBizSnack(context, 'پشتیبان حذف شد.');
                                  }
                                }),
                          icon: HugeIcon(
                            icon: HugeIcons.strokeRoundedDelete02,
                            color: pal.danger,
                            size: 20,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

            const SectionTitle('مهاجرت و وارد کردن داده'),
            BizCard(
              glass: true,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (i, step) in const [
                    'حساب گوگل را متصل کن؛ فقط به پوشهٔ پنهان همین برنامه در درایو دسترسی داریم، نه بقیهٔ فایل‌هایت.',
                    'از فهرست پشتیبان‌های درایو، جدیدترین نسخه را انتخاب و «بازیابی» را بزن؛ دادهٔ فعلی جایگزین می‌شود.',
                    'اگر فایل پشتیبان JSON داری، از بخش «فایل محلی JSON» آن را انتخاب یا بچسبان.',
                    'برای آوردن کالا و مشتری از اکسل، از ایمپورت چهارمرحله‌ای استفاده کن.',
                  ].indexed)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 28,
                            height: 28,
                            decoration: const BoxDecoration(
                              color: BizColors.blackGlass,
                              shape: BoxShape.circle,
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              FaNum.ofInt(i + 1),
                              style: vazir(
                                12.5,
                                BizColors.lime,
                                weight: FontWeight.w800,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              step,
                              style: vazir(12.5, pal.textPrimary),
                            ),
                          ),
                        ],
                      ),
                    ),
                  BizButton(
                    label: 'ایمپورت کالا و مشتری از اکسل',
                    icon: HugeIcons.strokeRoundedFileImport,
                    expand: true,
                    onPressed: () => context.go('/import'),
                  ),
                ],
              ),
            ),
            const SectionTitle('فایل محلی JSON'),
            BizCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      BizButton(
                        label: 'خروجی فایل پشتیبان',
                        icon: HugeIcons.strokeRoundedDownload04,
                        onPressed: () => shareTextFile(
                          BackupService.backupFileName(),
                          provider.exportJson(),
                          mimeType: 'application/json',
                          subject: 'پشتیبان دیتادیت',
                        ),
                      ),
                      BizButton(
                        label: 'ورود با چسباندن JSON',
                        icon: HugeIcons.strokeRoundedUpload04,
                        dark: true,
                        onPressed: _busy ? null : _importFromPaste,
                      ),
                      if (imagePickSupported)
                        BizButton(
                          label: 'انتخاب فایل JSON',
                          icon: HugeIcons.strokeRoundedFileDownload,
                          onPressed: _busy
                              ? null
                              : () async {
                                  final text = await pickTextFile();
                                  if (text != null && mounted) {
                                    await _importJson(text);
                                  }
                                },
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'فایل نسخهٔ ۲ مانیفست و چک‌سام SHA-256 دارد و خرابی آن پیش از بازیابی تشخیص داده می‌شود؛ اما رمزگذاری با رمز عبور هنوز فعال نیست، پس فایل را در جای امن نگه دارید. '
                    'تاریخ امروز: ${JalaliDate.today().long}',
                    style: vazir(12, pal.warning),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
