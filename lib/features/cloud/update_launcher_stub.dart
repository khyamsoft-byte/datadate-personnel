/// بازکردن لینک دانلود در پلتفرم‌های غیر وب.
///
/// نکته: پکیج url_launcher در pubspec نیست؛ والد می‌تواند با افزودن آن،
/// یک [UpdateLauncher] سفارشی به UpdateService بدهد. تا آن زمان در
/// اندروید/دسکتاپ لینک دانلود در دیالوگ قابل کپی است.
Future<bool> openExternalUrl(String url) async => false;

/// بارگذاری مجدد صفحه (فقط وب).
void reloadPage([String? version]) {}
