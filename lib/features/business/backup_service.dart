import 'dart:convert';

import 'package:extension_google_sign_in_as_googleapis_auth/extension_google_sign_in_as_googleapis_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:googleapis/drive/v3.dart' as drive;

import 'backup_integrity.dart';

/// خطای فارسی پشتیبان‌گیری برای نمایش مستقیم به کاربر.
class BackupException implements Exception {
  const BackupException(this.message);
  final String message;
  @override
  String toString() => message;
}

class DriveBackupFile {
  const DriveBackupFile({
    required this.id,
    required this.name,
    this.modifiedTime,
    this.sizeBytes,
  });

  final String id, name;
  final DateTime? modifiedTime;
  final int? sizeBytes;
}

/// پشتیبان‌گیری در پوشه پنهان برنامه در Google Drive (appDataFolder).
class BackupService {
  BackupService._();
  static final BackupService instance = BackupService._();

  static const driveAppDataScope =
      'https://www.googleapis.com/auth/drive.appdata';

  final GoogleSignIn _signIn = GoogleSignIn(
    scopes: const ['email', driveAppDataScope],
  );

  GoogleSignInAccount? get account => _signIn.currentUser;
  String? get email => account?.email;
  bool get isConnected => account != null;

  Future<GoogleSignInAccount?> signInSilently() async {
    try {
      return await _signIn.signInSilently();
    } catch (_) {
      return null;
    }
  }

  Future<GoogleSignInAccount> connect() async {
    try {
      final user = await _signIn.signIn();
      if (user == null) {
        throw const BackupException('اتصال به حساب گوگل لغو شد.');
      }
      return user;
    } on BackupException {
      rethrow;
    } catch (_) {
      throw const BackupException(
        'اتصال به حساب گوگل ممکن نشد؛ اینترنت و تنظیمات حساب را بررسی کنید.',
      );
    }
  }

  Future<void> disconnect() async {
    try {
      await _signIn.disconnect();
    } catch (_) {
      await _signIn.signOut();
    }
  }

  Future<drive.DriveApi> _api() async {
    if (!isConnected) await signInSilently();
    if (!isConnected) {
      throw const BackupException(
        'به حساب گوگل متصل نیستید؛ ابتدا دکمه اتصال را بزنید.',
      );
    }
    final client = await _signIn.authenticatedClient();
    if (client == null) {
      throw const BackupException(
        'دسترسی به گوگل درایو تأیید نشد؛ دوباره متصل شوید.',
      );
    }
    return drive.DriveApi(client);
  }

  static String backupFileName([DateTime? at]) {
    final t = at ?? DateTime.now();
    String two(int v) => v.toString().padLeft(2, '0');
    return 'datadate-backup-${t.year}${two(t.month)}${two(t.day)}-'
        '${two(t.hour)}${two(t.minute)}.json';
  }

  Future<DriveBackupFile> uploadBackup(String json) async {
    try {
      final api = await _api();
      final bytes = utf8.encode(json);
      final created = await api.files.create(
        drive.File()
          ..name = backupFileName()
          ..parents = ['appDataFolder']
          ..mimeType = 'application/json',
        uploadMedia: drive.Media(
          Stream.value(bytes),
          bytes.length,
          contentType: 'application/json',
        ),
      );
      return DriveBackupFile(
        id: created.id ?? '',
        name: created.name ?? backupFileName(),
        modifiedTime: created.modifiedTime,
        sizeBytes: int.tryParse(created.size ?? ''),
      );
    } on BackupException {
      rethrow;
    } on drive.DetailedApiRequestError catch (e) {
      throw BackupException(_apiError(e));
    } catch (_) {
      throw const BackupException(
        'پشتیبان‌گیری انجام نشد؛ اتصال اینترنت را بررسی و دوباره تلاش کنید.',
      );
    }
  }

  Future<List<DriveBackupFile>> listBackups() async {
    try {
      final api = await _api();
      final result = await api.files.list(
        spaces: 'appDataFolder',
        q: "name contains 'datadate-backup-' and trashed = false",
        orderBy: 'modifiedTime desc',
        $fields: 'files(id,name,modifiedTime,size)',
        pageSize: 50,
      );
      return (result.files ?? const [])
          .map(
            (f) => DriveBackupFile(
              id: f.id ?? '',
              name: f.name ?? '',
              modifiedTime: f.modifiedTime,
              sizeBytes: int.tryParse(f.size ?? ''),
            ),
          )
          .where((f) => f.id.isNotEmpty)
          .toList();
    } on BackupException {
      rethrow;
    } on drive.DetailedApiRequestError catch (e) {
      throw BackupException(_apiError(e));
    } catch (_) {
      throw const BackupException(
        'فهرست پشتیبان‌ها خوانده نشد؛ اینترنت را بررسی کنید.',
      );
    }
  }

  Future<String> downloadBackup(String fileId) async {
    try {
      final api = await _api();
      final media =
          await api.files.get(
                fileId,
                downloadOptions: drive.DownloadOptions.fullMedia,
              )
              as drive.Media;
      final bytes = <int>[];
      await for (final chunk in media.stream) {
        bytes.addAll(chunk);
      }
      final text = utf8.decode(bytes);
      // اعتبارسنجی اولیه پیش از جایگزینی داده محلی.
      BackupIntegrity.inspect(text);
      return text;
    } on BackupException {
      rethrow;
    } on FormatException catch (e) {
      throw BackupException(e.message);
    } on drive.DetailedApiRequestError catch (e) {
      throw BackupException(_apiError(e));
    } catch (_) {
      throw const BackupException(
        'دانلود پشتیبان انجام نشد؛ اینترنت را بررسی کنید.',
      );
    }
  }

  /// نگه‌داشتن فقط [keep] نسخهٔ آخر و حذف نسخه‌های قدیمی‌تر.
  /// خروجی: تعداد نسخه‌های حذف‌شده.
  Future<int> pruneBackups({required int keep}) async {
    final files = await listBackups();
    if (files.length <= keep) return 0;
    var deleted = 0;
    for (final file in files.skip(keep)) {
      await deleteBackup(file.id);
      deleted++;
    }
    return deleted;
  }

  Future<void> deleteBackup(String fileId) async {
    try {
      final api = await _api();
      await api.files.delete(fileId);
    } on BackupException {
      rethrow;
    } on drive.DetailedApiRequestError catch (e) {
      throw BackupException(_apiError(e));
    } catch (_) {
      throw const BackupException('حذف پشتیبان انجام نشد؛ دوباره تلاش کنید.');
    }
  }

  String _apiError(drive.DetailedApiRequestError e) {
    final message = (e.message ?? '').toLowerCase();
    if (e.status == 403 && message.contains('storage')) {
      return 'فضای گوگل درایو شما پر است؛ کمی فضا آزاد کنید و دوباره تلاش کنید.';
    }
    if (e.status == 401 || e.status == 403) {
      return 'دسترسی به گوگل درایو منقضی شده؛ حساب را دوباره متصل کنید.';
    }
    if (e.status == 404) return 'فایل پشتیبان در درایو پیدا نشد.';
    return 'گوگل درایو خطا برگرداند؛ کمی بعد دوباره تلاش کنید.';
  }
}
