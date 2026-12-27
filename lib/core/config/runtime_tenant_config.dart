/// پیکربندی کسب‌وکار برای صفحه رزرو عمومی (از dart-define یا تنظیمات).
class RuntimeTenantConfig {
  const RuntimeTenantConfig({this.businessId, this.publicSlug});

  final String? businessId;
  final String? publicSlug;

  factory RuntimeTenantConfig.fromEnvironment() {
    const businessId = String.fromEnvironment('BUSINESS_ID');
    const publicSlug = String.fromEnvironment('PUBLIC_SLUG');
    return RuntimeTenantConfig(
      businessId: businessId.isEmpty ? null : businessId,
      publicSlug: publicSlug.isEmpty ? null : publicSlug,
    );
  }
}
