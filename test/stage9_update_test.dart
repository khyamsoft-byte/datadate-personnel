import 'package:datetime/features/cloud/update_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('مقایسه نسخه و اجباری زیر حداقل پشتیبانی‌شده', () {
    expect(UpdateService.compareSemver('1.2.0', '1.1.9'), greaterThan(0));
    expect(UpdateService.compareSemver('1.1.0', '1.1.0'), 0);
    const forced = UpdateInfo(
      version: '1.1.0',
      build: 2,
      changelogFa: 'تغییرات',
      downloadUrl: 'https://example.com/app.apk',
      minSupported: '9.0.0',
    );
    expect(forced.isNewer, isFalse);
    expect(forced.isForced, isTrue);
    const optional = UpdateInfo(
      version: '9.0.0',
      build: 99,
      changelogFa: 'نسخه تازه',
      downloadUrl: '',
      minSupported: '1.0.0',
    );
    expect(optional.isNewer, isTrue);
    expect(optional.isForced, isFalse);
    final parsed = UpdateInfo.fromJson({
      'version': '2.0.0',
      'build': 10,
      'changelog_fa': 'فاکتور صوتی',
      'download_url': 'https://example.com/a.apk',
      'min_supported': '1.5.0',
      'force_update': true,
    });
    expect(parsed!.changelogFa, 'فاکتور صوتی');
    expect(parsed.isForced, isTrue);
  });
}
