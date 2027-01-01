import 'dart:async';
import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:provider/provider.dart';
import '../../core/widgets/glass_search_bar.dart';

import '../../app/theme/app_palette.dart';
import '../../core/utils/fa_num.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/jalali.dart';
import 'business_models.dart';
import 'business_provider.dart';
import 'invoice_pdf.dart';
import 'widgets.dart';

enum _ProductSort {
  stock('موجودی'),
  name('نام'),
  price('قیمت');

  const _ProductSort(this.label);
  final String label;
}

/// آیکون اختصاصی هر نوع گردش انبار (HugeIcons).
List<List<dynamic>> _movementIcon(StockMovementType type) => switch (type) {
  StockMovementType.inStock => HugeIcons.strokeRoundedArrowDownToLine,
  StockMovementType.outStock => HugeIcons.strokeRoundedArrowUpFromLine,
  StockMovementType.purchase => HugeIcons.strokeRoundedShoppingCart01,
  StockMovementType.sale => HugeIcons.strokeRoundedStore01,
  StockMovementType.projectUse => HugeIcons.strokeRoundedFactory01,
  StockMovementType.adjustment => HugeIcons.strokeRoundedSettings01,
};

/// آیکون اختصاصی هر وضعیت موجودی.
List<List<dynamic>> _stockIcon(StockLevel level) => switch (level) {
  StockLevel.low => HugeIcons.strokeRoundedAlert02,
  StockLevel.near => HugeIcons.strokeRoundedAlertCircle,
  StockLevel.ok => HugeIcons.strokeRoundedCheckmarkCircle02,
};

/// آیکون اختصاصی چیپ هر پوشه (به‌ترتیب پوشه‌ها می‌چرخد تا هر چیپ نشان خودش را داشته باشد).
const _folderChipIcons = <List<List<dynamic>>>[
  HugeIcons.strokeRoundedFolder01,
  HugeIcons.strokeRoundedBox,
  HugeIcons.strokeRoundedPackage,
  HugeIcons.strokeRoundedLayers01,
  HugeIcons.strokeRoundedTag01,
  HugeIcons.strokeRoundedWarehouse,
  HugeIcons.strokeRoundedArchive01,
  HugeIcons.strokeRoundedFolderCheck,
];

/// کالا و انبارداری (مرحلهٔ ۳): تب کالاها با پوشه‌بندی، فعال/بایگانی،
/// بارکد و هشدار حداقل؛ تب گردش انبار با ارزش کل و گردش‌ها.
class InventoryPage extends StatefulWidget {
  const InventoryPage({super.key, this.initialTab = 0, this.autoAdd});
  final String? autoAdd;

  /// ۰ = کالاها، ۱ = گردش انبار.
  final int initialTab;

  @override
  State<InventoryPage> createState() => _InventoryPageState();
}

class _InventoryPageState extends State<InventoryPage> {
  late int _tab = widget.initialTab;
  String _query = '';

  Timer? _searchDebounce;

  void _onQueryChanged(String value) {
    _searchDebounce?.cancel();
    final query = value.trim();
    if (query.isEmpty) {
      if (_query.isNotEmpty) setState(() => _query = '');
      return;
    }
    _searchDebounce = Timer(const Duration(milliseconds: 250), () {
      if (mounted) setState(() => _query = query);
    });
  }

  /// null = همه پوشه‌ها، '' = بدون پوشه، وگرنه شناسهٔ پوشه.
  String? _folderFilter;
  bool _archivedTab = false;
  bool _onlyLow = false;
  _ProductSort _sort = _ProductSort.stock;
  StockMovementType? _movementFilter;

  @override
  void initState() {
    super.initState();
    if (widget.autoAdd != null) {
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => widget.autoAdd == 'movement'
            ? _pickProductForMovement(context.read<BusinessSuiteProvider>())
            : _productForm(),
      );
    }
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    super.dispose();
  }

  @override
  void didUpdateWidget(InventoryPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialTab != widget.initialTab) {
      _tab = widget.initialTab;
    }
  }

  // ---------------------------------------------------------- فرم کالا
  Future<void> _productForm([InventoryItem? existing]) async {
    final provider = context.read<BusinessSuiteProvider>();
    final name = TextEditingController(text: existing?.name ?? '');
    final barcode = TextEditingController(text: existing?.displayBarcode ?? '');
    final sale = TextEditingController(
      text: existing == null || existing.salePrice == 0
          ? ''
          : amountText(existing.salePrice),
    );
    final purchase = TextEditingController(
      text: existing == null || existing.purchasePrice == 0
          ? ''
          : amountText(existing.purchasePrice),
    );
    var unit = existing?.unit ?? provider.defaultUnit;
    final qty = TextEditingController(
      text: amountText(existing?.stockQty ?? 0),
    );
    final minStock = TextEditingController(
      text: amountText(existing?.minStock ?? 5),
    );
    final description = TextEditingController(
      text: existing?.description ?? '',
    );
    String? folderId =
        existing?.folderId ??
        (_folderFilter != null && _folderFilter!.isNotEmpty
            ? _folderFilter
            : null);
    String? error;

    final saved = await showModalBottomSheet<InventoryItem>(
      context: context,
      // شیت باید روی ناوبری اصلی باز شود؛ در ناوبری داخلی صفحه، نوبار
      // شناور و دکمهٔ + روی بخش پایینی فرم می‌مانند.
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) {
          final pal = ctx.pal;
          final media = MediaQuery.of(ctx);
          final keyboardBottom = media.viewInsets.bottom;
          final availableHeight = media.size.height - keyboardBottom;
          return Padding(
            padding: EdgeInsets.only(bottom: keyboardBottom),
            child: Container(
              key: const ValueKey('product-form-sheet'),
              constraints: BoxConstraints(maxHeight: availableHeight * .92),
              decoration: BoxDecoration(
                color: pal.background,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(28),
                ),
              ),
              child: SingleChildScrollView(
                key: const ValueKey('product-form-scroll'),
                // فاصلهٔ امن پایین: آخرین فیلد و دکمهٔ ذخیره همیشه کامل
                // بالای لبهٔ صفحه/کیبورد اسکرول می‌شوند.
                padding: EdgeInsets.fromLTRB(
                  18,
                  14,
                  18,
                  28 + (keyboardBottom > 0 ? 0 : media.padding.bottom),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            existing == null ? 'کالای جدید' : 'ویرایش کالا',
                            style: lalezar(20, pal.textPrimary),
                          ),
                        ),
                        IconButton(
                          tooltip: 'بستن',
                          onPressed: () => Navigator.pop(ctx),
                          icon: HugeIcon(
                            icon: HugeIcons.strokeRoundedCancel01,
                            color: pal.textMuted,
                            size: 20,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    BizTextField(
                      controller: name,
                      label: 'نام کالا *',
                      hint: 'مثلاً روغن زیتون ۱ لیتری',
                    ),
                    Row(
                      children: [
                        Expanded(
                          child: BizTextField(
                            controller: sale,
                            label: 'قیمت پیش‌فرض (اختیاری)',
                            hint: 'تومان',
                            keyboardType: TextInputType.number,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: BizTextField(
                            controller: barcode,
                            label: 'بارکد',
                            hint: 'اسکن یا تایپ…',
                            keyboardType: TextInputType.number,
                          ),
                        ),
                      ],
                    ),
                    BizTextField(
                      controller: purchase,
                      label: 'قیمت خرید',
                      suffix: 'تومان',
                      keyboardType: TextInputType.number,
                    ),
                    Row(
                      children: [
                        Expanded(
                          child: UnitDropdown(
                            value: unit,
                            units: provider.units,
                            onChanged: (v) => setLocal(() => unit = v),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: DropdownButtonFormField<String?>(
                              initialValue: folderId,
                              isExpanded: true,
                              decoration: InputDecoration(
                                labelText: 'پوشه',
                                labelStyle: vazir(13, pal.textSecondary),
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
                              style: vazir(13.5, pal.textPrimary),
                              items: [
                                const DropdownMenuItem<String?>(
                                  value: null,
                                  child: Text('بدون پوشه'),
                                ),
                                for (final f in provider.productFolders)
                                  DropdownMenuItem<String?>(
                                    value: f.id,
                                    child: Text(f.name),
                                  ),
                              ],
                              onChanged: (v) => setLocal(() => folderId = v),
                            ),
                          ),
                        ),
                      ],
                    ),
                    Row(
                      children: [
                        Expanded(
                          child: BizTextField(
                            controller: qty,
                            label: existing == null
                                ? 'موجودی اولیه'
                                : 'موجودی فعلی',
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
                    BizTextField(
                      controller: description,
                      label: 'توضیحات',
                      hint: 'یادداشت درباره کالا…',
                      maxLines: 2,
                    ),
                    if (error != null) ...[
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: pal.dangerSoft,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Row(
                          children: [
                            HugeIcon(
                              icon: HugeIcons.strokeRoundedAlert02,
                              color: pal.danger,
                              size: 18,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                error!,
                                style: vazir(
                                  12.5,
                                  pal.danger,
                                  weight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],
                    BizButton(
                      key: const ValueKey('product-form-save'),
                      label: existing == null ? 'ذخیره کالا' : 'ذخیره تغییرات',
                      expand: true,
                      onPressed: () {
                        final itemName = name.text.trim();
                        final code = barcode.text.trim();
                        final saleValue = parseAmount(sale.text);
                        final purchaseValue = parseAmount(purchase.text);
                        final qtyValue = parseAmount(qty.text).toDouble();
                        final minValue = parseAmount(minStock.text).toDouble();
                        String? problem;
                        if (itemName.isEmpty) {
                          problem = 'نام کالا الزامی است.';
                        } else if (saleValue < 0 || purchaseValue < 0) {
                          problem = 'قیمت‌ها نمی‌توانند منفی باشند.';
                        } else if (qtyValue < 0 || minValue < 0) {
                          problem =
                              'موجودی و حداقل موجودی نمی‌توانند منفی باشند.';
                        } else if (provider.barcodeExists(
                          code,
                          excludeId: existing?.id,
                        )) {
                          problem =
                              'بارکد «${FaNum.convert(code)}» برای کالای دیگری ثبت شده است.';
                        }
                        if (problem != null) {
                          setLocal(() => error = problem);
                          return;
                        }
                        Navigator.pop(
                          ctx,
                          InventoryItem(
                            id: existing?.id ?? BusinessSuiteProvider.newId(),
                            name: itemName,
                            sku: code,
                            barcode: code,
                            folderId: folderId,
                            description: description.text.trim(),
                            archived: existing?.archived ?? false,
                            stockQty: qtyValue,
                            unit: unit,
                            purchasePrice: purchaseValue,
                            salePrice: saleValue,
                            minStock: minValue,
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
    if (saved == null || !mounted) return;
    if (existing == null) {
      await provider.addInventoryItem(saved);
    } else {
      await provider.updateInventoryItem(saved);
    }
    if (mounted) {
      showBizSnack(
        context,
        existing == null
            ? 'کالای «${saved.name}» ثبت شد.'
            : 'تغییرات «${saved.name}» ذخیره شد.',
      );
    }
  }

  // ---------------------------------------------------------- پوشه‌ها
  Future<void> _folderForm([ProductFolder? existing]) async {
    final provider = context.read<BusinessSuiteProvider>();
    final name = TextEditingController(text: existing?.name ?? '');
    String? error;
    final action = await showDialog<String>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: Text(
            existing == null ? 'پوشه جدید' : 'ویرایش پوشه',
            style: lalezar(18, ctx.pal.textPrimary),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              BizTextField(
                controller: name,
                label: 'نام پوشه *',
                hint: 'مثلاً مواد اولیه',
              ),
              if (error != null)
                Text(
                  error!,
                  style: vazir(12.5, ctx.pal.danger, weight: FontWeight.w700),
                ),
              if (existing != null) ...[
                const SizedBox(height: 6),
                Text(
                  '${FaNum.ofInt(provider.productCountInFolder(existing.id))} کالا در این پوشه است؛ با حذف پوشه، کالاها «بدون پوشه» می‌شوند.',
                  style: vazir(12, ctx.pal.textSecondary),
                ),
              ],
            ],
          ),
          actions: [
            if (existing != null)
              TextButton(
                onPressed: () => Navigator.pop(ctx, 'delete'),
                child: Text(
                  'حذف پوشه',
                  style: vazir(13, ctx.pal.danger, weight: FontWeight.w800),
                ),
              ),
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text('لغو', style: vazir(13, ctx.pal.textSecondary)),
            ),
            BizButton(
              label: existing == null ? 'ساخت پوشه' : 'ذخیره',
              onPressed: () {
                final value = name.text.trim();
                if (value.isEmpty) {
                  setLocal(() => error = 'نام پوشه الزامی است.');
                  return;
                }
                if (provider.folderNameExists(value, excludeId: existing?.id)) {
                  setLocal(() => error = 'پوشه‌ای با این نام وجود دارد.');
                  return;
                }
                Navigator.pop(ctx, 'save');
              },
            ),
          ],
        ),
      ),
    );
    if (action == null || !mounted) return;
    if (action == 'delete' && existing != null) {
      await provider.deleteProductFolder(existing.id);
      if (!mounted) return;
      setState(() {
        if (_folderFilter == existing.id) _folderFilter = null;
      });
      showBizSnack(context, 'پوشه «${existing.name}» حذف شد.');
      return;
    }
    if (existing == null) {
      final folder = await provider.addProductFolder(name.text);
      if (!mounted) return;
      setState(() => _folderFilter = folder.id);
      showBizSnack(context, 'پوشه «${folder.name}» ساخته شد.');
    } else {
      await provider.renameProductFolder(existing.id, name.text);
      if (mounted) showBizSnack(context, 'نام پوشه تغییر کرد.');
    }
  }

  // ---------------------------------------------------------- گردش دستی
  Future<void> _adjust(InventoryItem item) async {
    final qty = TextEditingController();
    final note = TextEditingController();
    var type = StockMovementType.inStock;
    String? error;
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
                    StockMovementType.purchase,
                  ])
                    BizChip(
                      label: t.label,
                      icon: _movementIcon(t),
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
              BizTextField(
                controller: note,
                label: 'دلیل گردش',
                hint: 'مثلاً خرید از تأمین‌کننده، برگشت از مشتری…',
              ),
              if (error != null)
                Text(
                  error!,
                  style: vazir(12.5, ctx.pal.danger, weight: FontWeight.w700),
                ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text('لغو', style: vazir(13, ctx.pal.textSecondary)),
            ),
            BizButton(
              label: 'ثبت گردش',
              onPressed: () {
                final value = parseAmount(qty.text).toDouble();
                if (value <= 0) {
                  setLocal(() => error = 'مقدار گردش باید بیشتر از صفر باشد.');
                  return;
                }
                if (type.isOut && value > item.stockQty) {
                  setLocal(
                    () => error = 'مقدار خروج از موجودی فعلی بیشتر است.',
                  );
                  return;
                }
                Navigator.pop(ctx, true);
              },
            ),
          ],
        ),
      ),
    );
    if (ok != true || !mounted) return;
    await context.read<BusinessSuiteProvider>().adjustStock(
      item.id,
      type: type,
      qty: parseAmount(qty.text).toDouble(),
      note: note.text.trim(),
    );
    if (mounted) showBizSnack(context, 'گردش موجودی ثبت شد.');
  }

  Future<void> _confirmDelete(InventoryItem item) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('حذف کالا', style: lalezar(18, ctx.pal.textPrimary)),
        content: Text(
          'کالای «${item.name}» حذف شود؟ گردش‌های ثبت‌شدهٔ آن در تاریخچه می‌ماند. برای نگه‌داشتن کالا بدون نمایش در فهرست فعال، بایگانی کنید.',
          style: vazir(13, ctx.pal.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text('لغو', style: vazir(13, ctx.pal.textSecondary)),
          ),
          BizButton(
            label: 'حذف',
            dark: true,
            onPressed: () => Navigator.pop(ctx, true),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    await context.read<BusinessSuiteProvider>().deleteInventoryItem(item.id);
    if (mounted) showBizSnack(context, 'کالای «${item.name}» حذف شد.');
  }

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final provider = context.watch<BusinessSuiteProvider>();
    final low = provider.lowStockItems;
    final activeCount = provider.activeInventory.length;

    return BizScaffold(
      title: _tab == 0 ? 'کالا و انبار' : 'گردش انبار',
      body: !provider.loaded
          ? const BizSkeletonList()
          : CustomScrollView(
              slivers: [
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
                  sliver: SliverList.list(
                    children: [
                      Text(
                        _tab == 0
                            ? '${FaNum.ofInt(activeCount)} کالا'
                                  '${low.isEmpty ? '' : ' · ${FaNum.ofInt(low.length)} کالا کم‌موجود'}'
                            : 'ورود و خروج کالا',
                        style: vazir(12.5, pal.textSecondary),
                      ),
                      const SizedBox(height: 12),
                      _mainTabs(pal),
                      const SizedBox(height: 14),
                    ],
                  ),
                ),
                if (_tab == 0)
                  ..._productsTab(provider, low)
                else
                  ..._movementsTab(provider, low),
              ],
            ),
    );
  }

  Widget _mainTabs(AppPalette pal) {
    Widget tab(int index, String label, List<List<dynamic>> icon) {
      final selected = _tab == index;
      return Expanded(
        child: InkWell(
          onTap: () => setState(() => _tab = index),
          borderRadius: BorderRadius.circular(16),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            padding: const EdgeInsets.symmetric(vertical: 11),
            decoration: BoxDecoration(
              color: selected
                  ? (pal.isDark ? BizColors.lime : BizColors.blackGlass)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                HugeIcon(
                  icon: icon,
                  color: selected
                      ? (pal.isDark ? Colors.white : BizColors.lime)
                      : pal.textSecondary,
                  size: 18,
                ),
                const SizedBox(width: 7),
                Text(
                  label,
                  style: vazir(
                    13.5,
                    selected ? Colors.white : pal.textSecondary,
                    weight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: pal.surfaceAlt,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: pal.border),
      ),
      child: Row(
        children: [
          tab(0, 'کالاها', HugeIcons.strokeRoundedPackage),
          tab(1, 'گردش انبار', HugeIcons.strokeRoundedArrowUpDown),
        ],
      ),
    );
  }

  // ---------------------------------------------------------- تب کالاها
  List<Widget> _productsTab(
    BusinessSuiteProvider provider,
    List<InventoryItem> low,
  ) {
    final pal = context.pal;
    final query = FaNum.toLatin(_query).toLowerCase();
    final visible = provider.inventory.where((e) {
      if (e.archived != _archivedTab) return false;
      if (_onlyLow && !e.isLowStock) return false;
      if (_folderFilter != null) {
        if (_folderFilter!.isEmpty) {
          if (e.folderId != null) return false;
        } else if (e.folderId != _folderFilter) {
          return false;
        }
      }
      if (query.isEmpty) return true;
      return e.name.toLowerCase().contains(query) ||
          FaNum.toLatin(e.displayBarcode).toLowerCase().contains(query) ||
          provider.folderName(e.folderId).contains(_query);
    }).toList();
    switch (_sort) {
      case _ProductSort.stock:
        visible.sort((a, b) => a.stockQty.compareTo(b.stockQty));
      case _ProductSort.name:
        visible.sort((a, b) => a.name.compareTo(b.name));
      case _ProductSort.price:
        visible.sort((a, b) => b.salePrice.compareTo(a.salePrice));
    }
    final hasUnfiled = provider.inventory.any((e) => e.folderId == null);

    return [
      SliverPadding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        sliver: SliverList.list(
          children: [
            DatadateInlineGlassSearch(
              hint: 'جستجو در نام کالا یا بارکد…',
              onChanged: _onQueryChanged,
            ),
            const SizedBox(height: 12),
            ChipFilterRow(
              children: [
                _folderChip(
                  label: 'همه پوشه‌ها',
                  icon: HugeIcons.strokeRoundedLayers01,
                  selected: _folderFilter == null,
                  onTap: () => setState(() => _folderFilter = null),
                ),
                for (var i = 0; i < provider.productFolders.length; i++)
                  _folderChip(
                    label: provider.productFolders[i].name,
                    icon: _folderChipIcons[i % _folderChipIcons.length],
                    selected: _folderFilter == provider.productFolders[i].id,
                    onTap: () => setState(
                      () => _folderFilter = provider.productFolders[i].id,
                    ),
                    onEdit: () => _folderForm(provider.productFolders[i]),
                  ),
                if (hasUnfiled && provider.productFolders.isNotEmpty)
                  _folderChip(
                    label: 'بدون پوشه',
                    icon: HugeIcons.strokeRoundedFolder02,
                    selected: _folderFilter == '',
                    onTap: () => setState(() => _folderFilter = ''),
                  ),
                InkWell(
                  onTap: () => _folderForm(),
                  borderRadius: BorderRadius.circular(99),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: BizColors.lime.withValues(alpha: .16),
                      borderRadius: BorderRadius.circular(99),
                      border: Border.all(
                        color: BizColors.limeDeep.withValues(alpha: .55),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const HugeIcon(
                          icon: HugeIcons.strokeRoundedFolderAdd,
                          color: BizColors.limeDeep,
                          size: 16,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          'پوشه جدید',
                          style: vazir(
                            12.5,
                            BizColors.limeDeep,
                            weight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            _activeArchivedTabs(provider),
            if (!_archivedTab && low.isNotEmpty) ...[
              const SizedBox(height: 12),
              InkWell(
                onTap: () => setState(() => _onlyLow = !_onlyLow),
                borderRadius: BorderRadius.circular(18),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: pal.isDark
                        ? pal.warning.withValues(alpha: .16)
                        : const Color(0xFFFBF0DC),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: pal.warning.withValues(alpha: .5),
                    ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 30,
                        height: 30,
                        decoration: BoxDecoration(
                          color: pal.warning,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Center(
                          child: HugeIcon(
                            icon: HugeIcons.strokeRoundedAlert02,
                            color: Colors.white,
                            size: 17,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          '${FaNum.ofInt(low.length)} کالا به حداقل موجودی رسیده‌اند',
                          style: vazir(
                            13,
                            pal.isDark ? pal.warning : const Color(0xFF9A6414),
                            weight: FontWeight.w800,
                          ),
                        ),
                      ),
                      Text(
                        _onlyLow ? 'نمایش همه' : 'مشاهده ←',
                        style: vazir(
                          12,
                          pal.isDark ? pal.warning : const Color(0xFF9A6414),
                          weight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
            Padding(
              padding: const EdgeInsets.only(top: 18, bottom: 10),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      _archivedTab ? 'کالاهای بایگانی‌شده' : 'کالاهای فعال',
                      style: lalezar(17, pal.textPrimary),
                    ),
                  ),
                  InkWell(
                    onTap: () => setState(() {
                      _sort =
                          _ProductSort.values[(_sort.index + 1) %
                              _ProductSort.values.length];
                    }),
                    borderRadius: BorderRadius.circular(99),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const HugeIcon(
                            icon: HugeIcons.strokeRoundedArrowUpDown,
                            color: BizColors.limeDeep,
                            size: 15,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            'مرتب‌سازی: ${_sort.label}',
                            style: vazir(
                              12,
                              BizColors.limeDeep,
                              weight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      if (visible.isEmpty)
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 110),
          sliver: SliverToBoxAdapter(child: _productsEmptyState(provider)),
        )
      else
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 110),
          sliver: SliverList.builder(
            itemCount: visible.length,
            itemBuilder: (context, i) => _listCardSegment(
              index: i,
              count: visible.length,
              child: Column(
                children: [
                  if (i > 0)
                    Divider(
                      height: 1,
                      indent: 16,
                      endIndent: 16,
                      color: pal.border,
                    ),
                  _productRow(visible[i], provider),
                ],
              ),
            ),
          ),
        ),
    ];
  }

  /// قطعهٔ کارت فهرست تنبل: همان سطح/حاشیه/گردی BizCard، ولی هر ردیف
  /// جدا ساخته می‌شود تا SliverList.builder فقط ردیف‌های دیده‌شده را بسازد.
  Widget _listCardSegment({
    required int index,
    required int count,
    required Widget child,
  }) {
    final pal = context.pal;
    final first = index == 0;
    final last = index == count - 1;
    final side = BorderSide(color: pal.border);
    return Container(
      padding: EdgeInsets.fromLTRB(0, first ? 0 : 0, 0, last ? 0 : 0),
      decoration: BoxDecoration(
        color: pal.surface,
        borderRadius: BorderRadius.vertical(
          top: first ? const Radius.circular(24) : Radius.zero,
          bottom: last ? const Radius.circular(24) : Radius.zero,
        ),
        border: Border(
          left: side,
          right: side,
          top: first ? side : BorderSide.none,
          bottom: last ? side : BorderSide.none,
        ),
      ),
      child: child,
    );
  }

  Widget _productsEmptyState(BusinessSuiteProvider provider) {
    if (provider.inventory.isEmpty) {
      return BizEmptyState(
        icon3d: 'dashboard',
        title: 'هنوز کالایی ثبت نشده',
        message:
            'کالا و مواد را با پوشه، بارکد، قیمت پیش‌فرض و حداقل موجودی ثبت کنید؛ با فروش فاکتور، موجودی خودکار کم می‌شود.',
        actionLabel: 'افزودن کالا',
        onAction: () => _productForm(),
      );
    }
    if (_archivedTab && provider.archivedInventory.isEmpty) {
      return const BizEmptyState(
        icon3d: 'dashboard',
        title: 'کالای بایگانی‌شده‌ای نیست',
        message:
            'کالاهایی که بایگانی کنید اینجا دیده می‌شوند و از فهرست فعال کنار می‌روند.',
      );
    }
    return BizEmptyState(
      icon3d: 'dashboard',
      title: 'کالایی پیدا نشد',
      message: _onlyLow
          ? 'کالای کم‌موجودی در این پوشه نیست؛ فیلتر هشدار را بردارید.'
          : 'جستجو یا پوشهٔ انتخاب‌شده را تغییر دهید.',
      actionLabel: 'نمایش همه کالاها',
      onAction: () {
        _searchDebounce?.cancel();
        setState(() {
          _query = '';
          _folderFilter = null;
          _onlyLow = false;
        });
      },
    );
  }

  Widget _folderChip({
    required String label,
    required bool selected,
    required VoidCallback onTap,
    VoidCallback? onEdit,
    List<List<dynamic>>? icon,
  }) {
    final pal = context.pal;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(99),
      child: Container(
        padding: EdgeInsetsDirectional.fromSTEB(
          14,
          8,
          onEdit == null ? 14 : 6,
          8,
        ),
        decoration: BoxDecoration(
          color: selected ? BizColors.blackGlass : pal.surface,
          borderRadius: BorderRadius.circular(99),
          border: Border.all(
            color: selected ? BizColors.blackGlass : pal.border,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              HugeIcon(
                icon: icon,
                size: 16,
                color: selected ? BizColors.lime : BizColors.limeDeep,
              ),
              const SizedBox(width: 6),
            ],
            Text(
              label,
              style: vazir(
                12.5,
                selected ? BizColors.lime : pal.textPrimary,
                weight: FontWeight.w700,
              ),
            ),
            if (onEdit != null) ...[
              const SizedBox(width: 4),
              InkWell(
                onTap: onEdit,
                borderRadius: BorderRadius.circular(99),
                child: Padding(
                  padding: const EdgeInsets.all(3),
                  child: HugeIcon(
                    icon: HugeIcons.strokeRoundedEdit02,
                    color: selected ? BizColors.lime : pal.textMuted,
                    size: 14,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _activeArchivedTabs(BusinessSuiteProvider provider) {
    final pal = context.pal;
    Widget tab(
      bool archived,
      String label,
      int count,
      List<List<dynamic>> icon,
    ) {
      final selected = _archivedTab == archived;
      return Expanded(
        child: InkWell(
          onTap: () => setState(() {
            _archivedTab = archived;
            if (archived) _onlyLow = false;
          }),
          borderRadius: BorderRadius.circular(16),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            padding: const EdgeInsets.symmetric(vertical: 10),
            decoration: BoxDecoration(
              color: selected
                  ? (pal.isDark ? BizColors.lime : pal.surface)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(16),
              boxShadow: selected
                  ? [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: .06),
                        blurRadius: 10,
                        offset: const Offset(0, 3),
                      ),
                    ]
                  : null,
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                HugeIcon(
                  icon: icon,
                  size: 17,
                  color: selected
                      ? (pal.isDark ? Colors.white : BizColors.limeDeep)
                      : pal.textSecondary,
                ),
                const SizedBox(width: 6),
                Text(
                  '$label (${FaNum.ofInt(count)})',
                  textAlign: TextAlign.center,
                  style: vazir(
                    13,
                    selected
                        ? (pal.isDark ? Colors.white : pal.textPrimary)
                        : pal.textSecondary,
                    weight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: pal.surfaceAlt,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          tab(
            false,
            'فعال',
            provider.activeInventory.length,
            HugeIcons.strokeRoundedCheckmarkCircle02,
          ),
          tab(
            true,
            'بایگانی‌شده',
            provider.archivedInventory.length,
            HugeIcons.strokeRoundedArchive01,
          ),
        ],
      ),
    );
  }

  (Color, Color) _stockColors(StockLevel level) {
    final pal = context.pal;
    return switch (level) {
      StockLevel.low => (pal.dangerSoft, pal.danger),
      StockLevel.near => (
        pal.isDark
            ? pal.warning.withValues(alpha: .18)
            : const Color(0xFFFBF0DC),
        pal.isDark ? pal.warning : const Color(0xFF9A6414),
      ),
      StockLevel.ok => (
        pal.successSoft,
        pal.isDark ? pal.success : const Color(0xFF4E7A1E),
      ),
    };
  }

  Widget _productRow(InventoryItem item, BusinessSuiteProvider provider) {
    final pal = context.pal;
    final (chipBg, chipFg) = _stockColors(item.stockLevel);
    final folder = provider.folderName(item.folderId);
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 13, 14, 11),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: BizColors.blackGlass,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Center(
                  child: HugeIcon(
                    icon: HugeIcons.strokeRoundedPackage,
                    color: BizColors.lime,
                    size: 22,
                  ),
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.name,
                      style: vazir(
                        14.5,
                        pal.textPrimary,
                        weight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      item.displayBarcode.isEmpty
                          ? 'بدون بارکد · $folder'
                          : 'بارکد ${FaNum.convert(item.displayBarcode)} · $folder',
                      style: vazir(11.5, pal.textSecondary),
                    ),
                    if (item.description.isNotEmpty)
                      Text(
                        item.description,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: vazir(11.5, pal.textMuted),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: chipBg,
                      borderRadius: BorderRadius.circular(99),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        HugeIcon(
                          icon: _stockIcon(item.stockLevel),
                          size: 14,
                          color: chipFg,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          'موجودی ${FaNum.convert(amountText(item.stockQty))} ${item.unit}',
                          style: vazir(11.5, chipFg, weight: FontWeight.w800),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 5),
                  if (item.salePrice > 0) ...[
                    Text(
                      Fmt.money(item.salePrice, withUnit: false),
                      style: vazir(
                        14,
                        pal.textPrimary,
                        weight: FontWeight.w900,
                      ),
                    ),
                    Text('تومان', style: vazir(10.5, pal.textMuted)),
                  ] else
                    Text('بدون قیمت پیش‌فرض', style: vazir(11, pal.textMuted)),
                ],
              ),
            ],
          ),
          const SizedBox(height: 9),
          Wrap(
            spacing: 7,
            runSpacing: 7,
            children: [
              BizChip(
                label: 'ویرایش',
                icon: HugeIcons.strokeRoundedEdit02,
                color: BizColors.limeDeep,
                onTap: () => _productForm(item),
              ),
              if (!item.archived)
                BizChip(
                  label: 'ورود/خروج',
                  icon: HugeIcons.strokeRoundedArrowUpDown,
                  color: pal.info,
                  onTap: () => _adjust(item),
                ),
              BizChip(
                label: item.archived ? 'فعال‌سازی' : 'بایگانی',
                icon: item.archived
                    ? HugeIcons.strokeRoundedArchiveRestore
                    : HugeIcons.strokeRoundedArchive01,
                color: pal.warning,
                onTap: () async {
                  await provider.setProductArchived(item.id, !item.archived);
                  if (mounted) {
                    showBizSnack(
                      context,
                      item.archived
                          ? 'کالای «${item.name}» فعال شد.'
                          : 'کالای «${item.name}» بایگانی شد.',
                    );
                  }
                },
              ),
              BizChip(
                label: 'حذف',
                icon: HugeIcons.strokeRoundedDelete02,
                color: pal.danger,
                onTap: () => _confirmDelete(item),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------- تب گردش انبار
  Future<void> _pickProductForMovement(BusinessSuiteProvider provider) async {
    if (provider.activeInventory.isEmpty) {
      showBizSnack(
        context,
        'کالای فعالی برای ثبت گردش وجود ندارد؛ ابتدا کالا ثبت کنید.',
        error: true,
      );
      return;
    }
    final picked = await showModalBottomSheet<InventoryItem>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'ثبت گردش برای کدام کالا؟',
                style: lalezar(18, ctx.pal.textPrimary),
              ),
              const SizedBox(height: 10),
              Flexible(
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: provider.activeInventory.length,
                  itemBuilder: (ctx, i) {
                    final item = provider.activeInventory[i];
                    return ListTile(
                      title: Text(
                        item.name,
                        style: vazir(
                          14,
                          ctx.pal.textPrimary,
                          weight: FontWeight.w700,
                        ),
                      ),
                      subtitle: Text(
                        'موجودی ${FaNum.convert(amountText(item.stockQty))} ${item.unit}',
                        style: vazir(12, ctx.pal.textSecondary),
                      ),
                      trailing: HugeIcon(
                        icon: HugeIcons.strokeRoundedArrowUpDown,
                        color: BizColors.limeDeep,
                        size: 20,
                      ),
                      onTap: () => Navigator.pop(ctx, item),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (picked != null && mounted) await _adjust(picked);
  }

  List<Widget> _movementsTab(
    BusinessSuiteProvider provider,
    List<InventoryItem> low,
  ) {
    final pal = context.pal;
    final movements = provider.stockMovements
        .where((m) => _movementFilter == null || m.type == _movementFilter)
        .toList();
    final shown = movements.take(50).toList();
    return [
      SliverPadding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        sliver: SliverList.list(
          children: [
            Container(
              padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: pal.heroGradient,
                  begin: Alignment.centerRight,
                  end: Alignment.centerLeft,
                ),
                borderRadius: BorderRadius.circular(26),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'ارزش کل انبار',
                    style: vazir(12.5, Colors.white.withValues(alpha: .65)),
                  ),
                  const SizedBox(height: 2),
                  CounterText(
                    value: provider.inventoryPurchaseValue,
                    money: true,
                    style: lalezar(30, BizColors.lime),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      _glassStat(
                        'کالای فعال',
                        '${FaNum.ofInt(provider.activeInventory.length)} قلم',
                      ),
                      const SizedBox(width: 10),
                      _glassStat(
                        'موجودی کل',
                        '${FaNum.convert(amountText(provider.totalStockQty))} واحد',
                      ),
                      const SizedBox(width: 10),
                      _glassStat(
                        'کم‌موجود',
                        '${FaNum.ofInt(low.length)} کالا',
                        accent: low.isEmpty ? null : pal.warning,
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            ChipFilterRow(
              children: [
                _folderChip(
                  label: 'همه گردش‌ها',
                  icon: HugeIcons.strokeRoundedArrowLeftRight,
                  selected: _movementFilter == null,
                  onTap: () => setState(() => _movementFilter = null),
                ),
                for (final t in [
                  StockMovementType.inStock,
                  StockMovementType.outStock,
                  StockMovementType.purchase,
                  StockMovementType.sale,
                  StockMovementType.projectUse,
                ])
                  _folderChip(
                    label: t.label,
                    icon: _movementIcon(t),
                    selected: _movementFilter == t,
                    onTap: () => setState(() => _movementFilter = t),
                  ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.only(top: 18, bottom: 10),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'آخرین گردش‌ها',
                      style: lalezar(17, pal.textPrimary),
                    ),
                  ),
                  InkWell(
                    onTap: provider.activeInventory.isEmpty
                        ? null
                        : () => _valueReportSheet(provider),
                    borderRadius: BorderRadius.circular(99),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      child: Text(
                        'گزارش ارزش انبار ←',
                        style: vazir(
                          12,
                          BizColors.limeDeep,
                          weight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      if (movements.isEmpty)
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          sliver: SliverToBoxAdapter(
            child: BizEmptyState(
              icon3d: 'reports',
              title: provider.stockMovements.isEmpty
                  ? 'گردشی ثبت نشده'
                  : 'گردشی با این فیلتر نیست',
              message: provider.stockMovements.isEmpty
                  ? 'ورود، خروج، خرید، فروش و مصرف پروژه اینجا ثبت می‌شود.'
                  : 'فیلتر دیگری انتخاب کنید یا همه گردش‌ها را ببینید.',
              actionLabel: provider.stockMovements.isEmpty
                  ? null
                  : 'همه گردش‌ها',
              onAction: provider.stockMovements.isEmpty
                  ? null
                  : () => setState(() => _movementFilter = null),
            ),
          ),
        )
      else
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          sliver: SliverList.builder(
            itemCount: shown.length,
            itemBuilder: (context, i) => _listCardSegment(
              index: i,
              count: shown.length,
              child: Column(
                children: [
                  if (i > 0)
                    Divider(
                      height: 1,
                      indent: 16,
                      endIndent: 16,
                      color: pal.border,
                    ),
                  _movementRow(shown[i], provider),
                ],
              ),
            ),
          ),
        ),
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 110),
        sliver: SliverList.list(
          children: [
            const SizedBox(height: 14),
            BizCard(
              radius: 22,
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'کسر خودکار موجودی',
                          style: vazir(
                            14.5,
                            pal.textPrimary,
                            weight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'با ثبت فاکتور و مصرف مواد پروژه، از انبار کم می‌شود.',
                          style: vazir(12, pal.textSecondary),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Switch(
                    value: provider.autoStockDeduction,
                    activeThumbColor: BizColors.onLime,
                    activeTrackColor: BizColors.lime,
                    onChanged: (v) async {
                      await provider.setAutoStockDeduction(v);
                      if (mounted) {
                        showBizSnack(
                          context,
                          v
                              ? 'کسر خودکار موجودی روشن شد.'
                              : 'کسر خودکار موجودی خاموش شد؛ موجودی فقط دستی تغییر می‌کند.',
                        );
                      }
                    },
                  ),
                ],
              ),
            ),
            ..._unitsSection(provider),
          ],
        ),
      ),
    ];
  }

  /// واحدهای شمارش: پیش‌فرض، سفارشی و مدیریت همه (مطابق کانسپت).
  List<Widget> _unitsSection(BusinessSuiteProvider provider) {
    final pal = context.pal;
    final preview = <String>[
      provider.defaultUnit,
      for (final u in provider.units)
        if (u != provider.defaultUnit) u,
    ].take(11).toList();
    return [
      Padding(
        padding: const EdgeInsets.only(top: 18, bottom: 10),
        child: Row(
          children: [
            Expanded(
              child: Text('واحدهای شمارش', style: lalezar(17, pal.textPrimary)),
            ),
            InkWell(
              onTap: () => _unitsSheet(provider),
              borderRadius: BorderRadius.circular(99),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                child: Text(
                  'مدیریت همه ←',
                  style: vazir(12, BizColors.limeDeep, weight: FontWeight.w800),
                ),
              ),
            ),
          ],
        ),
      ),
      BizCard(
        radius: 22,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final unit in preview)
                  _folderChip(
                    icon: unit == provider.defaultUnit
                        ? HugeIcons.strokeRoundedTick02
                        : HugeIcons.strokeRoundedRuler,
                    label: unit == provider.defaultUnit
                        ? '$unit · پیش‌فرض'
                        : unit,
                    selected: unit == provider.defaultUnit,
                    onTap: () async {
                      await provider.setDefaultUnit(unit);
                      if (mounted) {
                        showBizSnack(
                          context,
                          'واحد پیش‌فرض «$unit» شد؛ در فرم کالا و فاکتور پیشنهاد می‌شود.',
                        );
                      }
                    },
                  ),
                InkWell(
                  onTap: () => _addUnitDialog(provider),
                  borderRadius: BorderRadius.circular(99),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: BizColors.lime.withValues(alpha: .16),
                      borderRadius: BorderRadius.circular(99),
                      border: Border.all(
                        color: BizColors.limeDeep.withValues(alpha: .55),
                      ),
                    ),
                    child: Text(
                      '+ واحد سفارشی',
                      style: vazir(
                        12.5,
                        BizColors.limeDeep,
                        weight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              'فهرست کامل واحدها (مترمربع، تن، رول، قالب و…) در «مدیریت همه» است؛ '
              'واحد پیش‌فرض در فرم کالا، ردیف فاکتور و مواد پروژه پیشنهاد می‌شود.',
              style: vazir(12, pal.textSecondary),
            ),
          ],
        ),
      ),
    ];
  }

  Future<void> _addUnitDialog(BusinessSuiteProvider provider) async {
    final name = TextEditingController();
    var makeDefault = false;
    String? error;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: Text(
            'واحد سفارشی جدید',
            style: lalezar(18, ctx.pal.textPrimary),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              BizTextField(
                controller: name,
                label: 'نام واحد *',
                hint: 'مثلاً بطری، شیشه، ساعت',
              ),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'واحد پیش‌فرض شود',
                      style: vazir(13, ctx.pal.textPrimary),
                    ),
                  ),
                  Switch(
                    value: makeDefault,
                    activeThumbColor: BizColors.onLime,
                    activeTrackColor: BizColors.lime,
                    onChanged: (v) => setLocal(() => makeDefault = v),
                  ),
                ],
              ),
              if (error != null)
                Text(
                  error!,
                  style: vazir(12.5, ctx.pal.danger, weight: FontWeight.w700),
                ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text('لغو', style: vazir(13, ctx.pal.textSecondary)),
            ),
            BizButton(
              label: 'افزودن واحد',
              onPressed: () async {
                final problem = await provider.addCustomUnit(name.text);
                if (problem != null) {
                  setLocal(() => error = problem);
                  return;
                }
                if (makeDefault) {
                  await provider.setDefaultUnit(name.text.trim());
                }
                if (ctx.mounted) Navigator.pop(ctx, true);
              },
            ),
          ],
        ),
      ),
    );
    if (ok == true && mounted) {
      showBizSnack(context, 'واحد «${name.text.trim()}» اضافه شد.');
    }
  }

  /// مدیریت همه واحدها: انتخاب پیش‌فرض، افزودن و حذف سفارشی.
  Future<void> _unitsSheet(BusinessSuiteProvider provider) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) {
          final pal = ctx.pal;
          final current = ctx.watch<BusinessSuiteProvider>();
          return Container(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(ctx).height * .9,
            ),
            decoration: BoxDecoration(
              color: pal.background,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(28),
              ),
            ),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(18, 14, 18, 22),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'مدیریت واحدهای شمارش',
                          style: lalezar(20, pal.textPrimary),
                        ),
                      ),
                      IconButton(
                        tooltip: 'بستن',
                        onPressed: () => Navigator.pop(ctx),
                        icon: HugeIcon(
                          icon: HugeIcons.strokeRoundedCancel01,
                          color: pal.textMuted,
                          size: 20,
                        ),
                      ),
                    ],
                  ),
                  Text(
                    'برای پیش‌فرض‌کردن هر واحد روی آن بزنید. واحدهای سفارشی قابل حذف‌اند.',
                    style: vazir(12.5, pal.textSecondary),
                  ),
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final unit in current.units)
                        _unitManageChip(current, unit),
                      InkWell(
                        onTap: () async {
                          await _addUnitDialog(provider);
                          setLocal(() {});
                        },
                        borderRadius: BorderRadius.circular(99),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: BizColors.lime.withValues(alpha: .16),
                            borderRadius: BorderRadius.circular(99),
                            border: Border.all(
                              color: BizColors.limeDeep.withValues(alpha: .55),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const HugeIcon(
                                icon: HugeIcons.strokeRoundedAdd01,
                                color: BizColors.limeDeep,
                                size: 15,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                'واحد سفارشی',
                                style: vazir(
                                  12.5,
                                  BizColors.limeDeep,
                                  weight: FontWeight.w800,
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
            ),
          );
        },
      ),
    );
  }

  Widget _unitManageChip(BusinessSuiteProvider provider, String unit) {
    final pal = context.pal;
    final isDefault = unit == provider.defaultUnit;
    final isCustom = provider.isCustomUnit(unit);
    return InkWell(
      onTap: () async {
        await provider.setDefaultUnit(unit);
        if (mounted) showBizSnack(context, 'واحد پیش‌فرض «$unit» شد.');
      },
      borderRadius: BorderRadius.circular(99),
      child: Container(
        padding: EdgeInsetsDirectional.fromSTEB(14, 8, isCustom ? 6 : 14, 8),
        decoration: BoxDecoration(
          color: isDefault ? BizColors.blackGlass : pal.surface,
          borderRadius: BorderRadius.circular(99),
          border: Border.all(
            color: isDefault ? BizColors.blackGlass : pal.border,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            HugeIcon(
              icon: isDefault
                  ? HugeIcons.strokeRoundedTick02
                  : HugeIcons.strokeRoundedRuler,
              size: 15,
              color: isDefault ? BizColors.lime : BizColors.limeDeep,
            ),
            const SizedBox(width: 5),
            Text(
              isDefault ? '$unit · پیش‌فرض' : unit,
              style: vazir(
                12.5,
                isDefault ? BizColors.lime : pal.textPrimary,
                weight: FontWeight.w700,
              ),
            ),
            if (isCustom) ...[
              const SizedBox(width: 4),
              InkWell(
                onTap: () async {
                  await provider.removeCustomUnit(unit);
                  if (mounted) {
                    showBizSnack(context, 'واحد سفارشی «$unit» حذف شد.');
                  }
                },
                borderRadius: BorderRadius.circular(99),
                child: Padding(
                  padding: const EdgeInsets.all(3),
                  child: HugeIcon(
                    icon: HugeIcons.strokeRoundedDelete02,
                    color: isDefault ? BizColors.lime : pal.danger,
                    size: 14,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  /// گزارش ارزش انبار: به تفکیک پوشه و کالا + خروجی CSV.
  Future<void> _valueReportSheet(BusinessSuiteProvider provider) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final pal = ctx.pal;
        final products = [...provider.activeInventory]
          ..sort((a, b) => b.purchaseValue.compareTo(a.purchaseValue));
        return Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(ctx).height * .9,
          ),
          decoration: BoxDecoration(
            color: pal.background,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'گزارش ارزش انبار',
                        style: lalezar(20, pal.textPrimary),
                      ),
                    ),
                    IconButton(
                      tooltip: 'بستن',
                      onPressed: () => Navigator.pop(ctx),
                      icon: HugeIcon(
                        icon: HugeIcons.strokeRoundedCancel01,
                        color: pal.textMuted,
                        size: 20,
                      ),
                    ),
                  ],
                ),
                Text(
                  'ارزش خرید کل: ${Fmt.money(provider.inventoryPurchaseValue)} · '
                  'ارزش فروش کل: ${Fmt.money(provider.inventorySaleValue)}',
                  style: vazir(12.5, pal.textSecondary),
                ),
                const SectionTitle('ارزش به تفکیک پوشه'),
                BizCard(
                  padding: EdgeInsets.zero,
                  radius: 22,
                  child: Column(
                    children: [
                      for (
                        var i = 0;
                        i < provider.folderValueRows.length;
                        i++
                      ) ...[
                        if (i > 0)
                          Divider(
                            height: 1,
                            indent: 16,
                            endIndent: 16,
                            color: pal.border,
                          ),
                        _valueRow(
                          provider.folderValueRows[i].folder,
                          '${FaNum.ofInt(provider.folderValueRows[i].count)} کالا · '
                          '${FaNum.convert(amountText(provider.folderValueRows[i].qty))} واحد',
                          provider.folderValueRows[i].purchase,
                        ),
                      ],
                    ],
                  ),
                ),
                const SectionTitle('ارزش هر کالا'),
                BizCard(
                  padding: EdgeInsets.zero,
                  radius: 22,
                  child: Column(
                    children: [
                      for (var i = 0; i < products.length; i++) ...[
                        if (i > 0)
                          Divider(
                            height: 1,
                            indent: 16,
                            endIndent: 16,
                            color: pal.border,
                          ),
                        _valueRow(
                          products[i].name,
                          '${FaNum.convert(amountText(products[i].stockQty))} ${products[i].unit} · '
                          '${provider.folderName(products[i].folderId)}',
                          products[i].purchaseValue,
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                BizButton(
                  label: 'خروجی CSV گزارش ارزش',
                  icon: HugeIcons.strokeRoundedDownload04,
                  expand: true,
                  onPressed: () => shareTextFile(
                    'inventory-value-report.csv',
                    provider.csvInventoryValueReport(),
                    subject: 'گزارش ارزش انبار',
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _valueRow(String title, String subtitle, num value) {
    final pal = context.pal;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: vazir(13.5, pal.textPrimary, weight: FontWeight.w800),
                ),
                Text(subtitle, style: vazir(11.5, pal.textSecondary)),
              ],
            ),
          ),
          Text(
            Fmt.money(value),
            style: vazir(13, BizColors.limeDeep, weight: FontWeight.w900),
          ),
        ],
      ),
    );
  }

  Widget _glassStat(String label, String value, {Color? accent}) {
    return Expanded(
      child: FrostedBox(
        radius: 16,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: vazir(11, Colors.white.withValues(alpha: .6))),
            const SizedBox(height: 2),
            Text(
              value,
              style: vazir(
                14.5,
                accent ?? Colors.white,
                weight: FontWeight.w900,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _movementRow(StockMovement movement, BusinessSuiteProvider provider) {
    final pal = context.pal;
    final isOut = movement.type.isOut;
    final item = provider.inventoryById(movement.itemId);
    final unit = movement.unit.isNotEmpty ? movement.unit : (item?.unit ?? '');
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: isOut ? pal.dangerSoft : pal.successSoft,
              borderRadius: BorderRadius.circular(13),
            ),
            child: Center(
              child: HugeIcon(
                icon: _movementIcon(movement.type),
                color: isOut ? pal.danger : BizColors.limeDeep,
                size: 19,
              ),
            ),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  movement.itemName,
                  style: vazir(13.5, pal.textPrimary, weight: FontWeight.w800),
                ),
                Text(
                  [
                    movement.type.label,
                    if (movement.reference.isNotEmpty)
                      movement.reference
                    else if (movement.note.isNotEmpty)
                      movement.note,
                    '${JalaliDate.fromDateTime(movement.createdAt).short}، ${Fmt.clock(movement.createdAt)}',
                  ].join(' · '),
                  style: vazir(11.5, pal.textSecondary),
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '${isOut ? '−' : '+'}${FaNum.convert(amountText(movement.qty))} $unit',
                style: vazir(
                  13.5,
                  isOut ? pal.danger : BizColors.limeDeep,
                  weight: FontWeight.w900,
                ),
              ),
              Text(
                'مانده: ${FaNum.convert(amountText(movement.balanceAfter ?? item?.stockQty ?? 0))}',
                style: vazir(11, pal.textMuted),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
