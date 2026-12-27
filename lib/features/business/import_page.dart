import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../app/theme/app_palette.dart';
import '../../core/utils/fa_num.dart';
import 'business_models.dart';
import 'business_provider.dart';
import 'excel_import.dart';
import 'image_picker_helper.dart';
import 'invoice_pdf.dart' show shareTextFile;
import 'widgets.dart';

/// ایمپورت اکسل چهارمرحله‌ای مرحلهٔ ۸: فایل، تطبیق، بررسی، نتیجه.
/// هیچ داده‌ای تا تأیید نهایی کاربر ذخیره نمی‌شود.
class ExcelImportPage extends StatefulWidget {
  const ExcelImportPage({super.key});

  @override
  State<ExcelImportPage> createState() => _ExcelImportPageState();
}

class _ExcelImportPageState extends State<ExcelImportPage> {
  ImportKind _kind = ImportKind.products;
  int _step = 0;
  ImportTable? _table;
  Map<String, int> _mapping = {};
  bool _updateDuplicates = false;
  bool _busy = false;
  String? _error;
  (int, int, int)? _result;

  static const _steps = ['فایل', 'تطبیق', 'بررسی', 'نتیجه'];

  List<ImportField> get _fields => importFieldsFor(_kind);

  void _setKind(ImportKind kind) {
    setState(() {
      _kind = kind;
      _step = 0;
      _table = null;
      _mapping = {};
      _result = null;
      _error = null;
    });
  }

  void _acceptTable(ImportTable table) {
    setState(() {
      _table = table;
      _mapping = autoMapColumns(_kind, table.headers);
      _error = null;
      _result = null;
      _step = 1;
    });
  }

  Future<void> _pickFile() async {
    final picked = await pickSpreadsheetFile();
    if (picked == null || !mounted) return;
    try {
      _acceptTable(parseImportFile(picked.$1, Uint8List.fromList(picked.$2)));
    } on ImportException catch (e) {
      setState(() => _error = e.message);
    }
  }

  Future<void> _pasteCsv() async {
    final controller = TextEditingController();
    final text = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('چسباندن CSV', style: lalezar(18, ctx.pal.textPrimary)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'سطر اول سرستون باشد؛ ستون‌ها با کاما جدا شوند.',
              style: vazir(12.5, ctx.pal.textSecondary),
            ),
            const SizedBox(height: 10),
            BizTextField(controller: controller, label: 'متن CSV', maxLines: 7),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text('لغو', style: vazir(13, ctx.pal.textSecondary)),
          ),
          BizButton(
            label: 'ادامه',
            onPressed: () => Navigator.pop(ctx, controller.text),
          ),
        ],
      ),
    );
    if (text == null || text.trim().isEmpty || !mounted) return;
    try {
      _acceptTable(tableFromRows('چسبانده‌شده.csv', parseCsv(text)));
    } on ImportException catch (e) {
      setState(() => _error = e.message);
    }
  }

  Future<void> _downloadTemplate({required bool xlsx}) async {
    final name = _kind == ImportKind.products
        ? 'قالب-ایمپورت-کالا'
        : 'قالب-ایمپورت-مشتری';
    if (xlsx) {
      await Share.shareXFiles([
        XFile.fromData(
          templateXlsx(_kind),
          name: '$name.xlsx',
          mimeType:
              'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
        ),
      ], subject: name);
    } else {
      await shareTextFile('$name.csv', templateCsv(_kind), subject: name);
    }
  }

  /// ردیف‌های معتبر و تکراری نسبت به دادهٔ فعلی و داخل خود فایل.
  ({List<List<String>> valid, int duplicates, int invalid}) _review(
    BusinessSuiteProvider provider,
  ) {
    final table = _table!;
    final existingKeys = _kind == ImportKind.products
        ? provider.inventory
              .map((e) => productDuplicateKey(e.name, e.displayBarcode))
              .toSet()
        : provider.customers
              .map((c) => customerDuplicateKey(c.name, c.phone, c.nationalId))
              .toSet();
    final seen = <String>{};
    final valid = <List<String>>[];
    var duplicates = 0;
    var invalid = 0;
    for (final row in table.rows) {
      final name = cellValue(row, _mapping, 'name');
      if (name.isEmpty) {
        invalid++;
        continue;
      }
      final key = _kind == ImportKind.products
          ? productDuplicateKey(name, cellValue(row, _mapping, 'barcode'))
          : customerDuplicateKey(
              name,
              cellValue(row, _mapping, 'phone'),
              cellValue(row, _mapping, 'nationalId'),
            );
      if (existingKeys.contains(key) || seen.contains(key)) duplicates++;
      seen.add(key);
      valid.add(row);
    }
    return (valid: valid, duplicates: duplicates, invalid: invalid);
  }

  Future<void> _confirm() async {
    final provider = context.read<BusinessSuiteProvider>();
    final review = _review(provider);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final (int, int, int) result;
      if (_kind == ImportKind.products) {
        final items = <(InventoryItem, String)>[
          for (final row in review.valid)
            (
              InventoryItem(
                id: BusinessSuiteProvider.newId(),
                name: cellValue(row, _mapping, 'name'),
                barcode: cellValue(row, _mapping, 'barcode'),
                description: cellValue(row, _mapping, 'description'),
                unit: cellValue(row, _mapping, 'unit').isEmpty
                    ? provider.defaultUnit
                    : cellValue(row, _mapping, 'unit'),
                stockQty: parseImportNumber(
                  cellValue(row, _mapping, 'stockQty'),
                ).toDouble(),
                minStock: parseImportNumber(
                  cellValue(row, _mapping, 'minStock'),
                ).toDouble(),
                purchasePrice: parseImportNumber(
                  cellValue(row, _mapping, 'purchasePrice'),
                ),
                salePrice: parseImportNumber(
                  cellValue(row, _mapping, 'salePrice'),
                ),
              ),
              cellValue(row, _mapping, 'folder'),
            ),
        ];
        result = await provider.importProducts(
          items,
          updateDuplicates: _updateDuplicates,
        );
      } else {
        final items = <BizCustomer>[
          for (final row in review.valid)
            BizCustomer(
              id: BusinessSuiteProvider.newId(),
              name: cellValue(row, _mapping, 'name'),
              phone: FaNum.toLatin(cellValue(row, _mapping, 'phone')),
              phone2: FaNum.toLatin(cellValue(row, _mapping, 'phone2')),
              nationalId: FaNum.toLatin(cellValue(row, _mapping, 'nationalId')),
              city: cellValue(row, _mapping, 'city'),
              address: cellValue(row, _mapping, 'address'),
              email: cellValue(row, _mapping, 'email'),
              postalCode: FaNum.toLatin(cellValue(row, _mapping, 'postalCode')),
              notes: cellValue(row, _mapping, 'notes'),
            ),
        ];
        result = await provider.importCustomers(
          items,
          updateDuplicates: _updateDuplicates,
        );
      }
      if (mounted) {
        setState(() {
          _result = result;
          _step = 3;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'ایمپورت انجام نشد؛ دوباره تلاش کنید.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  bool get _mappingValid => _fields
      .where((f) => f.required)
      .every((f) => (_mapping[f.key] ?? -1) >= 0);

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final provider = context.watch<BusinessSuiteProvider>();
    return BizScaffold(
      title: 'ایمپورت از اکسل',
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
        children: [
          BizHero(
            title: 'ایمپورت ${_kind.label} از اکسل',
            subtitle:
                'فایل xlsx یا CSV، حداکثر ${FaNum.ofInt(maxImportRows)} ردیف؛ ذخیره فقط با تأیید شما',
            trailing: const Biz3dIcon('reports', size: 82),
          ),
          const SizedBox(height: 14),
          _stepBar(pal),
          const SizedBox(height: 14),
          if (_error != null) ...[
            BizErrorRetry(
              message: _error!,
              onRetry: () => setState(() => _error = null),
            ),
            const SizedBox(height: 12),
          ],
          if (_busy)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 18),
              child: Center(
                child: CircularProgressIndicator(color: BizColors.limeDeep),
              ),
            ),
          switch (_step) {
            0 => _fileStep(pal),
            1 => _mappingStep(pal),
            2 => _reviewStep(pal, provider),
            _ => _resultStep(pal),
          },
        ],
      ),
    );
  }

  Widget _stepBar(dynamic pal) {
    return GlassPanel(
      radius: 18,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      child: Row(
        children: [
          for (var i = 0; i < _steps.length; i++) ...[
            if (i > 0)
              Expanded(
                child: Container(
                  height: 2,
                  color: i <= _step ? BizColors.limeDeep : pal.border,
                ),
              ),
            Column(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: i <= _step ? BizColors.blackGlass : pal.surface,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: i <= _step ? BizColors.lime : pal.border,
                    ),
                  ),
                  alignment: Alignment.center,
                  child: i < _step
                      ? const HugeIcon(
                          icon: HugeIcons.strokeRoundedCheckmarkCircle02,
                          color: BizColors.lime,
                          size: 18,
                        )
                      : Text(
                          FaNum.ofInt(i + 1),
                          style: vazir(
                            13,
                            i <= _step ? BizColors.lime : pal.textSecondary,
                            weight: FontWeight.w800,
                          ),
                        ),
                ),
                const SizedBox(height: 4),
                Text(
                  _steps[i],
                  style: vazir(
                    11.5,
                    i == _step ? pal.textPrimary : pal.textSecondary,
                    weight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _fileStep(dynamic pal) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionTitle('چه چیزی وارد می‌کنی؟'),
        Row(
          children: [
            Expanded(
              child: BizCard(
                glass: _kind == ImportKind.products,
                onTap: () => _setKind(ImportKind.products),
                child: Column(
                  children: [
                    const Biz3dIcon('reports', size: 56),
                    Text(
                      'کالا',
                      style: vazir(
                        15,
                        pal.textPrimary,
                        weight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      'نام، قیمت، بارکد، واحد و پوشه',
                      style: vazir(11.5, pal.textSecondary),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: BizCard(
                glass: _kind == ImportKind.customers,
                onTap: () => _setKind(ImportKind.customers),
                child: Column(
                  children: [
                    const Biz3dIcon('personnel', size: 56),
                    Text(
                      'مشتری',
                      style: vazir(
                        15,
                        pal.textPrimary,
                        weight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      'نام، تماس، کد ملی و آدرس',
                      style: vazir(11.5, pal.textSecondary),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SectionTitle('فایل'),
        BizCard(
          glass: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const HugeIcon(
                icon: HugeIcons.strokeRoundedUpload04,
                color: BizColors.limeDeep,
                size: 34,
              ),
              const SizedBox(height: 8),
              Text(
                'فایل xlsx یا CSV را انتخاب کن؛ سطر اول سرستون باشد و ترتیب ستون‌ها مهم نیست، خودمان تطبیق می‌دهیم.',
                style: vazir(12.5, pal.textSecondary),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 14),
              if (imagePickSupported)
                BizButton(
                  label: 'انتخاب فایل اکسل یا CSV',
                  icon: HugeIcons.strokeRoundedFileImport,
                  expand: true,
                  onPressed: _busy ? null : _pickFile,
                )
              else
                Text(
                  'انتخاب فایل در این دستگاه در دسترس نیست؛ متن CSV را بچسبانید.',
                  style: vazir(12.5, pal.warning),
                  textAlign: TextAlign.center,
                ),
              const SizedBox(height: 10),
              BizButton(
                label: 'چسباندن متن CSV',
                icon: HugeIcons.strokeRoundedText,
                dark: true,
                expand: true,
                onPressed: _busy ? null : _pasteCsv,
              ),
            ],
          ),
        ),
        const SectionTitle('قالب نمونه'),
        BizCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'قالب خالی را دانلود کن، پر کن و همان را اینجا بده تا بهتر بخوانیم.',
                style: vazir(12.5, pal.textSecondary),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  BizButton(
                    label: 'قالب اکسل ${_kind.label}',
                    icon: HugeIcons.strokeRoundedDownload04,
                    onPressed: () => _downloadTemplate(xlsx: true),
                  ),
                  BizButton(
                    label: 'قالب CSV ${_kind.label}',
                    icon: HugeIcons.strokeRoundedDownload04,
                    dark: true,
                    onPressed: () => _downloadTemplate(xlsx: false),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _mappingStep(dynamic pal) {
    final table = _table!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        BizCard(
          glass: true,
          child: Row(
            children: [
              const HugeIcon(
                icon: HugeIcons.strokeRoundedFile01,
                color: BizColors.limeDeep,
                size: 26,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      table.fileName,
                      style: vazir(
                        13.5,
                        pal.textPrimary,
                        weight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      '${FaNum.ofInt(table.rows.length)} ردیف و ${FaNum.ofInt(table.headers.length)} ستون خوانده شد',
                      style: vazir(12, pal.textSecondary),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SectionTitle('تطبیق ستون‌ها'),
        Text(
          'ستون‌های فایل به‌صورت خودکار تطبیق داده شدند؛ هر کدام را می‌توانی تغییر دهی.',
          style: vazir(12.5, pal.textSecondary),
        ),
        const SizedBox(height: 12),
        for (final field in _fields)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: BizCard(
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      field.required ? '${field.label} *' : field.label,
                      style: vazir(
                        13.5,
                        pal.textPrimary,
                        weight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const HugeIcon(
                    icon: HugeIcons.strokeRoundedArrowLeft01,
                    size: 18,
                    color: BizColors.limeDeep,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: DropdownButtonFormField<int>(
                      initialValue: _mapping[field.key] ?? -1,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        isDense: true,
                        border: OutlineInputBorder(),
                      ),
                      items: [
                        const DropdownMenuItem(
                          value: -1,
                          child: Text('— وارد نشود —'),
                        ),
                        for (var i = 0; i < table.headers.length; i++)
                          DropdownMenuItem(
                            value: i,
                            child: Text(
                              table.headers[i].isEmpty
                                  ? 'ستون ${FaNum.ofInt(i + 1)}'
                                  : table.headers[i],
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                      ],
                      onChanged: (v) =>
                          setState(() => _mapping[field.key] = v ?? -1),
                    ),
                  ),
                ],
              ),
            ),
          ),
        if (!_mappingValid)
          Text(
            'ستون نام باید مشخص شود تا ادامه دهیم.',
            style: vazir(12.5, pal.danger, weight: FontWeight.w700),
          ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: BizButton(
                label: 'بازگشت',
                dark: true,
                expand: true,
                onPressed: () => setState(() => _step = 0),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              flex: 2,
              child: BizButton(
                label: 'بررسی ردیف‌ها',
                icon: HugeIcons.strokeRoundedArrowLeft01,
                expand: true,
                onPressed: _mappingValid
                    ? () => setState(() => _step = 2)
                    : null,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _reviewStep(dynamic pal, BusinessSuiteProvider provider) {
    final review = _review(provider);
    final preview = review.valid.take(5).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: _statBox(
                pal,
                'ردیف معتبر',
                review.valid.length,
                HugeIcons.strokeRoundedCheckmarkCircle02,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _statBox(
                pal,
                'تکراری',
                review.duplicates,
                HugeIcons.strokeRoundedCopy01,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _statBox(
                pal,
                'بدون نام',
                review.invalid,
                HugeIcons.strokeRoundedAlert02,
              ),
            ),
          ],
        ),
        if (review.duplicates > 0) ...[
          const SectionTitle('ردیف‌های تکراری چه شوند؟'),
          BizCard(
            glass: true,
            child: Column(
              children: [
                RadioListTile<bool>(
                  value: false,
                  groupValue: _updateDuplicates,
                  activeColor: BizColors.limeDeep,
                  title: Text(
                    'رد شوند و دادهٔ فعلی دست نخورد',
                    style: vazir(13.5, pal.textPrimary),
                  ),
                  onChanged: (v) => setState(() => _updateDuplicates = v!),
                ),
                RadioListTile<bool>(
                  value: true,
                  groupValue: _updateDuplicates,
                  activeColor: BizColors.limeDeep,
                  title: Text(
                    'با مقادیر فایل به‌روزرسانی شوند',
                    style: vazir(13.5, pal.textPrimary),
                  ),
                  onChanged: (v) => setState(() => _updateDuplicates = v!),
                ),
              ],
            ),
          ),
        ],
        const SectionTitle('پیش‌نمایش'),
        if (preview.isEmpty)
          const SizedBox(
            height: 330,
            child: BizEmptyState(
              icon3d: 'reports',
              title: 'ردیف معتبری نیست',
              message: 'ستون نام را در مرحلهٔ تطبیق بررسی کنید.',
            ),
          )
        else
          for (final row in preview)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: BizCard(
                child: Row(
                  children: [
                    HugeIcon(
                      icon: _kind == ImportKind.products
                          ? HugeIcons.strokeRoundedPackage
                          : HugeIcons.strokeRoundedUser,
                      color: BizColors.limeDeep,
                      size: 22,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        cellValue(row, _mapping, 'name'),
                        style: vazir(
                          13.5,
                          pal.textPrimary,
                          weight: FontWeight.w700,
                        ),
                      ),
                    ),
                    Text(
                      _kind == ImportKind.products
                          ? cellValue(row, _mapping, 'barcode')
                          : FaNum.convert(cellValue(row, _mapping, 'phone')),
                      style: vazir(12, pal.textSecondary),
                    ),
                  ],
                ),
              ),
            ),
        const SizedBox(height: 8),
        Text(
          'تا دکمهٔ تأیید را نزنی هیچ داده‌ای ذخیره نمی‌شود.',
          style: vazir(12.5, pal.warning, weight: FontWeight.w700),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: BizButton(
                label: 'بازگشت',
                dark: true,
                expand: true,
                onPressed: _busy ? null : () => setState(() => _step = 1),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              flex: 2,
              child: BizButton(
                label: 'تأیید و ایمپورت',
                icon: HugeIcons.strokeRoundedCheckmarkCircle02,
                expand: true,
                onPressed: _busy || review.valid.isEmpty ? null : _confirm,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _statBox(
    dynamic pal,
    String label,
    int value,
    List<List<dynamic>> icon,
  ) {
    return GlassPanel(
      dark: true,
      radius: 18,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 14),
      child: Column(
        children: [
          HugeIcon(icon: icon, color: BizColors.lime, size: 22),
          const SizedBox(height: 6),
          Text(FaNum.ofInt(value), style: lalezar(20, Colors.white)),
          Text(label, style: vazir(11.5, Colors.white70)),
        ],
      ),
    );
  }

  Widget _resultStep(dynamic pal) {
    final r = _result ?? (0, 0, 0);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        BizCard(
          glass: true,
          child: Column(
            children: [
              const Biz3dIcon('reports', size: 76),
              Text('ایمپورت تمام شد', style: lalezar(20, pal.textPrimary)),
              const SizedBox(height: 8),
              Text(
                '${FaNum.ofInt(r.$1)} ${_kind.label} افزوده، '
                '${FaNum.ofInt(r.$2)} به‌روزرسانی و '
                '${FaNum.ofInt(r.$3)} ردیف تکراری رد شد.',
                style: vazir(13, pal.textSecondary),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        BizButton(
          label: _kind == ImportKind.products ? 'دیدن کالاها' : 'دیدن مشتری‌ها',
          icon: HugeIcons.strokeRoundedArrowLeft01,
          expand: true,
          onPressed: () => context.go(
            _kind == ImportKind.products ? '/inventory' : '/business-customers',
          ),
        ),
        const SizedBox(height: 10),
        BizButton(
          label: 'ایمپورت فایل دیگر',
          dark: true,
          expand: true,
          onPressed: () => _setKind(_kind),
        ),
      ],
    );
  }
}
