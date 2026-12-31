import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:http/http.dart' as http;
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../app/theme/app_palette.dart';
import '../../core/utils/fa_num.dart';
import '../business/business_provider.dart';
import '../business/settings_models.dart';

class MarketPrice {
  const MarketPrice({
    required this.symbol,
    required this.priceToman,
    required this.changePercent,
    required this.updatedAt,
  });
  final String symbol;
  final num priceToman;
  final double? changePercent;
  final DateTime? updatedAt;

  Map<String, dynamic> toJson() => {
    'symbol': symbol,
    'priceToman': priceToman,
    'changePercent': changePercent,
    'updatedAt': updatedAt?.toIso8601String(),
  };

  factory MarketPrice.fromJson(Map<String, dynamic> j) => MarketPrice(
    symbol: '${j['symbol'] ?? ''}',
    priceToman: j['priceToman'] is num ? j['priceToman'] as num : 0,
    changePercent: j['changePercent'] is num
        ? (j['changePercent'] as num).toDouble()
        : null,
    updatedAt: DateTime.tryParse('${j['updatedAt'] ?? ''}'),
  );
}

class MarketPrices {
  const MarketPrices({
    this.gold18,
    this.dollar,
    this.silver999,
    this.euro,
    this.fetchedAt,
    this.fromCache = false,
  });
  final MarketPrice? gold18;
  final MarketPrice? dollar;
  final MarketPrice? silver999;
  final MarketPrice? euro;
  final DateTime? fetchedAt;
  final bool fromCache;
  bool get hasAny =>
      gold18 != null || dollar != null || silver999 != null || euro != null;

  Map<String, dynamic> toJson() => {
    'gold18': gold18?.toJson(),
    'dollar': dollar?.toJson(),
    'silver999': silver999?.toJson(),
    'euro': euro?.toJson(),
    'fetchedAt': fetchedAt?.toIso8601String(),
  };

  factory MarketPrices.fromJson(Map<String, dynamic> j, {bool cache = false}) {
    MarketPrice? read(String key) => j[key] is Map
        ? MarketPrice.fromJson(Map<String, dynamic>.from(j[key] as Map))
        : null;
    return MarketPrices(
      gold18: read('gold18'),
      dollar: read('dollar'),
      silver999: read('silver999'),
      euro: read('euro'),
      fetchedAt: DateTime.tryParse('${j['fetchedAt'] ?? ''}'),
      fromCache: cache,
    );
  }
}

/// طلا/دلار/یورو از «قیمت بازار» و نقرهٔ ۹۹۹ هر گرم از NerkhAra؛
/// هر دو CORS آزاد و بدون کلیدند و قیمت‌ها به تومان‌اند. هیچ دادهٔ
/// کاربر ارسال نمی‌شود.
class MarketPriceService extends ChangeNotifier {
  MarketPriceService({
    http.Client? client,
    Future<String> Function()? fetchBody,
  }) : _client = client,
       _fetchBody = fetchBody;

  static final MarketPriceService instance = MarketPriceService();
  static const endpoint = 'https://gheymatbazar.com/api/v1/rates';
  static const sourceName = 'قیمت بازار و NerkhAra';
  static const silverEndpoint =
      'https://nerkhara.com/api/v1/latest/silver-999.json';
  static const _cacheKey = 'dashboard_market_prices_v2';
  static const _legacyCacheKey = 'dashboard_market_prices_v1';

  final http.Client? _client;
  final Future<String> Function()? _fetchBody;
  MarketPrices prices = const MarketPrices();
  bool loading = false;
  bool failed = false;
  bool _cacheLoaded = false;
  Future<void>? _inFlight;

  static MarketPrices parse(String body, {DateTime? fetchedAt}) {
    final decoded = jsonDecode(body);
    if (decoded is! Map || decoded['data'] is! List) {
      throw const FormatException('market payload');
    }
    MarketPrice? find(String symbol) {
      for (final raw in decoded['data'] as List) {
        if (raw is! Map || raw['symbol'] != symbol) continue;
        final price = raw['price'];
        if (price is! num || price <= 0) return null;
        return MarketPrice(
          symbol: symbol,
          priceToman: price,
          changePercent: raw['change_percent'] is num
              ? (raw['change_percent'] as num).toDouble()
              : null,
          updatedAt: DateTime.tryParse('${raw['updated_at'] ?? ''}'),
        );
      }
      return null;
    }

    final result = MarketPrices(
      gold18: find('AYAR18'),
      dollar: find('USD'),
      euro: find('EUR'),
      fetchedAt: fetchedAt ?? DateTime.now(),
    );
    if (!result.hasAny) throw const FormatException('market symbols');
    return result;
  }

  static MarketPrice? parseSilver(String body) {
    final decoded = jsonDecode(body);
    if (decoded is! Map || decoded['item'] is! Map) return null;
    final item = Map<String, dynamic>.from(decoded['item'] as Map);
    final price = item['price'];
    if (item['id'] != 'silver-999' || price is! num || price <= 0) {
      return null;
    }
    final updated = '${item['updated_utc'] ?? ''}';
    return MarketPrice(
      symbol: 'silver-999',
      priceToman: price,
      changePercent: item['change_pct'] is num
          ? (item['change_pct'] as num).toDouble()
          : null,
      updatedAt: DateTime.tryParse(
        updated.endsWith('Z') ? updated : '${updated}Z',
      ),
    );
  }

  Future<void> loadCache() async {
    if (_cacheLoaded) return;
    _cacheLoaded = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw =
          prefs.getString(_cacheKey) ?? prefs.getString(_legacyCacheKey);
      if (raw == null) return;
      final cached = MarketPrices.fromJson(
        Map<String, dynamic>.from(jsonDecode(raw) as Map),
        cache: true,
      );
      if (cached.hasAny && !prices.hasAny) {
        prices = cached;
        notifyListeners();
      }
    } catch (_) {
      // کش خراب نباید پیشخوان را متوقف کند.
    }
  }

  Future<void> refresh({
    bool force = false,
    MarketRefreshInterval interval = MarketRefreshInterval.minutes15,
  }) {
    if (_inFlight != null) return _inFlight!;
    final fetchedAt = prices.fetchedAt;
    if (!force &&
        fetchedAt != null &&
        interval.minutes > 0 &&
        DateTime.now().difference(fetchedAt).inMinutes < interval.minutes) {
      return Future.value();
    }
    _inFlight = _refresh();
    return _inFlight!;
  }

  Future<void> _refresh() async {
    loading = true;
    failed = false;
    notifyListeners();
    try {
      Future<String> getBody(String url) async {
        final response = await (_client ?? http.Client())
            .get(Uri.parse(url))
            .timeout(const Duration(seconds: 12));
        if (response.statusCode != 200) {
          throw StateError('market ${response.statusCode}');
        }
        return utf8.decode(response.bodyBytes);
      }

      final body = _fetchBody != null
          ? await _fetchBody()
          : await getBody(endpoint);
      var next = parse(body);
      MarketPrice? silver = prices.silver999;
      if (_fetchBody == null) {
        try {
          silver = parseSilver(await getBody(silverEndpoint)) ?? silver;
        } catch (_) {
          failed = true;
        }
      }
      prices = MarketPrices(
        gold18: next.gold18 ?? prices.gold18,
        dollar: next.dollar ?? prices.dollar,
        silver999: silver,
        euro: next.euro ?? prices.euro,
        fetchedAt: next.fetchedAt,
      );
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_cacheKey, jsonEncode(prices.toJson()));
    } catch (_) {
      failed = true;
      // آخرین قیمت موفق/کش حفظ می‌شود؛ عدد ساختگی ساخته نمی‌شود.
    } finally {
      loading = false;
      _inFlight = null;
      notifyListeners();
    }
  }
}

String formatMarketPrice(num value) {
  final raw = value.round().abs().toString();
  final buffer = StringBuffer();
  for (var i = 0; i < raw.length; i++) {
    if (i > 0 && (raw.length - i) % 3 == 0) buffer.write('٬');
    buffer.write(raw[i]);
  }
  return '${FaNum.convert(buffer.toString())} تومان';
}

class DashboardMarketPrices extends StatefulWidget {
  const DashboardMarketPrices({super.key, this.service});
  final MarketPriceService? service;

  @override
  State<DashboardMarketPrices> createState() => _DashboardMarketPricesState();
}

class _DashboardMarketPricesState extends State<DashboardMarketPrices> {
  Timer? _timer;
  MarketRefreshInterval? _interval;

  MarketPriceService get _service =>
      widget.service ?? MarketPriceService.instance;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final settings = Provider.of<BusinessSuiteProvider>(
      context,
    ).dashboardSettings;
    if (_interval != settings.marketRefresh) {
      _interval = settings.marketRefresh;
      _timer?.cancel();
      if (settings.showMarketPrices) {
        _service.loadCache().then((_) {
          if (mounted) _service.refresh(interval: settings.marketRefresh);
        });
        if (settings.marketRefresh.minutes > 0) {
          _timer = Timer.periodic(
            Duration(minutes: settings.marketRefresh.minutes),
            (_) =>
                _service.refresh(force: true, interval: settings.marketRefresh),
          );
        }
      }
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.select<BusinessSuiteProvider, DashboardSettings>(
      (p) => p.dashboardSettings,
    );
    if (!settings.showMarketPrices) return const SizedBox.shrink();
    return AnimatedBuilder(
      animation: _service,
      builder: (context, _) {
        final pal = context.pal;
        final prices = _service.prices;
        final updated = prices.gold18?.updatedAt ?? prices.dollar?.updatedAt;
        final status = _service.loading && !prices.hasAny
            ? 'در حال دریافت قیمت…'
            : !prices.hasAny
            ? 'قیمت در دسترس نیست'
            : prices.fromCache || _service.failed
            ? 'آخرین قیمت ذخیره‌شده'
            : updated == null
            ? 'منبع: ${MarketPriceService.sourceName}'
            : 'منبع: ${MarketPriceService.sourceName} • ${FaNum.convert('${updated.hour.toString().padLeft(2, '0')}:${updated.minute.toString().padLeft(2, '0')}')}';
        return Padding(
          key: const ValueKey('dashboard-market-prices'),
          padding: const EdgeInsets.only(top: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Builder(
                builder: (context) {
                  Widget slot(String key, bool visible, Widget card) {
                    return AnimatedSize(
                      duration: const Duration(milliseconds: 420),
                      curve: Curves.easeOutCubic,
                      alignment: Alignment.topCenter,
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 380),
                        switchInCurve: Curves.easeOutCubic,
                        switchOutCurve: Curves.easeInCubic,
                        transitionBuilder: (child, animation) => FadeTransition(
                          opacity: animation,
                          child: ScaleTransition(
                            scale: Tween(
                              begin: .94,
                              end: 1.0,
                            ).animate(animation),
                            child: child,
                          ),
                        ),
                        child: visible
                            ? KeyedSubtree(key: ValueKey(key), child: card)
                            : SizedBox.shrink(key: ValueKey('$key-off')),
                      ),
                    );
                  }

                  Widget row(Widget first, Widget second) => Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: first),
                      const SizedBox(width: 10),
                      Expanded(child: second),
                    ],
                  );

                  return AnimatedSize(
                    duration: const Duration(milliseconds: 420),
                    curve: Curves.easeOutCubic,
                    alignment: Alignment.topCenter,
                    child: Column(
                      children: [
                        row(
                          slot(
                            'gold',
                            settings.showGoldPrice,
                            _MarketCard(
                              title: 'طلای ۱۸ عیار',
                              subtitle: 'هر گرم',
                              asset: 'assets/icons3d/gold-bars.webp',
                              price: prices.gold18,
                              loading: _service.loading,
                            ),
                          ),
                          slot(
                            'dollar',
                            settings.showDollarPrice,
                            _MarketCard(
                              title: 'دلار',
                              subtitle: 'بازار آزاد',
                              asset: 'assets/icons3d/dollar-bill.webp',
                              price: prices.dollar,
                              loading: _service.loading,
                            ),
                          ),
                        ),
                        if ((settings.showGoldPrice ||
                                settings.showDollarPrice) &&
                            (settings.showSilverPrice ||
                                settings.showEuroPrice))
                          const SizedBox(height: 10),
                        row(
                          slot(
                            'silver',
                            settings.showSilverPrice,
                            _MarketCard(
                              title: 'نقره ۹۹۹',
                              subtitle: 'هر گرم',
                              asset: 'assets/icons3d/silver-bars.webp',
                              price: prices.silver999,
                              loading: _service.loading,
                            ),
                          ),
                          slot(
                            'euro',
                            settings.showEuroPrice,
                            _MarketCard(
                              title: 'یورو',
                              subtitle: 'بازار آزاد',
                              asset: 'assets/icons3d/euro-bill.webp',
                              price: prices.euro,
                              loading: _service.loading,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
              const SizedBox(height: 7),
              Row(
                children: [
                  Expanded(
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 350),
                      child: Text(
                        status,
                        key: ValueKey(status),
                        style: TextStyle(fontSize: 10.5, color: pal.textMuted),
                      ),
                    ),
                  ),
                  InkWell(
                    key: const ValueKey('dashboard-market-refresh'),
                    borderRadius: BorderRadius.circular(99),
                    onTap: _service.loading
                        ? null
                        : () => _service.refresh(force: true),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          HugeIcon(
                            icon: HugeIcons.strokeRoundedRefresh,
                            size: 14,
                            color: pal.textSecondary,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            'به‌روزرسانی',
                            style: TextStyle(
                              fontSize: 10.5,
                              color: pal.textSecondary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

class _MarketCard extends StatelessWidget {
  const _MarketCard({
    required this.title,
    required this.subtitle,
    required this.asset,
    required this.price,
    required this.loading,
  });
  final String title;
  final String subtitle;
  final String asset;
  final MarketPrice? price;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final change = price?.changePercent;
    final changeColor = change == null || change == 0
        ? pal.textMuted
        : change > 0
        ? const Color(0xFF4CAF7D)
        : const Color(0xFFD96C5F);
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 11),
      decoration: BoxDecoration(
        color: pal.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: pal.border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: pal.isDark ? .18 : .05),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Image.asset(
                asset,
                width: 44,
                height: 38,
                fit: BoxFit.contain,
                cacheWidth: 160,
                cacheHeight: 160,
              ),
              const SizedBox(width: 7),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w900,
                        color: pal.textPrimary,
                      ),
                    ),
                    Text(
                      subtitle,
                      style: TextStyle(fontSize: 10.5, color: pal.textMuted),
                    ),
                  ],
                ),
              ),
              if (change != null)
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 350),
                  child: Text(
                    '${change > 0 ? '+' : ''}${FaNum.convert(change.toStringAsFixed(2))}٪',
                    key: ValueKey(change),
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w900,
                      color: changeColor,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 7),
          if (price == null)
            Text(
              loading ? 'در حال دریافت…' : 'قیمت در دسترس نیست',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: pal.textMuted,
              ),
            )
          else
            TweenAnimationBuilder<double>(
              tween: Tween(end: price!.priceToman.toDouble()),
              duration: const Duration(milliseconds: 750),
              curve: Curves.easeOutCubic,
              builder: (context, value, _) => FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerRight,
                child: Text(
                  formatMarketPrice(value),
                  style: TextStyle(
                    fontFamily: 'Lalezar',
                    fontSize: 19,
                    height: 1.15,
                    color: pal.textPrimary,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
