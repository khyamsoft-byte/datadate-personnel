/// وضعیت پلتفرم برای اعلان فشاری.
class PushPlatformStatus {
  const PushPlatformStatus({
    required this.supported,
    required this.permission,
    required this.messageFa,
    this.subscriptionJson,
  });

  final bool supported;

  /// granted | denied | default | unsupported
  final String permission;
  final String messageFa;

  /// اشتراک Web Push به صورت JSON؛ در موبایل بومی توکن FCM/APNs
  /// پس از اتصال Firebase/APNs در همین قالب ثبت می‌شود.
  final String? subscriptionJson;

  bool get granted => permission == 'granted';
}

/// پلتفرم‌های غیر وب: تا وقتی Firebase/APNs به پروژهٔ بومی وصل
/// نشده، اعلان داخل برنامه کار می‌کند و این لایه صادقانه وضعیت
/// «نیازمند پیکربندی» را برمی‌گرداند؛ هیچ توکن ساختگی ساخته نمی‌شود.
class PushPlatform {
  const PushPlatform._();

  static Future<PushPlatformStatus> status() async => const PushPlatformStatus(
    supported: false,
    permission: 'unsupported',
    messageFa:
        'در نسخهٔ موبایل، پوش واقعی نیازمند اتصال Firebase برای اندروید و APNs برای iOS است؛ اعلان‌های داخل برنامه فعال‌اند.',
  );

  static Future<PushPlatformStatus> requestPermission({
    required String vapidPublicKey,
  }) => status();

  static Future<bool> showLocal({
    required String title,
    required String body,
    String route = '/dashboard',
  }) async => false;
}
