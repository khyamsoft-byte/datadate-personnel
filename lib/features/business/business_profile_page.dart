import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:provider/provider.dart';

import '../../app/theme/app_palette.dart';
import 'business_models.dart';
import 'business_provider.dart';
import 'image_picker_helper.dart';
import 'invoice_letterhead.dart';
import 'widgets.dart';

/// تنظیمات پروفایل کسب‌وکار: اطلاعات، لوگو، مهر، امضا و سربرگ پیش‌فرض.
class BusinessProfilePage extends StatefulWidget {
  const BusinessProfilePage({super.key});

  @override
  State<BusinessProfilePage> createState() => _BusinessProfilePageState();
}

class _BusinessProfilePageState extends State<BusinessProfilePage> {
  late final TextEditingController _name;
  late final TextEditingController _address;
  late final TextEditingController _phone;
  late final TextEditingController _economic;
  late final TextEditingController _national;
  late final TextEditingController _bank;
  late final TextEditingController _iban;
  String? _logo, _stamp, _signature;
  LetterheadTemplate _letterhead = LetterheadTemplate.minimal;
  bool _init = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_init) return;
    _init = true;
    final p = context.read<BusinessSuiteProvider>().profile;
    _name = TextEditingController(text: p.name);
    _address = TextEditingController(text: p.address);
    _phone = TextEditingController(text: p.phone);
    _economic = TextEditingController(text: p.economicCode);
    _national = TextEditingController(text: p.nationalId);
    _bank = TextEditingController(text: p.bankName);
    _iban = TextEditingController(text: p.iban);
    _logo = p.logoDataUrl;
    _stamp = p.stampDataUrl;
    _signature = p.signatureDataUrl;
    _letterhead = p.defaultLetterhead;
  }

  @override
  void dispose() {
    for (final c in [
      _name,
      _address,
      _phone,
      _economic,
      _national,
      _bank,
      _iban,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  BusinessProfile _draft() => BusinessProfile(
    name: _name.text.trim(),
    address: _address.text.trim(),
    phone: _phone.text.trim(),
    economicCode: _economic.text.trim(),
    nationalId: _national.text.trim(),
    bankName: _bank.text.trim(),
    iban: _iban.text.trim(),
    logoDataUrl: _logo,
    stampDataUrl: _stamp,
    signatureDataUrl: _signature,
    defaultLetterhead: _letterhead,
  );

  Future<void> _pick(void Function(String?) set) async {
    if (!imagePickSupported) {
      showBizSnack(
        context,
        'انتخاب فایل در این پلتفرم در دسترس نیست؛ لینک تصویر یا متن base64 را وارد کنید.',
        error: true,
      );
      return;
    }
    final data = await pickImageDataUrl();
    if (data != null && mounted) setState(() => set(data));
  }

  Future<void> _paste(void Function(String?) set, String title) async {
    final controller = TextEditingController();
    final value = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title, style: lalezar(18, ctx.pal.textPrimary)),
        content: BizTextField(
          controller: controller,
          label: 'لینک تصویر یا base64',
          hint: 'https://… یا data:image/png;base64,…',
          maxLines: 3,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text('لغو', style: vazir(13, ctx.pal.textSecondary)),
          ),
          BizButton(
            label: 'ثبت',
            onPressed: () => Navigator.pop(ctx, controller.text),
          ),
        ],
      ),
    );
    if (value != null && value.trim().isNotEmpty && mounted) {
      setState(() => set(value.trim()));
    }
  }

  Widget _imageSlot({
    required String title,
    required String? value,
    required void Function(String?) set,
  }) {
    final pal = context.pal;
    final image = bizImageProvider(value);
    return Expanded(
      child: BizCard(
        padding: const EdgeInsets.all(12),
        child: Column(
          children: [
            Container(
              height: 72,
              width: double.infinity,
              decoration: BoxDecoration(
                color: pal.background,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: pal.border),
              ),
              alignment: Alignment.center,
              child: image == null
                  ? HugeIcon(
                      icon: HugeIcons.strokeRoundedImage01,
                      color: pal.textMuted,
                      size: 28,
                    )
                  : Image(image: image, height: 66, fit: BoxFit.contain),
            ),
            const SizedBox(height: 8),
            Text(
              title,
              style: vazir(13, pal.textPrimary, weight: FontWeight.w800),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              alignment: WrapAlignment.center,
              children: [
                BizChip(
                  label: 'بارگذاری',
                  color: BizColors.limeDeep,
                  onTap: () => _pick(set),
                ),
                BizChip(
                  label: 'لینک/base64',
                  color: pal.textSecondary,
                  onTap: () => _paste(set, title),
                ),
                if (value != null)
                  BizChip(
                    label: 'حذف',
                    color: pal.danger,
                    onTap: () => setState(() => set(null)),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final previewInvoice = Invoice(
      id: 'preview',
      number: context.read<BusinessSuiteProvider>().nextInvoiceNumber(),
      customerName: 'مشتری نمونه',
      customerId: 'preview',
      items: const [
        InvoiceItem(id: 'i1', name: 'خدمت نمونه', qty: 1, unitPrice: 500000),
      ],
      letterhead: _letterhead,
    );
    return BizScaffold(
      title: 'پروفایل کسب‌وکار',
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          const BizHero(
            title: 'هویت فاکتور شما',
            subtitle: 'لوگو، مهر و امضا روی همه سربرگ‌ها و PDFها اعمال می‌شود.',
          ),
          const SectionTitle('اطلاعات کسب‌وکار'),
          BizTextField(
            controller: _name,
            label: 'نام کسب‌وکار',
            onChanged: (_) => setState(() {}),
          ),
          BizTextField(
            controller: _address,
            label: 'نشانی',
            maxLines: 2,
            onChanged: (_) => setState(() {}),
          ),
          Row(
            children: [
              Expanded(
                child: BizTextField(
                  controller: _phone,
                  label: 'تلفن',
                  keyboardType: TextInputType.phone,
                  onChanged: (_) => setState(() {}),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: BizTextField(
                  controller: _economic,
                  label: 'کد اقتصادی',
                  keyboardType: TextInputType.number,
                  onChanged: (_) => setState(() {}),
                ),
              ),
            ],
          ),
          BizTextField(
            controller: _national,
            label: 'شناسه/کد ملی',
            keyboardType: TextInputType.number,
            onChanged: (_) => setState(() {}),
          ),
          Row(
            children: [
              Expanded(
                child: BizTextField(
                  controller: _bank,
                  label: 'نام بانک',
                  onChanged: (_) => setState(() {}),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: BizTextField(
                  controller: _iban,
                  label: 'شماره شبا (IBAN)',
                  onChanged: (_) => setState(() {}),
                ),
              ),
            ],
          ),
          const SectionTitle('لوگو، مهر و امضا'),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _imageSlot(title: 'لوگو', value: _logo, set: (v) => _logo = v),
              const SizedBox(width: 10),
              _imageSlot(title: 'مهر', value: _stamp, set: (v) => _stamp = v),
              const SizedBox(width: 10),
              _imageSlot(
                title: 'امضا',
                value: _signature,
                set: (v) => _signature = v,
              ),
            ],
          ),
          if (!imagePickSupported)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                'در این پلتفرم انتخاب فایل مستقیم ممکن نیست؛ از گزینه «لینک/base64» استفاده کنید. در نسخه وب، بارگذاری فایل فعال است.',
                style: vazir(12, pal.textMuted),
              ),
            ),
          const SectionTitle('سربرگ پیش‌فرض فاکتور'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final t in LetterheadTemplate.values)
                BizChip(
                  label: t.label,
                  color: BizColors.limeDeep,
                  selected: _letterhead == t,
                  onTap: () => setState(() => _letterhead = t),
                ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(top: 8, bottom: 12),
            child: Text(
              _letterhead.description,
              style: vazir(12.5, pal.textSecondary),
            ),
          ),
          InvoicePreview(invoice: previewInvoice, profile: _draft()),
          const SizedBox(height: 20),
          BizButton(
            label: 'ذخیره پروفایل',
            icon: HugeIcons.strokeRoundedTick02,
            expand: true,
            onPressed: () async {
              await context.read<BusinessSuiteProvider>().updateProfile(
                _draft(),
              );
              if (context.mounted) {
                showBizSnack(context, 'پروفایل کسب‌وکار ذخیره شد.');
              }
            },
          ),
        ],
      ),
    );
  }
}
