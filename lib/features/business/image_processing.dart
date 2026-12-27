/// اعتبارسنجی و فشرده‌سازی خودکار تصویرهای تنظیمات فاکتور (لوگو/امضا/مهر):
/// فقط PNG/JPEG/WebP تا ۲ مگابایت؛ تصویر بزرگ با dart:ui کوچک و دوباره
/// کدگذاری می‌شود تا ذخیره‌سازی data URL سبک بماند. پکیج image در پروژه
/// نیست، پس از کدک خود فلاتر استفاده می‌شود.
library;

import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

/// سقف حجم فایل ورودی: ۲ مگابایت.
const int maxSettingsImageBytes = 2 * 1024 * 1024;

/// سقف ابعاد بعد از فشرده‌سازی.
const int maxSettingsImageDimension = 800;

class SettingsImageResult {
  const SettingsImageResult({
    this.dataUrl,
    this.error,
    this.compressed = false,
  });

  /// data URL آمادهٔ ذخیره در پروفایل (در صورت موفقیت).
  final String? dataUrl;

  /// خطای فارسی قابل نمایش به کاربر.
  final String? error;

  /// تصویر کوچک/فشرده شده است؟
  final bool compressed;

  bool get ok => dataUrl != null && error == null;
}

/// تشخیص قالب از روی بایت‌های آغازین فایل؛ null یعنی قالب پشتیبانی نمی‌شود.
String? settingsImageMime(Uint8List bytes) {
  if (bytes.length >= 8 &&
      bytes[0] == 0x89 &&
      bytes[1] == 0x50 &&
      bytes[2] == 0x4E &&
      bytes[3] == 0x47) {
    return 'image/png';
  }
  if (bytes.length >= 3 &&
      bytes[0] == 0xFF &&
      bytes[1] == 0xD8 &&
      bytes[2] == 0xFF) {
    return 'image/jpeg';
  }
  if (bytes.length >= 12 &&
      bytes[0] == 0x52 && // R
      bytes[1] == 0x49 && // I
      bytes[2] == 0x46 && // F
      bytes[3] == 0x46 && // F
      bytes[8] == 0x57 && // W
      bytes[9] == 0x45 && // E
      bytes[10] == 0x42 && // B
      bytes[11] == 0x50) {
    // P
    return 'image/webp';
  }
  return null;
}

Uint8List? _decodeDataUrl(String source) {
  var s = source.trim();
  final comma = s.indexOf(',');
  if (s.startsWith('data:') && comma >= 0) s = s.substring(comma + 1);
  try {
    return base64Decode(s.replaceAll(RegExp(r'\s'), ''));
  } catch (_) {
    return null;
  }
}

/// اعتبارسنجی بدون فشرده‌سازی؛ null یعنی معتبر. برای تست و پیش‌بررسی.
String? validateSettingsImageDataUrl(String? source) {
  if (source == null || source.trim().isEmpty) {
    return 'تصویری انتخاب نشده است.';
  }
  final bytes = _decodeDataUrl(source);
  if (bytes == null || bytes.isEmpty) {
    return 'فایل تصویر خوانا نیست؛ یک تصویر PNG، JPEG یا WebP انتخاب کنید.';
  }
  if (bytes.length > maxSettingsImageBytes) {
    return 'حجم تصویر بیشتر از ۲ مگابایت است؛ تصویر سبک‌تری انتخاب کنید.';
  }
  if (settingsImageMime(bytes) == null) {
    return 'قالب تصویر پشتیبانی نمی‌شود؛ فقط PNG، JPEG یا WebP مجاز است.';
  }
  return null;
}

/// اعتبارسنجی + فشرده‌سازی خودکار. تصویر کوچک و کم‌حجم دست‌نخورده
/// می‌ماند تا شفافیت و قالب اصلی حفظ شود؛ تصویر بزرگ تا سقف ابعاد
/// کوچک و به PNG کدگذاری می‌شود.
Future<SettingsImageResult> processSettingsImage(String? source) async {
  final error = validateSettingsImageDataUrl(source);
  if (error != null) return SettingsImageResult(error: error);
  final bytes = _decodeDataUrl(source!)!;
  final mime = settingsImageMime(bytes)!;

  ui.Image image;
  try {
    final codec = await ui.instantiateImageCodec(bytes);
    final frame = await codec.getNextFrame();
    image = frame.image;
  } catch (_) {
    return const SettingsImageResult(
      error: 'تصویر باز نشد؛ فایل دیگری با قالب PNG، JPEG یا WebP انتخاب کنید.',
    );
  }

  final maxSide = image.width > image.height ? image.width : image.height;
  // تصویر کوچک: همان فایل اصلی (با قالب و شفافیت خودش) ذخیره می‌شود.
  if (maxSide <= maxSettingsImageDimension && bytes.length <= 512 * 1024) {
    image.dispose();
    return SettingsImageResult(
      dataUrl: 'data:$mime;base64,${base64Encode(bytes)}',
    );
  }

  // کوچک‌سازی پلکانی تا خروجی برای ذخیره‌سازی سبک شود.
  Uint8List? best;
  for (final target in [maxSettingsImageDimension, 600, 400]) {
    if (target >= maxSide && best != null) continue;
    final scale = target / maxSide;
    final width = (image.width * scale).round().clamp(1, target);
    final height = (image.height * scale).round().clamp(1, target);
    try {
      final codec = await ui.instantiateImageCodec(
        bytes,
        targetWidth: width,
        targetHeight: height,
      );
      final frame = await codec.getNextFrame();
      final data = await frame.image.toByteData(format: ui.ImageByteFormat.png);
      frame.image.dispose();
      if (data == null) continue;
      final encoded = data.buffer.asUint8List();
      if (best == null || encoded.length < best.length) best = encoded;
      if (encoded.length <= 700 * 1024) break;
    } catch (_) {
      // اندازهٔ بعدی امتحان می‌شود.
    }
  }
  image.dispose();

  if (best == null) {
    return const SettingsImageResult(
      error: 'فشرده‌سازی تصویر انجام نشد؛ تصویر دیگری انتخاب کنید.',
    );
  }
  return SettingsImageResult(
    dataUrl: 'data:image/png;base64,${base64Encode(best)}',
    compressed: true,
  );
}
