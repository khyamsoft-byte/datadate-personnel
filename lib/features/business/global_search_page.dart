import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:provider/provider.dart';

import '../../app/theme/app_palette.dart';
import '../../core/utils/fa_num.dart';
import '../../core/utils/formatters.dart';
import 'business_provider.dart';
import 'widgets.dart';

enum _SearchKind {
  all('همه', HugeIcons.strokeRoundedSearch01),
  invoices('فاکتور', HugeIcons.strokeRoundedInvoice01),
  customers('مشتری', HugeIcons.strokeRoundedUser),
  products('کالا', HugeIcons.strokeRoundedPackage),
  followUps('پیگیری', HugeIcons.strokeRoundedCustomerSupport);

  const _SearchKind(this.label, this.icon);
  final String label;
  final List<List<dynamic>> icon;
}

class _Hit {
  const _Hit({
    required this.kind,
    required this.title,
    required this.subtitle,
    required this.route,
    this.trailing = '',
  });
  final _SearchKind kind;
  final String title;
  final String subtitle;
  final String route;
  final String trailing;
}

String _norm(String s) => FaNum.toLatin(
  s,
).toLowerCase().replaceAll('ي', 'ی').replaceAll('ك', 'ک').trim();

bool _matches(String query, Iterable<String> fields) {
  final q = _norm(query);
  if (q.isEmpty) return false;
  final qDigits = q.replaceAll(RegExp(r'\D'), '');
  return fields.any((f) {
    final value = _norm(f);
    if (value.contains(q)) return true;
    return qDigits.length >= 3 &&
        value.replaceAll(RegExp(r'\D'), '').contains(qDigits);
  });
}

/// جستجوی سراسری مرحلهٔ ۸ روی دادهٔ واقعی کسب‌وکار:
/// فاکتور، مشتری، کالا و پیگیری با چیپ آیکون‌دار و ناوبری به هر نتیجه.
class BizGlobalSearchPage extends StatefulWidget {
  const BizGlobalSearchPage({super.key});

  @override
  State<BizGlobalSearchPage> createState() => _BizGlobalSearchPageState();
}

class _BizGlobalSearchPageState extends State<BizGlobalSearchPage> {
  final _controller = TextEditingController();
  _SearchKind _kind = _SearchKind.all;
  String _query = '';

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  List<_Hit> _hits(BusinessSuiteProvider p) {
    if (_query.trim().isEmpty) return const [];
    final hits = <_Hit>[];
    if (_kind == _SearchKind.all || _kind == _SearchKind.invoices) {
      for (final inv in p.invoices) {
        if (_matches(_query, [
          inv.number,
          inv.customerName,
          inv.customerPhone,
          inv.title,
          ...inv.items.map((i) => i.name),
        ])) {
          hits.add(
            _Hit(
              kind: _SearchKind.invoices,
              title:
                  'فاکتور ${FaNum.convert(inv.number)} — ${inv.customerName}',
              subtitle:
                  '${Fmt.jalaliDate(inv.issuedAt)} | مانده ${Fmt.money(inv.remaining)}',
              trailing: Fmt.money(inv.grandTotal),
              route: '/invoices/${inv.id}/edit',
            ),
          );
        }
      }
    }
    if (_kind == _SearchKind.all || _kind == _SearchKind.customers) {
      for (final c in p.customers) {
        if (_matches(_query, [
          c.name,
          c.phone,
          c.phone2,
          c.nationalId,
          c.city,
          c.email,
        ])) {
          hits.add(
            _Hit(
              kind: _SearchKind.customers,
              title: c.name,
              subtitle: [
                if (c.phone.isNotEmpty) FaNum.convert(c.phone),
                if (c.city.isNotEmpty) c.city,
              ].join(' | '),
              route: '/business-customers/${c.id}',
            ),
          );
        }
      }
    }
    if (_kind == _SearchKind.all || _kind == _SearchKind.products) {
      for (final item in p.inventory) {
        if (_matches(_query, [item.name, item.displayBarcode, item.unit])) {
          hits.add(
            _Hit(
              kind: _SearchKind.products,
              title: item.name,
              subtitle:
                  'موجودی ${FaNum.convert(item.stockQty.toString().replaceAll('.0', ''))} ${item.unit}'
                  '${item.displayBarcode.isEmpty ? '' : ' | بارکد ${FaNum.convert(item.displayBarcode)}'}',
              trailing: Fmt.money(item.salePrice),
              route: '/inventory',
            ),
          );
        }
      }
    }
    if (_kind == _SearchKind.all || _kind == _SearchKind.followUps) {
      for (final f in p.followUps) {
        if (_matches(_query, [f.customerName, f.note, f.status.label])) {
          hits.add(
            _Hit(
              kind: _SearchKind.followUps,
              title: f.customerName,
              subtitle:
                  '${Fmt.jalaliDateTime(f.scheduledAt)} | ${f.status.label}',
              route: '/follow-ups',
            ),
          );
        }
      }
    }
    return hits.take(80).toList();
  }

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final provider = context.watch<BusinessSuiteProvider>();
    final hits = _hits(provider);
    final searching = _query.trim().isNotEmpty;
    return BizScaffold(
      title: 'جستجوی سراسری',
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
        children: [
          BizHero(
            title: 'هر چیزی را پیدا کن',
            subtitle: 'فاکتور، مشتری، کالا و پیگیری در یک جستجو',
            trailing: const Biz3dIcon('dashboard', size: 82),
          ),
          const SizedBox(height: 14),
          Hero(
            tag: 'global-search-bar',
            child: Material(
              color: Colors.transparent,
              child: GlassPanel(
                radius: 20,
                padding: const EdgeInsets.fromLTRB(14, 6, 14, 2),
                child: TextField(
                  controller: _controller,
                  autofocus: true,
                  onChanged: (v) => setState(() => _query = v),
                  style: vazir(14.5, pal.textPrimary),
                  decoration: InputDecoration(
                    hintText: 'نام مشتری، شماره فاکتور، بارکد کالا…',
                    hintStyle: vazir(13, pal.textMuted),
                    border: InputBorder.none,
                    prefixIcon: const HugeIcon(
                      icon: HugeIcons.strokeRoundedSearch01,
                      color: BizColors.limeDeep,
                      size: 22,
                    ),
                    suffixIcon: searching
                        ? IconButton(
                            tooltip: 'پاک کردن',
                            onPressed: () {
                              _controller.clear();
                              setState(() => _query = '');
                            },
                            icon: HugeIcon(
                              icon: HugeIcons.strokeRoundedCancel01,
                              color: pal.textSecondary,
                              size: 20,
                            ),
                          )
                        : null,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final kind in _SearchKind.values)
                  Padding(
                    padding: const EdgeInsetsDirectional.only(end: 8),
                    child: BizChip(
                      label: kind.label,
                      icon: kind.icon,
                      color: BizColors.limeDeep,
                      selected: _kind == kind,
                      onTap: () => setState(() => _kind = kind),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          if (!searching)
            const SizedBox(
              height: 330,
              child: BizEmptyState(
                icon3d: 'dashboard',
                title: 'جستجو را شروع کن',
                message:
                    'نام، شماره تماس، شماره فاکتور یا بارکد را بنویس تا نتیجه‌ها اینجا بیایند.',
              ),
            )
          else if (hits.isEmpty)
            SizedBox(
              height: 330,
              child: BizEmptyState(
                icon3d: 'dashboard',
                title: 'چیزی پیدا نشد',
                message: 'برای «$_query» نتیجه‌ای در ${_kind.label} نیست.',
              ),
            )
          else ...[
            Text(
              '${FaNum.ofInt(hits.length)} نتیجه',
              style: vazir(12.5, pal.textSecondary, weight: FontWeight.w700),
            ),
            const SizedBox(height: 10),
            for (final hit in hits)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: BizCard(
                  onTap: () => context.go(hit.route),
                  child: Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: BizColors.blackGlass,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        alignment: Alignment.center,
                        child: HugeIcon(
                          icon: hit.kind.icon,
                          color: BizColors.lime,
                          size: 21,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              hit.title,
                              style: vazir(
                                13.5,
                                pal.textPrimary,
                                weight: FontWeight.w800,
                              ),
                            ),
                            if (hit.subtitle.isNotEmpty)
                              Text(
                                hit.subtitle,
                                style: vazir(12, pal.textSecondary),
                              ),
                          ],
                        ),
                      ),
                      if (hit.trailing.isNotEmpty)
                        Text(
                          hit.trailing,
                          style: vazir(
                            12.5,
                            pal.textPrimary,
                            weight: FontWeight.w700,
                          ),
                        ),
                      const SizedBox(width: 4),
                      HugeIcon(
                        icon: HugeIcons.strokeRoundedArrowLeft01,
                        color: pal.textMuted,
                        size: 18,
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }
}
