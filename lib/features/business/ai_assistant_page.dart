import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:provider/provider.dart';

import '../../app/theme/app_palette.dart';
import '../../core/utils/fa_num.dart';
import '../../core/widgets/thinking_orb.dart';
import '../../core/utils/formatters.dart';
import '../../data/local/app_database.dart';
import 'ai_service.dart';
import 'ai_settings_card.dart';
import 'business_models.dart';
import 'business_provider.dart';
import 'invoice_form_page.dart';
import 'widgets.dart';

class _ChatMessage {
  const _ChatMessage(this.text, {required this.fromUser, this.source});
  final String text;
  final bool fromUser;
  final String? source;
}

/// دستیار هوش مصنوعی: وابسته به پلن و کلید فعال‌سازی؛ کلید API فقط در
/// حافظه امن دستگاه می‌ماند. ساخت فاکتور از متن با تجزیه فارسی یا JSON مدل.
class AiAssistantPage extends StatefulWidget {
  const AiAssistantPage({super.key});

  @override
  State<AiAssistantPage> createState() => _AiAssistantPageState();
}

class _AiAssistantPageState extends State<AiAssistantPage> {
  final _input = TextEditingController();
  final List<_ChatMessage> _messages = [];
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  String _contextSummary(BusinessSuiteProvider provider, AppDatabase db) {
    final staff = db.employees
        .where((e) => e.isActive)
        .map((e) {
          final entries = provider.attendance
              .where((a) => a.employeeId == e.id)
              .toList();
          final late = entries.fold<int>(0, (sum, a) => sum + a.lateMinutes);
          final overtime = entries.fold<int>(
            0,
            (sum, a) => sum + a.overtimeMinutes,
          );
          return '${e.fullName}: فروش پرداخت‌شده ${provider.paidSalesForStaff(e.id).round()} تومان، '
              'حضور ${entries.length}، تأخیر $late دقیقه، اضافه‌کاری $overtime دقیقه';
        })
        .join('\n');
    final recent = provider.invoices
        .take(5)
        .map(
          (i) =>
              'فاکتور ${i.number} برای ${i.customerName}: ${i.grandTotal.round()} تومان (${i.effectiveStatus.label})',
        );
    return 'کسب‌وکار: ${provider.profile.name.isEmpty ? 'ثبت نشده' : provider.profile.name}\n'
        'پرسنل فعال:\n${staff.isEmpty ? 'ندارد' : staff}\n'
        'فروش کل: ${provider.totalSales.round()} تومان، دریافت‌شده: ${provider.totalCollected.round()}، مانده طلب: ${provider.totalReceivable.round()}\n'
        'تعداد فاکتور: ${provider.invoices.length}، حضور امروز: ${provider.todayEntries.length}، درخواست در انتظار: ${provider.pendingRequests.length}\n'
        'فاکتورهای اخیر:\n${recent.isEmpty ? 'ندارد' : recent.join('\n')}';
  }

  /// پاسخ محلی از دادهٔ واقعی، بدون هیچ فراخوانی شبکه‌ای.
  String _localAnswer(
    String question,
    BusinessSuiteProvider provider,
    AppDatabase db,
  ) {
    final q = question.trim();
    final staff = db.employees.where((e) => e.isActive).toList();
    if (q.contains('پرسنل') ||
        q.contains('کارمند') ||
        q.contains('عملکرد') ||
        q.contains('بهترین')) {
      if (staff.isEmpty) {
        return 'هنوز پرسنلی ثبت نشده است؛ از بخش پرسنل اولین نفر را اضافه کنید تا تحلیل عملکرد ساخته شود.';
      }
      final ranked = [...staff]
        ..sort(
          (a, b) => provider
              .paidSalesForStaff(b.id)
              .compareTo(provider.paidSalesForStaff(a.id)),
        );
      final lines = ranked.map((e) {
        final entries = provider.attendance
            .where((a) => a.employeeId == e.id)
            .toList();
        final late = entries.fold<int>(0, (sum, a) => sum + a.lateMinutes);
        final overtime = entries.fold<int>(
          0,
          (sum, a) => sum + a.overtimeMinutes,
        );
        return '• ${e.fullName}: فروش پرداخت‌شده ${Fmt.money(provider.paidSalesForStaff(e.id))}، '
            '${FaNum.ofInt(entries.length)} حضور، تأخیر ${FaNum.ofInt(late)} دقیقه، اضافه‌کاری ${FaNum.ofInt(overtime)} دقیقه';
      });
      return 'تحلیل پرسنل از دادهٔ ثبت‌شده:\n${lines.join('\n')}';
    }
    if (q.contains('طلب') || q.contains('مانده') || q.contains('بدهی')) {
      final overdue = provider.invoices.where((i) => i.isOverdue).toList();
      return 'ماندهٔ طلب شما ${Fmt.money(provider.totalReceivable)} است؛ '
          '${FaNum.ofInt(overdue.length)} فاکتور سررسیدگذشته دارید'
          '${overdue.isEmpty ? '.' : ' (جمع ماندهٔ آن‌ها ${Fmt.money(overdue.fold<num>(0, (sum, i) => sum + i.remaining))}).'}';
    }
    if (q.contains('حضور') || q.contains('تأخیر') || q.contains('اضافه')) {
      final month = provider.attendance
          .where(
            (e) => e.checkIn.isAfter(
              DateTime.now().subtract(const Duration(days: 30)),
            ),
          )
          .toList();
      return 'در ۳۰ روز اخیر ${FaNum.ofInt(month.length)} حضور ثبت شده؛ '
          'جمع تأخیر ${FaNum.ofInt(month.fold<int>(0, (sum, e) => sum + e.lateMinutes))} دقیقه و '
          'اضافه‌کاری ${FaNum.ofInt(month.fold<int>(0, (sum, e) => sum + e.overtimeMinutes))} دقیقه است. '
          'امروز ${FaNum.ofInt(provider.todayEntries.where((e) => e.isOpen).length)} نفر حاضرند.';
    }
    if (q.contains('چک')) {
      final upcoming = provider.checks
          .where((c) => c.dueAt.isAfter(DateTime.now()))
          .toList();
      return 'چک‌های پیش رو: ${FaNum.ofInt(upcoming.length)} چک با جمع '
          '${Fmt.money(upcoming.fold<num>(0, (sum, c) => sum + c.amount))}. جزئیات در بخش چک‌هاست.';
    }
    return 'خلاصهٔ کسب‌وکار از دادهٔ ثبت‌شده:\n'
        '• فروش کل: ${Fmt.money(provider.totalSales)} در ${FaNum.ofInt(provider.invoices.length)} فاکتور\n'
        '• دریافت‌شده: ${Fmt.money(provider.totalCollected)}\n'
        '• ماندهٔ طلب: ${Fmt.money(provider.totalReceivable)}\n'
        '• پرسنل فعال: ${FaNum.ofInt(staff.length)} نفر، حضور امروز: ${FaNum.ofInt(provider.todayEntries.length)}\n'
        'برای پاسخ تحلیلی‌تر، هوش مصنوعی را از تنظیمات با کلید خودتان روشن کنید.';
  }

  Future<void> _send() async {
    final text = _input.text.trim();
    if (text.isEmpty || _busy) return;
    final provider = context.read<BusinessSuiteProvider>();
    final db = context.read<AppDatabase>();
    final canCallModel =
        provider.aiSettings.enabled && provider.hasApiKey && provider.aiAllowed;
    if (canCallModel &&
        provider.aiSettings.includeBusinessData &&
        provider.aiSettings.confirmBeforeSendingBusinessData) {
      final approved = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(
            'ارسال خلاصهٔ کسب‌وکار؟',
            style: lalezar(19, ctx.pal.textPrimary),
          ),
          content: Text(
            'برای پاسخ دقیق‌تر، خلاصهٔ فروش، فاکتورهای اخیر و عملکرد پرسنل '
            'به سرویس هوش مصنوعی انتخابی شما فرستاده می‌شود. کلید API و '
            'دادهٔ خام کامل ارسال نمی‌شود.',
            style: vazir(13, ctx.pal.textSecondary, height: 1.8),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('ارسال نشود'),
            ),
            BizButton(
              label: 'ارسال و پرسش',
              onPressed: () => Navigator.pop(ctx, true),
            ),
          ],
        ),
      );
      if (approved != true || !mounted) return;
    }
    setState(() {
      _messages.add(_ChatMessage(text, fromUser: true));
      _input.clear();
      _busy = true;
      _error = null;
    });
    try {
      if (canCallModel) {
        final answer = await AiService.ask(
          settings: provider.aiSettings,
          apiKey: await provider.readApiKey(),
          prompt: provider.aiSettings.includeBusinessData
              ? 'داده‌های کسب‌وکار:\n${_contextSummary(provider, db)}\n\nپرسش کاربر: $text'
              : 'پرسش کاربر: $text\n'
                    'توجه: کاربر اجازهٔ ارسال دادهٔ کسب‌وکار را نداده است؛ '
                    'اگر پاسخ به دادهٔ داخلی نیاز دارد، همین را روشن بگو.',
        );
        if (mounted) {
          setState(
            () => _messages.add(
              _ChatMessage(answer, fromUser: false, source: 'هوش مصنوعی'),
            ),
          );
        }
      } else if (mounted) {
        setState(
          () => _messages.add(
            _ChatMessage(
              _localAnswer(text, provider, db),
              fromUser: false,
              source: 'پاسخ محلی از داده‌های شما',
            ),
          ),
        );
      }
    } on AiServiceException catch (e) {
      if (mounted) {
        setState(() {
          _error = e.message;
          _messages.add(
            _ChatMessage(
              _localAnswer(text, provider, db),
              fromUser: false,
              source: 'پاسخ محلی از داده‌های شما',
            ),
          );
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _createInvoiceFromText() async {
    final text = _input.text.trim();
    if (text.isEmpty) {
      showBizSnack(
        context,
        'متن فاکتور را بنویسید؛ مثلاً: برای علی دو تا اصلاح مو ۳۰۰ هزار',
        error: true,
      );
      return;
    }
    final provider = context.read<BusinessSuiteProvider>();
    setState(() {
      _busy = true;
      _error = null;
    });
    final draft = await AiService.parseInvoice(
      transcript: text,
      settings: provider.aiSettings,
      apiKey: provider.aiSettings.enabled ? await provider.readApiKey() : null,
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (draft == null) {
      setState(
        () => _error =
            'از این متن فاکتوری ساخته نشد؛ نام مشتری و هر قلم را با قیمت بنویسید.',
      );
      return;
    }
    final invoice = Invoice(
      id: BusinessSuiteProvider.newId(),
      number: provider.nextInvoiceNumber(),
      customerName: draft.customerName.isEmpty
          ? 'فروش نقدی'
          : draft.customerName,
      customerId: '',
      isCashSale: draft.customerName.isEmpty,
      items: draft.items,
      totalDiscount: draft.discountAmount > 0
          ? draft.discountAmount
          : draft.subtotal * draft.discountPercent / 100,
      totalDiscountPercent: draft.discountPercent,
      taxPercent: draft.taxPercent,
      settlementDays: draft.settlementDays,
      dueAt: draft.settlementDays == null
          ? null
          : DateTime.now().add(Duration(days: draft.settlementDays!)),
      status: InvoiceStatus.draft,
      letterhead: provider.profile.defaultLetterhead,
    );
    showBizSnack(
      context,
      'پیش‌نمایش (${draft.sourceLabel}) ساخته شد؛ بررسی و ذخیره کنید.',
    );
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => InvoiceFormPage(initial: invoice)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final provider = context.watch<BusinessSuiteProvider>();

    return BizScaffold(
      title: 'دستیار هوش مصنوعی',
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          const BizHero(
            title: 'از کسب‌وکارتان بپرسید',
            subtitle: 'تحلیل فروش و پرسنل، و ساخت فاکتور از متن فارسی',
            trailing: Biz3dIcon('ai', size: 88),
          ),
          if (!provider.aiAllowed) ...[
            const SizedBox(height: 12),
            BizCard(
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'پاسخ مدل هوش مصنوعی با لایسنس سالانه یا دورهٔ آزمایشی فعال می‌شود؛ پاسخ محلی و ساخت فاکتور از متن همین حالا کار می‌کند.',
                      style: vazir(12.5, pal.textSecondary),
                    ),
                  ),
                  const SizedBox(width: 10),
                  BizButton(
                    label: 'لایسنس',
                    icon: HugeIcons.strokeRoundedKey01,
                    dark: true,
                    onPressed: () => context.push('/subscription'),
                  ),
                ],
              ),
            ),
          ],
          const SectionTitle('تنظیمات هوش مصنوعی'),
          const AiSettingsCard(),
          if (!provider.aiSettings.enabled || !provider.hasApiKey) ...[
            const SizedBox(height: 14),
            BizEmptyState(
              icon3d: 'ai',
              title: !provider.aiSettings.enabled
                  ? 'هوش مصنوعی خاموش است'
                  : 'کلید API ثبت نشده',
              message: !provider.aiSettings.enabled
                  ? 'هیچ درخواستی ارسال نمی‌شود؛ پاسخ‌ها و ساخت فاکتور با تجزیهٔ محلی از داده‌های خودتان انجام می‌شود. برای فعال‌سازی مدل، سوییچ بالا را روشن کنید.'
                  : 'کلید API را در تنظیمات بالا وارد کنید. تا آن وقت پاسخ محلی و تجزیهٔ محلی فاکتور کار می‌کند.',
            ),
          ],
          const SectionTitle('گفتگو'),
          if (_messages.isEmpty)
            const BizEmptyState(
              icon3d: 'ai',
              title: 'هنوز پرسشی نپرسیده‌اید',
              message:
                  'مثلاً بپرسید: «مانده طلبم چقدر است؟» یا «عملکرد پرسنل چطور است؟» یا متن فاکتور بنویسید و دکمهٔ ساخت فاکتور را بزنید.',
            )
          else
            for (final message in _messages)
              Align(
                alignment: message.fromUser
                    ? Alignment.centerLeft
                    : Alignment.centerRight,
                child: Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(14),
                  constraints: const BoxConstraints(maxWidth: 520),
                  decoration: BoxDecoration(
                    color: message.fromUser
                        ? BizColors.blackGlass
                        : pal.surface,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: message.fromUser
                          ? BizColors.blackGlass
                          : pal.border,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        message.text,
                        style: vazir(
                          13.5,
                          message.fromUser ? Colors.white : pal.textPrimary,
                        ),
                      ),
                      if (message.source != null) ...[
                        const SizedBox(height: 6),
                        Text(
                          message.source!,
                          style: vazir(
                            10.5,
                            message.fromUser
                                ? BizColors.lime
                                : BizColors.limeDeep,
                            weight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
          if (_busy)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Row(
                children: [
                  const ThinkingOrb(
                    state: ThinkingOrbState.searching,
                    size: 36,
                  ),
                  const SizedBox(width: 10),
                  Text(
                    'در حال آماده‌کردن پاسخ…',
                    style: vazir(13, pal.textSecondary),
                  ),
                ],
              ),
            ),
          if (_error != null) ...[
            const SizedBox(height: 10),
            BizErrorRetry(message: _error!, onRetry: _send),
          ],
          const SizedBox(height: 14),
          BizTextField(
            controller: _input,
            label: 'پرسش یا متن فاکتور',
            hint: 'عملکرد پرسنل چطور است؟ / برای علی دو تا اصلاح مو ۳۰۰ هزار',
            maxLines: 3,
          ),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final prompt in [
                'فروش و مانده طلبم چقدر است؟',
                'عملکرد پرسنل چطور است؟',
                'حضور و تأخیر این ماه چقدر است؟',
              ])
                BizChip(
                  label: prompt,
                  color: BizColors.limeDeep,
                  onTap: () => setState(() => _input.text = prompt),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: BizButton(
                  label: 'ارسال پرسش',
                  icon: HugeIcons.strokeRoundedSent,
                  expand: true,
                  onPressed: _busy ? null : _send,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: BizButton(
                  label: 'ساخت فاکتور از متن',
                  icon: HugeIcons.strokeRoundedInvoice,
                  dark: true,
                  expand: true,
                  onPressed: _busy ? null : _createInvoiceFromText,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
