import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:provider/provider.dart';

import '../../app/theme/app_palette.dart';
import '../../core/utils/fa_num.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/jalali.dart';
import 'business_models.dart';
import 'business_provider.dart';
import 'invoice_pdf.dart';
import 'widgets.dart';

/// انبارداری: کالاها، هشدار کمبود، گردش موجودی و ارزش انبار.
class InventoryPage extends StatefulWidget {
  const InventoryPage({super.key});

  @override
  State<InventoryPage> createState() => _InventoryPageState();
}

class _InventoryPageState extends State<InventoryPage> {
  String _query = '';
  bool _onlyLow = false;

  Future<void> _itemForm([InventoryItem? existing]) async {
    final name = TextEditingController(text: existing?.name ?? '');
    final sku = TextEditingController(text: existing?.sku ?? '');
    final qty = TextEditingController(
      text: amountText(existing?.stockQty ?? 0),
    );
    final unit = TextEditingController(text: existing?.unit ?? 'عدد');
    final purchase = TextEditingController(
      text: amountText(existing?.purchasePrice ?? 0),
    );
    final sale = TextEditingController(
      text: amountText(existing?.salePrice ?? 0),
    );
    final minStock = TextEditingController(
      text: amountText(existing?.minStock ?? 0),
    );
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          existing == null ? 'کالای جدید' : 'ویرایش کالا',
          style: lalezar(18, ctx.pal.textPrimary),
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              BizTextField(controller: name, label: 'نام کالا/ماده *'),
              Row(
                children: [
                  Expanded(
                    child: BizTextField(
                      controller: sku,
                      label: 'کد کالا (SKU)',
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: BizTextField(controller: unit, label: 'واحد'),
                  ),
                ],
              ),
              Row(
                children: [
                  Expanded(
                    child: BizTextField(
                      controller: qty,
                      label: existing == null ? 'موجودی اولیه' : 'موجودی فعلی',
                      keyboardType: TextInputType.number,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: BizTextField(
                      controller: minStock,
                      label: 'حداقل موجودی (هشدار)',
                      keyboardType: TextInputType.number,
                    ),
                  ),
                ],
              ),
              Row(
                children: [
                  Expanded(
                    child: BizTextField(
                      controller: purchase,
                      label: 'قیمت خرید',
                      suffix: 'تومان',
                      keyboardType: TextInputType.number,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: BizTextField(
                      controller: sale,
                      label: 'قیمت فروش',
                      suffix: 'تومان',
                      keyboardType: TextInputType.number,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text('لغو', style: vazir(13, ctx.pal.textSecondary)),
          ),
          BizButton(label: 'ذخیره', onPressed: () => Navigator.pop(ctx, true)),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    if (name.text.trim().isEmpty) {
      showBizSnack(context, 'نام کالا الزامی است.', error: true);
      return;
    }
    final item = InventoryItem(
      id: existing?.id ?? BusinessSuiteProvider.newId(),
      name: name.text.trim(),
      sku: sku.text.trim(),
      stockQty: parseAmount(qty.text).toDouble(),
      unit: unit.text.trim().isEmpty ? 'عدد' : unit.text.trim(),
      purchasePrice: parseAmount(purchase.text),
      salePrice: parseAmount(sale.text),
      minStock: parseAmount(minStock.text).toDouble(),
    );
    final provider = context.read<BusinessSuiteProvider>();
    if (existing == null) {
      await provider.addInventoryItem(item);
    } else {
      await provider.updateInventoryItem(item);
    }
    if (mounted) showBizSnack(context, 'کالا ذخیره شد.');
  }

  Future<void> _adjust(InventoryItem item) async {
    final qty = TextEditingController();
    final note = TextEditingController();
    var type = StockMovementType.inStock;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: Text(
            'گردش موجودی ${item.name}',
            style: lalezar(18, ctx.pal.textPrimary),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'موجودی فعلی: ${FaNum.convert(amountText(item.stockQty))} ${item.unit}',
                style: vazir(13, ctx.pal.textSecondary),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 6,
                children: [
                  for (final t in [
                    StockMovementType.inStock,
                    StockMovementType.outStock,
                  ])
                    BizChip(
                      label: t.label,
                      color: BizColors.limeDeep,
                      selected: type == t,
                      onTap: () => setLocal(() => type = t),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              BizTextField(
                controller: qty,
                label: 'مقدار',
                suffix: item.unit,
                keyboardType: TextInputType.number,
              ),
              BizTextField(controller: note, label: 'توضیح'),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text('لغو', style: vazir(13, ctx.pal.textSecondary)),
            ),
            BizButton(
              label: 'ثبت گردش',
              onPressed: () => Navigator.pop(ctx, true),
            ),
          ],
        ),
      ),
    );
    if (ok != true || !mounted) return;
    final value = parseAmount(qty.text).toDouble();
    if (value <= 0) {
      showBizSnack(context, 'مقدار گردش باید بیشتر از صفر باشد.', error: true);
      return;
    }
    if (type == StockMovementType.outStock && value > item.stockQty) {
      showBizSnack(
        context,
        'مقدار خروج از موجودی فعلی بیشتر است.',
        error: true,
      );
      return;
    }
    await context.read<BusinessSuiteProvider>().adjustStock(
      item.id,
      type: type,
      qty: value,
      note: note.text.trim(),
    );
    if (mounted) showBizSnack(context, 'گردش موجودی ثبت شد.');
  }

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final provider = context.watch<BusinessSuiteProvider>();
    final low = provider.lowStockItems;
    final visible = provider.inventory.where((e) {
      if (_onlyLow && !e.isLowStock) return false;
      if (_query.isEmpty) return true;
      return e.name.contains(_query) || e.sku.contains(_query);
    }).toList();

    return BizScaffold(
      title: 'انبارداری',
      actions: [
        IconButton(
          tooltip: 'گزارش ارزش انبار (CSV)',
          onPressed: provider.inventory.isEmpty
              ? null
              : () => shareTextFile(
                  'inventory.csv',
                  provider.csvInventory(),
                  subject: 'گزارش ارزش انبار',
                ),
          icon: HugeIcon(
            icon: HugeIcons.strokeRoundedDownload04,
            color: pal.textPrimary,
            size: 22,
          ),
        ),
      ],
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: BizColors.lime,
        foregroundColor: BizColors.onLime,
        onPressed: () => _itemForm(),
        icon: const HugeIcon(
          icon: HugeIcons.strokeRoundedAdd01,
          color: BizColors.onLime,
          size: 20,
        ),
        label: Text(
          'کالای جدید',
          style: vazir(14, BizColors.onLime, weight: FontWeight.w800),
        ),
      ),
      body: !provider.loaded
          ? const BizSkeletonList()
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
              children: [
                BizHero(
                  title: 'ارزش انبار',
                  subtitle:
                      '${FaNum.ofInt(provider.inventory.length)} کالا | ${FaNum.ofInt(low.length)} هشدار کمبود',
                  trailing: const Biz3dIcon('dashboard', size: 84),
                  child: Row(
                    children: [
                      _heroStat('ارزش خرید', provider.inventoryPurchaseValue),
                      _heroStat('ارزش فروش', provider.inventorySaleValue),
                      _heroStat(
                        'سود بالقوه',
                        provider.inventorySaleValue -
                            provider.inventoryPurchaseValue,
                      ),
                    ],
                  ),
                ),
                if (low.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: BizColors.black,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: pal.warning),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            HugeIcon(
                              icon: HugeIcons.strokeRoundedAlert02,
                              color: pal.warning,
                              size: 21,
                            ),
                            const SizedBox(width: 9),
                            Text(
                              'هشدار کمبود موجودی',
                              style: vazir(
                                13.5,
                                Colors.white,
                                weight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                        for (final item in low)
                          Padding(
                            padding: const EdgeInsets.only(top: 7),
                            child: Text(
                              '${item.name}: ${FaNum.convert(amountText(item.stockQty))} ${item.unit}'
                              ' (حداقل ${FaNum.convert(amountText(item.minStock))})',
                              style: vazir(
                                12.5,
                                Colors.white.withValues(alpha: .88),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 14),
                TextField(
                  onChanged: (v) => setState(() => _query = v.trim()),
                  style: vazir(14, pal.textPrimary),
                  decoration: InputDecoration(
                    hintText: 'جستجو: نام کالا یا کد SKU',
                    hintStyle: vazir(13, pal.textMuted),
                    prefixIcon: HugeIcon(
                      icon: HugeIcons.strokeRoundedSearch01,
                      color: pal.textMuted,
                      size: 20,
                    ),
                    filled: true,
                    fillColor: pal.surface,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide(color: pal.border),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide(color: pal.border),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  children: [
                    BizChip(
                      label: 'همه کالاها',
                      color: pal.textSecondary,
                      selected: !_onlyLow,
                      onTap: () => setState(() => _onlyLow = false),
                    ),
                    BizChip(
                      label: 'فقط کمبودها',
                      color: pal.warning,
                      selected: _onlyLow,
                      onTap: () => setState(() => _onlyLow = true),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                if (visible.isEmpty)
                  BizEmptyState(
                    icon3d: 'dashboard',
                    title: provider.inventory.isEmpty
                        ? 'انبار خالی است'
                        : 'کالایی پیدا نشد',
                    message: provider.inventory.isEmpty
                        ? 'کالا و مواد را با موجودی و حداقل هشدار ثبت کنید؛ با فروش فاکتور، موجودی خودکار کم می‌شود.'
                        : 'جستجو یا فیلتر را تغییر دهید.',
                    actionLabel: provider.inventory.isEmpty
                        ? 'افزودن کالا'
                        : null,
                    onAction: provider.inventory.isEmpty
                        ? () => _itemForm()
                        : null,
                  )
                else
                  for (var i = 0; i < visible.length; i++) ...[
                    StaggeredEntrance(
                      index: i,
                      child: _itemCard(visible[i], provider),
                    ),
                    const SizedBox(height: 10),
                  ],
                const SectionTitle('گردش‌های اخیر موجودی'),
                if (provider.stockMovements.isEmpty)
                  const BizEmptyState(
                    icon3d: 'reports',
                    title: 'گردشی ثبت نشده',
                    message:
                        'ورود، خروج و کسر خودکار فاکتور/پروژه اینجا ثبت می‌شود.',
                  )
                else
                  for (final movement in provider.stockMovements.take(30))
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: BizCard(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 11,
                        ),
                        child: Row(
                          children: [
                            HugeIcon(
                              icon: movement.type == StockMovementType.outStock
                                  ? HugeIcons.strokeRoundedLogout03
                                  : HugeIcons.strokeRoundedLogin03,
                              color: movement.type == StockMovementType.outStock
                                  ? pal.danger
                                  : pal.success,
                              size: 20,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${movement.type.label} ${movement.itemName}: '
                                    '${FaNum.convert(amountText(movement.qty))}',
                                    style: vazir(
                                      13,
                                      pal.textPrimary,
                                      weight: FontWeight.w800,
                                    ),
                                  ),
                                  Text(
                                    [
                                      JalaliDate.fromDateTime(
                                        movement.createdAt,
                                      ).numeric,
                                      if (movement.reference.isNotEmpty)
                                        movement.reference,
                                      if (movement.note.isNotEmpty)
                                        movement.note,
                                    ].join(' | '),
                                    style: vazir(11.5, pal.textSecondary),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
              ],
            ),
    );
  }

  Widget _heroStat(String label, num value) => Expanded(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: vazir(11.5, Colors.white.withValues(alpha: .6))),
        CounterText(
          value: value,
          money: true,
          style: lalezar(15, BizColors.lime),
        ),
      ],
    ),
  );

  Widget _itemCard(InventoryItem item, BusinessSuiteProvider provider) {
    final pal = context.pal;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: pal.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: item.isLowStock ? pal.warning : pal.border,
          width: item.isLowStock ? 1.8 : 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.name,
                      style: vazir(
                        15,
                        pal.textPrimary,
                        weight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      [
                        if (item.sku.isNotEmpty) 'SKU: ${item.sku}',
                        'خرید ${Fmt.money(item.purchasePrice)}',
                        'فروش ${Fmt.money(item.salePrice)}',
                      ].join(' | '),
                      style: vazir(12, pal.textSecondary),
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    '${FaNum.convert(amountText(item.stockQty))} ${item.unit}',
                    style: lalezar(
                      17,
                      item.isLowStock ? pal.warning : BizColors.limeDeep,
                    ),
                  ),
                  Text(
                    item.isLowStock
                        ? 'کمبود! حداقل ${FaNum.convert(amountText(item.minStock))}'
                        : 'موجودی',
                    style: vazir(
                      11,
                      item.isLowStock ? pal.warning : pal.textMuted,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'ارزش خرید: ${Fmt.money(item.purchaseValue)} | ارزش فروش: ${Fmt.money(item.saleValue)}',
            style: vazir(12, pal.textSecondary),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              BizButton(
                label: 'ورود/خروج',
                icon: HugeIcons.strokeRoundedRefresh,
                onPressed: () => _adjust(item),
              ),
              BizChip(
                label: 'ویرایش',
                color: BizColors.limeDeep,
                onTap: () => _itemForm(item),
              ),
              BizChip(
                label: 'حذف',
                color: pal.danger,
                onTap: () => provider.deleteInventoryItem(item.id),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
