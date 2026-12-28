import 'package:url_launcher/url_launcher.dart';

import '../../core/utils/fa_num.dart';
import '../../core/utils/formatters.dart';
import '../cloud/supabase_config_store.dart';
import '../cloud/supabase_readiness.dart';
import '../cloud/sync_service.dart';
import 'business_models.dart';

/// پیشنهاد فروش مدت‌دار همان لایسنس واحد دیتادیت.
///
/// این‌ها «پلن امکانات» نیستند: در هر سه مدت، همهٔ امکانات باز است و
/// سقف دستگاه دقیقاً دو دستگاه می‌ماند. فقط مدت و تخفیف مدت فرق دارد.
class AnnualSalesPlan {
  const AnnualSalesPlan({
    required this.code,
    required this.years,
    required this.discountPercent,
    required this.annualPrice,
  });

  final String code;
  final int years;
  final int discountPercent;
  final int annualPrice;

  static const List<(String, int, int)> _offers = [
    ('annual_1', 1, 0),
    ('annual_2', 2, 5),
    ('annual_3', 3, 10),
  ];

  static List<AnnualSalesPlan> catalog(int annualPrice) {
    final safePrice = annualPrice <= 0 ? 4900000 : annualPrice;
    return [
      for (final offer in _offers)
        AnnualSalesPlan(
          code: offer.$1,
          years: offer.$2,
          discountPercent: offer.$3,
          annualPrice: safePrice,
        ),
    ];
  }

  String get title => switch (years) {
    1 => 'یک‌ساله',
    2 => 'دوساله',
    3 => 'سه‌ساله',
    _ => '${FaNum.ofInt(years)} ساله',
  };

  int get listTotal => annualPrice * years;
  int get total => (listTotal * (100 - discountPercent) / 100).round();
  int get saving => listTotal - total;
  int get perYear => (total / years).round();
  int get maxDevices => AnnualLicense.maxDevices;

  String summary({
    required String businessName,
    required String customerName,
    required String customerPhone,
  }) {
    final lines = <String>[
      'درخواست خرید لایسنس دیتادیت',
      'مدت: $title',
      'مبلغ: ${Fmt.money(total)} تومان',
      if (discountPercent > 0)
        'تخفیف مدت: ${FaNum.ofInt(discountPercent)}٪ '
            '(${Fmt.money(saving)} تومان)',
      'امکانات: همهٔ امکانات برنامه',
      'دستگاه: حداکثر ${FaNum.ofInt(maxDevices)} دستگاه',
      if (businessName.trim().isNotEmpty) 'کسب‌وکار: ${businessName.trim()}',
      if (customerName.trim().isNotEmpty) 'نام: ${customerName.trim()}',
      if (customerPhone.trim().isNotEmpty)
        'موبایل: ${FaNum.convert(customerPhone.trim())}',
    ];
    return lines.join('\n');
  }
}

class SubscriptionOrderResult {
  const SubscriptionOrderResult({
    required this.ok,
    required this.messageFa,
    this.orderId,
    this.status,
  });

  final bool ok;
  final String messageFa;
  final String? orderId;
  final String? status;
}

/// ثبت سفارش و آماده‌سازی پرداخت، بدون فعال‌سازی جعلی لایسنس.
///
/// سفارش فقط وقتی در Supabase ثبت می‌شود که کاربر وارد شده و عضو
/// کسب‌وکار باشد؛ RLS سرور مبلغ را با پلن فعال تطبیق می‌دهد. پرداخت
/// موفق و صدور کلید باید سمت سرور/ادمین تأیید شود.
class SubscriptionOrderService {
  SubscriptionOrderService._();

  static final SubscriptionOrderService instance = SubscriptionOrderService._();

  static const String paymentUrl = String.fromEnvironment(
    'DATADATE_PAYMENT_URL',
  );

  bool get hasPaymentUrl {
    final uri = Uri.tryParse(paymentUrl.trim());
    return uri != null && uri.scheme == 'https' && uri.host.isNotEmpty;
  }

  Future<SubscriptionOrderResult> createPendingOrder({
    required AnnualSalesPlan plan,
    required String customerName,
    required String customerPhone,
  }) async {
    final store = SupabaseConfigStore.instance;
    final sync = SyncService.instance;
    await store.load();
    await sync.load();
    if (!store.hasConfig) {
      return const SubscriptionOrderResult(
        ok: false,
        messageFa:
            'برای ثبت سفارش آنلاین، اول Supabase را در تنظیمات ابری وصل کنید. '
            'فعلاً می‌توانید خلاصه سفارش را کپی یا ارسال کنید.',
      );
    }
    await store.initializeIfConfigured();
    final client = store.client;
    final userId = store.currentUserId;
    if (client == null || userId == null) {
      return const SubscriptionOrderResult(
        ok: false,
        messageFa:
            'برای ثبت سفارش آنلاین باید وارد حساب ابری شوید؛ '
            'لایسنس بدون پرداخت و تأیید سرور فعال نمی‌شود.',
      );
    }
    if (!SupabaseReadinessService.isUuid(sync.businessId)) {
      return const SubscriptionOrderResult(
        ok: false,
        messageFa:
            'شناسه کسب‌وکار ابری مشخص نیست؛ در تنظیمات ابری آن را وارد کنید.',
      );
    }
    try {
      final row = await client
          .from('subscription_orders')
          .insert({
            'business_id': sync.businessId,
            'user_id': userId,
            'plan_code': plan.code,
            'duration_years': plan.years,
            'amount_toman': plan.total,
            'currency': 'IRT',
            'status': 'pending',
            'customer_name': customerName.trim().isEmpty
                ? null
                : customerName.trim(),
            'customer_phone': customerPhone.trim().isEmpty
                ? null
                : customerPhone.trim(),
            'payload': {
              'source': 'personnel_app',
              'annual_price_toman': plan.annualPrice,
              'discount_percent': plan.discountPercent,
              'max_devices': plan.maxDevices,
              'all_features': true,
            },
          })
          .select('id, status, amount_toman')
          .single();
      return SubscriptionOrderResult(
        ok: true,
        orderId: row['id']?.toString(),
        status: row['status']?.toString(),
        messageFa:
            'سفارش در انتظار پرداخت ثبت شد. بعد از تأیید پرداخت، '
            'کلید لایسنس صادر و همین‌جا فعال می‌شود.',
      );
    } catch (e) {
      return SubscriptionOrderResult(
        ok: false,
        messageFa:
            'ثبت سفارش انجام نشد. ممکن است migration سفارش اجرا نشده باشد '
            'یا قیمت برنامه با قیمت پلن سرور یکی نباشد. (${cloudErrorFa(e)})',
      );
    }
  }

  Future<bool> openPaymentPage() async {
    if (!hasPaymentUrl) return false;
    return launchUrl(
      Uri.parse(paymentUrl.trim()),
      mode: LaunchMode.externalApplication,
    );
  }
}
