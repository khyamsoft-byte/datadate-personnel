import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/widgets.dart';

/// صدای کوتاه قطرهٔ آب هنگام جابه‌جایی بین تب‌های ناوبری پایین.
///
/// پخش روی وب و موبایل با یک پلیر مشترک انجام می‌شود؛ ضربهٔ بعدی
/// پخش قبلی را از اول شروع می‌کند تا صداها روی هم نیفتند. خطای پخش
/// (مثلاً حالت بی‌صدای مرورگر) بی‌صدا نادیده گرفته می‌شود.
class NavSoundService {
  NavSoundService._();

  static final NavSoundService instance = NavSoundService._();

  AudioPlayer? _player;
  bool _playing = false;

  Future<void> playDroplet() async {
    // در محیط تست ویجت پلاگین صدا وجود ندارد؛ پخش را رد کن.
    if (WidgetsBinding.instance.runtimeType.toString().contains('Test')) {
      return;
    }
    // خطاهای استریم پلتفرم (مثلاً نبود پلاگین در تست) نباید به UI برسند.
    await runZonedGuarded(_play, (error, _) {
      debugPrint('Nav droplet sound failed: $error');
    });
  }

  Future<void> _play() async {
    if (_playing) {
      try {
        await _player?.stop();
      } catch (_) {}
    }
    _playing = true;
    try {
      final player = _player ??= AudioPlayer();
      await player.setReleaseMode(ReleaseMode.stop);
      await player.play(AssetSource('audio/water-droplet.mp3'), volume: 0.85);
    } catch (error) {
      debugPrint('Nav droplet sound failed: $error');
    } finally {
      _playing = false;
    }
  }
}
