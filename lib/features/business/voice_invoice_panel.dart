import 'dart:async';
import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/material.dart';
import '../../app/theme/app_palette.dart';
import 'package:flutter/services.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:provider/provider.dart';

import '../../core/utils/fa_num.dart';
import '../../core/widgets/thinking_orb.dart';
import '../../core/utils/formatters.dart';
import 'ai_service.dart';
import 'business_models.dart';
import 'business_provider.dart';
import 'speech_recognition.dart';
import 'widgets.dart';

class _EditableItem {
  _EditableItem(InvoiceItem item)
    : id = item.id,
      unit = item.unit,
      inventoryItemId = item.inventoryItemId,
      name = TextEditingController(text: item.name),
      qty = TextEditingController(text: amountText(item.qty)),
      price = TextEditingController(
        text: item.unitPrice == 0
            ? ''
            : groupedAmountText(amountText(item.unitPrice)),
      );

  final String id;
  String unit;
  final String? inventoryItemId;
  final TextEditingController name, qty, price;

  InvoiceItem toItem() => InvoiceItem(
    id: id,
    name: name.text.trim(),
    qty: parseAmount(qty.text).toDouble(),
    unit: unit,
    unitPrice: parseAmount(price.text),
    inventoryItemId: inventoryItemId,
  );

  void dispose() {
    name.dispose();
    qty.dispose();
    price.dispose();
  }
}

/// فاکتور صوتی/هوش مصنوعی مطابق کانسپت تأییدشده: باکس صدا پایین صفحه
/// (دسترسی شست)، میکروفون شیشه‌ای شناور که با ضربه به قرص ضبط تبدیل
/// می‌شود، تایمر، پر شدن قرمز میکروفون و نوار نورانی نارنجی‌صورتی‌
/// بنفش‌آبی با سطح واقعی صدا، کشیدن قرص با برآمدگی مایع و لرزش برگشت.
/// متن گفته‌شده و پیش‌نمایش قابل ویرایش است و ذخیره فقط با تأیید است.
class VoiceInvoicePanel extends StatefulWidget {
  const VoiceInvoicePanel({
    super.key,
    required this.onSave,
    required this.onEditManual,
    this.initialTranscript = '',
    this.autoParseOnInit = false,
    this.initiallyRecording = false,
    this.tinyAsrStatusOverride,
    this.tinyAsrProgressOverride,
  });

  final Future<void> Function(ParsedInvoiceDraft draft) onSave;
  final void Function(ParsedInvoiceDraft draft) onEditManual;
  final String initialTranscript;
  final bool autoParseOnInit;

  /// فقط برای پیش‌نمایش/اسکرین‌شات تست؛ در اپ همیشه نادرست است.
  final bool initiallyRecording;

  /// فقط برای پیش‌نمایش/اسکرین‌شات تست.
  final String? tinyAsrStatusOverride;

  /// فقط برای پیش‌نمایش/اسکرین‌شات تست.
  final double? tinyAsrProgressOverride;

  @override
  State<VoiceInvoicePanel> createState() => _VoiceInvoicePanelState();
}

class _VoiceInvoicePanelState extends State<VoiceInvoicePanel>
    with TickerProviderStateMixin {
  final _recognizer = VoiceRecognizer();
  final _transcript = TextEditingController();
  final _customer = TextEditingController();
  final _discountPercent = TextEditingController(text: '0');
  final _taxPercent = TextEditingController(text: '0');
  final _settlementDays = TextEditingController();
  final List<_EditableItem> _items = [];

  late final AnimationController _bob = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1800),
  )..repeat(reverse: true);
  late final AnimationController _jiggle = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 520),
  );

  bool _recording = false;
  bool _parsing = false;
  bool _saving = false;
  double _level = 0;
  double _dragDx = 0;
  bool _dragging = false;
  int _elapsedSeconds = 0;
  Timer? _timer;
  Timer? _levelFallbackTimer;
  String? _error;
  String? _sourceLabel;
  String _tinyStatus = 'checking';
  double? _tinyProgress;
  bool _tinyCardVisible = true;
  bool _tinyFading = false;
  num _discountAmount = 0;

  bool get _reduceMotion =>
      MediaQuery.maybeOf(context)?.disableAnimations ?? false;

  @override
  void initState() {
    super.initState();
    _transcript.text = widget.initialTranscript;
    if (widget.initiallyRecording) {
      _recording = true;
      _elapsedSeconds = 12;
      _level = .72;
      _startTimers(simulatedLevel: true);
    }
    if (widget.tinyAsrStatusOverride != null) {
      _tinyStatus = widget.tinyAsrStatusOverride!;
      _tinyProgress = widget.tinyAsrProgressOverride;
    } else {
      _refreshTinyStatus();
    }
    if (widget.autoParseOnInit && _transcript.text.trim().isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _parse());
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    precacheImage(const AssetImage('assets/image/voice-spheres.webp'), context);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _levelFallbackTimer?.cancel();
    unawaited(_recognizer.stop());
    _bob.dispose();
    _jiggle.dispose();
    _transcript.dispose();
    _customer.dispose();
    _discountPercent.dispose();
    _taxPercent.dispose();
    _settlementDays.dispose();
    for (final item in _items) {
      item.dispose();
    }
    super.dispose();
  }

  void _startTimers({required bool simulatedLevel}) {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _elapsedSeconds++);
    });
    _levelFallbackTimer?.cancel();
    if (simulatedLevel) {
      // سطح تخمینی فقط وقتی سطح واقعی میکروفون در دسترس نیست و فقط
      // هنگام ضبط؛ زیر قرص هم با برچسب روشن گفته می‌شود.
      var tick = 0;
      _levelFallbackTimer = Timer.periodic(const Duration(milliseconds: 110), (
        _,
      ) {
        if (!mounted || !_recording) return;
        tick++;
        setState(() {
          _level = (.45 + .35 * math.sin(tick * .9).abs()).clamp(0.0, 1.0);
        });
      });
    }
  }

  Future<void> _refreshTinyStatus() async {
    final status = await _recognizer.tinyAsrStatus();
    if (mounted)
      setState(() {
        _tinyStatus = status;
        if (status == 'downloaded' || status == 'ready')
          _tinyCardVisible = false;
      });
  }

  Future<void> _downloadTiny() async {
    setState(() {
      _tinyProgress = 0;
      _error = null;
    });
    final ok = await _recognizer.downloadTinyAsr((progress) {
      if (mounted) setState(() => _tinyProgress = progress);
    });
    if (!mounted) return;
    if (ok) {
      setState(() {
        _tinyProgress = 1;
        _tinyStatus = 'ready';
      });
      await Future<void>.delayed(const Duration(milliseconds: 350));
      if (!mounted) return;
      setState(() => _tinyFading = true);
      await Future<void>.delayed(const Duration(milliseconds: 650));
      if (!mounted) return;
      setState(() {
        _tinyCardVisible = false;
        _tinyProgress = null;
      });
    } else {
      setState(() {
        _tinyProgress = null;
        _tinyStatus = 'not-downloaded';
        _error = 'دانلود کامل نشد؛ دوباره تلاش کنید.';
      });
    }
  }

  Widget _tinyAsrCard() {
    final downloading = _tinyProgress != null;
    return AnimatedOpacity(
      opacity: _tinyFading ? 0 : 1,
      duration: const Duration(milliseconds: 650),
      curve: Curves.easeOut,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: BizColors.black,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: BizColors.lime.withValues(alpha: .45)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const HugeIcon(
                  icon: HugeIcons.strokeRoundedMic01,
                  size: 20,
                  color: BizColors.lime,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: AlignmentDirectional.centerStart,
                    child: Text(
                      'برای تبدیل ویس به متن کتابخانه ۳۶ مگ بایتی رو دانلود کنید',
                      maxLines: 1,
                      softWrap: false,
                      style: vazir(13.5, Colors.white, weight: FontWeight.w800),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (downloading)
              // خط پیشرفت دانلود همیشه از چپ به راست پر می‌شود؛
              // فقط خود خط LTR است و بقیهٔ کارت راست‌به‌چپ می‌ماند.
              Directionality(
                textDirection: TextDirection.ltr,
                child: LinearProgressIndicator(
                  key: const ValueKey('tinyasr-download-progress'),
                  value: _tinyProgress,
                  minHeight: 6,
                  color: BizColors.lime,
                  backgroundColor: Colors.white24,
                  borderRadius: BorderRadius.circular(99),
                ),
              )
            else
              FilledButton.icon(
                onPressed: _downloadTiny,
                style: FilledButton.styleFrom(
                  backgroundColor: BizColors.lime,
                  foregroundColor: BizColors.black,
                  padding: const EdgeInsets.symmetric(vertical: 13),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
                icon: const HugeIcon(
                  icon: HugeIcons.strokeRoundedDownload01,
                  size: 18,
                  color: BizColors.black,
                ),
                label: Text(
                  'دانلود',
                  style: vazir(13, BizColors.black, weight: FontWeight.w800),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _toggleRecording() async {
    if (_recording) {
      await _stopRecording();
      return;
    }
    HapticFeedback.mediumImpact();
    setState(() {
      _error = null;
      _elapsedSeconds = 0;
      _level = 0;
      _transcript.clear();
    });
    final started = await _recognizer.start(
      onResult: (transcript, isFinal) {
        if (!mounted) return;
        setState(() => _transcript.text = transcript);
      },
      onLevel: (level) {
        if (!mounted || !_recording) return;
        setState(() => _level = _level * .55 + level * .45);
      },
      onError: (errorFa) {
        if (!mounted) return;
        setState(() {
          _error = errorFa;
          if (_recording) {
            _recording = false;
            _timer?.cancel();
            _levelFallbackTimer?.cancel();
          }
        });
      },
    );
    if (!mounted) return;
    if (started) {
      setState(() => _recording = true);
      // اگر سطح واقعی نیامد، پس از مکث کوتاه سطح تخمینی روشن می‌شود.
      _startTimers(simulatedLevel: false);
      Future<void>.delayed(const Duration(milliseconds: 900), () {
        if (mounted && _recording && !_recognizer.levelIsReal) {
          _startTimers(simulatedLevel: true);
        }
      });
    }
  }

  Future<void> _stopRecording() async {
    HapticFeedback.mediumImpact();
    await _recognizer.stop();
    _timer?.cancel();
    _levelFallbackTimer?.cancel();
    if (!mounted) return;
    setState(() {
      _recording = false;
      _level = 0;
      _dragDx = 0;
    });
    if (_transcript.text.trim().isNotEmpty) {
      await _parse();
    } else if (mounted) {
      setState(
        () => _error =
            'متنی از صدا ساخته نشد؛ نزدیک میکروفون صحبت کنید و اگر کتابخانهٔ تبدیل ویس به متن را دانلود نکرده‌اید، اول آن را دانلود کنید.',
      );
    }
  }

  Future<void> _parse() async {
    final text = _transcript.text.trim();
    if (text.isEmpty || _parsing) return;
    final provider = context.read<BusinessSuiteProvider>();
    setState(() {
      _parsing = true;
      _error = null;
    });
    final key = provider.aiSettings.enabled
        ? await provider.readApiKey()
        : null;
    final draft = await AiService.parseInvoice(
      transcript: text,
      settings: provider.aiSettings,
      apiKey: key,
    );
    if (!mounted) return;
    setState(() => _parsing = false);
    if (draft == null) {
      setState(
        () => _error =
            'از این متن فاکتوری ساخته نشد؛ نام مشتری و هر قلم را با قیمت بگویید، مثلاً: «برای آقای رضایی دو تا دریل شارژی چهار میلیون تومان و یک جعبه ابزار هشتصد و پنجاه هزار تومان».',
      );
      return;
    }
    for (final item in _items) {
      item.dispose();
    }
    setState(() {
      _sourceLabel = draft.sourceLabel;
      _customer.text = draft.customerName;
      _discountPercent.text = amountText(draft.discountPercent);
      _discountAmount = draft.discountAmount;
      _taxPercent.text = amountText(draft.taxPercent);
      _settlementDays.text = draft.settlementDays?.toString() ?? '';
      _items
        ..clear()
        ..addAll(draft.items.map(_EditableItem.new));
    });
  }

  ParsedInvoiceDraft _currentDraft() => ParsedInvoiceDraft(
    customerName: _customer.text.trim(),
    items: _items.map((i) => i.toItem()).toList(),
    discountPercent: parseAmount(_discountPercent.text),
    discountAmount: _discountAmount,
    taxPercent: parseAmount(_taxPercent.text),
    settlementDays: int.tryParse(FaNum.toLatin(_settlementDays.text).trim()),
    sourceLabel: _sourceLabel ?? 'تجزیه محلی',
    transcript: _transcript.text.trim(),
  );

  String get _timerText {
    final m = (_elapsedSeconds ~/ 60).toString().padLeft(2, '0');
    final s = (_elapsedSeconds % 60).toString().padLeft(2, '0');
    return FaNum.convert('$m:$s');
  }

  String get _caption => _dragging
      ? 'مثل مایع حرکت می‌کنه'
      : _recording
      ? 'با صدات می‌درخشه'
      : 'بگو، فاکتورش می‌کنم';

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<BusinessSuiteProvider>();
    final aiOn = provider.aiSettings.enabled;
    return Container(
      color: Colors.white,
      child: Stack(
        children: [
          // عکس کره‌ها تمام‌عرض بخش میکروفون را می‌پوشاند (cover)؛
          // بدون حاشیهٔ سفید چپ/راست و پشت قرص صدا.
          Positioned(
            key: const ValueKey('voice-spheres-background'),
            left: 0,
            right: 0,
            bottom: 0,
            height: 320,
            child: ClipRRect(
              borderRadius: const BorderRadius.vertical(
                bottom: Radius.circular(28),
              ),
              child: Image.asset(
                'assets/image/voice-spheres.webp',
                fit: BoxFit.cover,
                alignment: const Alignment(0, 0.65),
                filterQuality: FilterQuality.high,
                excludeFromSemantics: true,
                errorBuilder: (_, _, _) => const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Colors.white, Color(0xFF1B2013)],
                    ),
                  ),
                ),
              ),
            ),
          ),
          Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
                child: Column(
                  children: [
                    Text(
                      _caption,
                      key: const ValueKey('voice-caption'),
                      style: vazir(
                        16,
                        const Color(0xFF141416),
                        weight: FontWeight.w800,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      aiOn
                          ? (provider.hasApiKey
                                ? 'هوش مصنوعی روشن است؛ پیش‌نمایش را بررسی و تأیید کنید.'
                                : 'کلید API ثبت نشده؛ تجزیه محلی انجام می‌شود.')
                          : 'هوش مصنوعی خاموش است؛ تجزیه محلی انجام می‌شود و هیچ درخواستی ارسال نمی‌شود.',
                      style: vazir(11.5, const Color(0xFF4B5563)),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(14, 14, 14, 16),
                  children: [
                    if (_tinyCardVisible &&
                        _tinyStatus != 'unsupported' &&
                        (_recognizer.tinyAsrSupported ||
                            widget.tinyAsrStatusOverride != null)) ...[
                      _tinyAsrCard(),
                      const SizedBox(height: 12),
                    ],
                    // بعد اتمام ویس، ردیف‌های فاکتور جای مثال/متن می‌آیند.
                    if (_items.isNotEmpty) ...[
                      _previewSheet(provider),
                      const SizedBox(height: 14),
                    ],
                    _transcriptSheet(provider),
                    if (_error != null) ...[
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: const Color(0xFF3A1717),
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: const Color(
                              0xFFE05252,
                            ).withValues(alpha: .5),
                          ),
                        ),
                        child: Text(
                          _error!,
                          style: vazir(12.5, const Color(0xFFFFC9C9)),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 12),
              _voiceBox(),
            ],
          ),
        ],
      ),
    );
  }

  Widget _transcriptSheet(BusinessSuiteProvider provider) {
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 16),
      decoration: BoxDecoration(
        color: context.pal.surface,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: context.pal.border),
        boxShadow: const [
          BoxShadow(
            color: Color(0x1A141416),
            blurRadius: 24,
            offset: Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 44,
              height: 5,
              decoration: BoxDecoration(
                color: const Color(0xFFD8D8DE),
                borderRadius: BorderRadius.circular(99),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              const HugeIcon(
                icon: HugeIcons.strokeRoundedQuoteDown,
                size: 16,
                color: Color(0xFF76767E),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  _transcript.text.trim().isEmpty
                      ? 'متن گفته‌تان اینجا دیده می‌شود.'
                      : '«${_transcript.text.trim()}»',
                  style: vazir(
                    12.5,
                    const Color(0xFF1C1C1E),
                    weight: FontWeight.w600,
                  ),
                ),
              ),
              if (_sourceLabel != null)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: BizColors.lime.withValues(alpha: .4),
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Text(
                    _sourceLabel!,
                    style: vazir(
                      10.5,
                      BizColors.onLime,
                      weight: FontWeight.w800,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _transcript,
            maxLines: 1,
            onChanged: (_) => setState(() {}),
            style: vazir(13.5, const Color(0xFF1C1C1E)),
            decoration: InputDecoration(
              labelText: _recognizer.supported
                  ? 'متن فاکتور (قابل ویرایش)'
                  : 'متن فاکتور را بنویسید',
              hintText:
                  (_recording ||
                      _items.isNotEmpty ||
                      _transcript.text.trim().isNotEmpty)
                  ? null
                  : 'مثال حوزه ابزار آلات: برای آقای رضایی دو تا دریل شارژی چهار میلیون تومان',
              filled: true,
              fillColor: context.pal.surface,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide.none,
              ),
            ),
          ),
          const SizedBox(height: 10),
          if (_parsing)
            const Padding(
              padding: EdgeInsets.only(bottom: 10),
              child: Center(
                child: ThinkingOrb(state: ThinkingOrbState.composing, size: 64),
              ),
            ),
          BizButton(
            label: _parsing ? 'در حال ساختن پیش‌نمایش…' : 'ساختن پیش‌نمایش',
            icon: HugeIcons.strokeRoundedSparkles,
            expand: true,
            onPressed: _parsing || _transcript.text.trim().isEmpty
                ? null
                : _parse,
          ),
        ],
      ),
    );
  }

  Widget _previewSheet(BusinessSuiteProvider provider) {
    final draft = _currentDraft();
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: context.pal.border),
        boxShadow: const [
          BoxShadow(
            color: Color(0x26141416),
            blurRadius: 28,
            offset: Offset(0, 12),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Image.asset(
                'assets/icons3d/invoice.webp',
                width: 42,
                height: 42,
                cacheWidth: 84,
                cacheHeight: 84,
                errorBuilder: (_, _, _) => const SizedBox(width: 42),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'پیش‌نمایش فاکتور',
                      style: vazir(
                        14,
                        const Color(0xFF1C1C1E),
                        weight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      'مشتری: ${_customer.text.trim().isEmpty ? 'فروش نقدی' : _customer.text.trim()}',
                      style: vazir(11.5, const Color(0xFF76767E)),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: BizColors.lime.withValues(alpha: .35),
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Text(
                  'قابل ویرایش',
                  style: vazir(10.5, BizColors.onLime, weight: FontWeight.w800),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _sheetField(_customer, 'نام مشتری (خالی = فروش نقدی)'),
          const Divider(height: 24),
          for (var i = 0; i < _items.length; i++) ...[
            // ردیف‌های بخش ویس مثل فرم دستی: نام، بعد قیمت و واحد در
            // یک ردیف هم‌استایل، و تعداد زیر آن‌ها.
            Row(
              children: [
                Expanded(child: _sheetField(_items[i].name, 'قلم')),
                IconButton(
                  tooltip: 'حذف قلم',
                  onPressed: () => setState(() {
                    _items[i].dispose();
                    _items.removeAt(i);
                  }),
                  icon: const HugeIcon(
                    icon: HugeIcons.strokeRoundedDelete02,
                    size: 18,
                    color: Color(0xFFE05252),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  flex: 3,
                  child: _sheetField(
                    _items[i].price,
                    'قیمت واحد (تومان)',
                    keyboard: TextInputType.number,
                    textAlign: TextAlign.center,
                    money: true,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 2,
                  child: _sheetUnitDropdown(provider, _items[i]),
                ),
              ],
            ),
            const SizedBox(height: 8),
            _sheetField(
              _items[i].qty,
              'تعداد',
              keyboard: TextInputType.number,
              textAlign: TextAlign.center,
            ),
            Padding(
              padding: const EdgeInsets.only(top: 2, bottom: 12),
              child: Text(
                '${FaNum.convert(amountText(_items[i].toItem().qty))} × ${_items[i].name.text} = ${Fmt.money(_items[i].toItem().gross)}',
                style: vazir(11.5, const Color(0xFF76767E)),
              ),
            ),
          ],
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: () => setState(
                () => _items.add(
                  _EditableItem(
                    InvoiceItem(
                      id: BusinessSuiteProvider.newId(),
                      name: '',
                      unit: provider.defaultUnit,
                    ),
                  ),
                ),
              ),
              icon: const HugeIcon(
                icon: HugeIcons.strokeRoundedAdd01,
                size: 16,
                color: BizColors.limeDeep,
              ),
              label: Text(
                'افزودن قلم',
                style: vazir(12.5, BizColors.limeDeep, weight: FontWeight.w800),
              ),
            ),
          ),
          Row(
            children: [
              Expanded(
                child: _sheetField(
                  _discountPercent,
                  _discountAmount > 0
                      ? 'تخفیف ${Fmt.money(_discountAmount)}'
                      : 'تخفیف (٪)',
                  keyboard: TextInputType.number,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _sheetField(
                  _taxPercent,
                  'مالیات (٪)',
                  keyboard: TextInputType.number,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _sheetField(
                  _settlementDays,
                  'تسویه (روز)',
                  keyboard: TextInputType.number,
                ),
              ),
            ],
          ),
          const Divider(height: 24),
          Row(
            children: [
              Expanded(
                child: Text(
                  'جمع قابل پرداخت',
                  style: vazir(
                    13,
                    const Color(0xFF1C1C1E),
                    weight: FontWeight.w800,
                  ),
                ),
              ),
              Text(
                Fmt.money(draft.grandTotal),
                style: lalezar(19, const Color(0xFF1C1C1E)),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => widget.onEditManual(_currentDraft()),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFF1C1C1E),
                    side: const BorderSide(color: Color(0xFFDDDDE2)),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
                  child: Text(
                    'ویرایش دستی',
                    style: vazir(
                      13.5,
                      const Color(0xFF1C1C1E),
                      weight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 2,
                child: FilledButton(
                  onPressed: _saving
                      ? null
                      : () async {
                          setState(() => _saving = true);
                          await widget.onSave(_currentDraft());
                          if (mounted) setState(() => _saving = false);
                        },
                  style: FilledButton.styleFrom(
                    backgroundColor: BizColors.black,
                    foregroundColor: BizColors.lime,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
                  child: Text(
                    _saving ? 'در حال ذخیره…' : 'ذخیره فاکتور',
                    style: vazir(14, BizColors.lime, weight: FontWeight.w800),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// واحد شمارش ردیف ویس، دقیقاً هم‌استایل فیلد قیمت کنارش:
  /// خاکستری روشن، بدون حاشیه، برچسب خاکستری و گوشه‌های گرد.
  Widget _sheetUnitDropdown(
    BusinessSuiteProvider provider,
    _EditableItem item,
  ) {
    final units = provider.units.contains(item.unit)
        ? provider.units
        : [item.unit, ...provider.units];
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide.none,
    );
    return DropdownButtonFormField<String>(
      initialValue: item.unit,
      isExpanded: true,
      icon: const HugeIcon(
        icon: HugeIcons.strokeRoundedArrowDown01,
        size: 18,
        color: Color(0xFF76767E),
      ),
      style: vazir(13, const Color(0xFF1C1C1E)),
      decoration: InputDecoration(
        labelText: 'واحد',
        labelStyle: vazir(11.5, const Color(0xFF76767E)),
        floatingLabelStyle: vazir(11.5, const Color(0xFF76767E)),
        floatingLabelBehavior: FloatingLabelBehavior.auto,
        floatingLabelAlignment: FloatingLabelAlignment.start,
        filled: true,
        fillColor: const Color(0xFFF0F0EC),
        isDense: false,
        constraints: const BoxConstraints(minHeight: 44),
        border: border,
        enabledBorder: border,
        focusedBorder: border,
        disabledBorder: border,
        errorBorder: border,
        focusedErrorBorder: border,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 10,
        ),
      ),
      items: [
        for (final unit in units)
          DropdownMenuItem<String>(value: unit, child: Text(unit)),
      ],
      onChanged: (value) {
        if (value != null) setState(() => item.unit = value);
      },
    );
  }

  /// فیلدهای ردیف‌های پیش‌نمایش دقیقاً مطابق اسکرین‌شات مرجع و مستقل از
  /// تم سراسری اپ: خاکستری روشن، بدون حاشیه، برچسب خاکستری شناور و
  /// گوشه‌های گرد؛ تم اپ نباید حاشیه/رنگ لیمویی به این بخش اضافه کند.
  Widget _sheetField(
    TextEditingController controller,
    String label, {
    TextInputType? keyboard,
    TextAlign textAlign = TextAlign.start,
    bool money = false,
  }) {
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide.none,
    );
    return TextField(
      controller: controller,
      keyboardType: keyboard,
      textAlign: textAlign,
      inputFormatters: money ? const [ThousandSeparatorFormatter()] : null,
      onChanged: (_) => setState(() {}),
      style: vazir(13, const Color(0xFF1C1C1E)),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: vazir(11.5, const Color(0xFF76767E)),
        floatingLabelStyle: vazir(11.5, const Color(0xFF76767E)),
        floatingLabelBehavior: FloatingLabelBehavior.auto,
        floatingLabelAlignment: FloatingLabelAlignment.start,
        hintStyle: vazir(13, const Color(0xFF76767E)),
        filled: true,
        fillColor: const Color(0xFFF0F0EC),
        isDense: false,
        constraints: const BoxConstraints(minHeight: 44),
        border: border,
        enabledBorder: border,
        focusedBorder: border,
        disabledBorder: border,
        errorBorder: border,
        focusedErrorBorder: border,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 10,
        ),
      ),
    );
  }

  /// باکس صدا در پایین صفحه؛ دسترسی آسان شست.
  /// هندسه دقیق و متقارن مطابق مرجع: دایرهٔ بیکار با دو لبهٔ هم‌مرکز و
  /// میکروفون دقیقاً وسط؛ قرص ضبط با ارتفاع ثابت، دکمهٔ توقف دایره‌ای با
  /// فاصلهٔ یکسان از بالا/پایین/لبه، تایمر وسط واقعی و میکروفون هم‌خط.
  Widget _voiceBox() {
    const boxHeight = 88.0;
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 6, 18, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedBuilder(
              animation: Listenable.merge([_bob, _jiggle]),
              builder: (context, child) {
                final bob = (_recording || _reduceMotion)
                    ? 0.0
                    : math.sin(_bob.value * math.pi) * -5;
                final jiggle = _reduceMotion
                    ? 0.0
                    : math.sin(_jiggle.value * math.pi * 4) *
                          (1 - _jiggle.value) *
                          7;
                final bulge = 1 + (_dragDx.abs() / 420).clamp(0.0, .16);
                return Transform.translate(
                  offset: Offset(_dragDx * .35 + jiggle, bob),
                  child: Transform(
                    alignment: Alignment.center,
                    transform: Matrix4.identity()
                      ..scaleByDouble(
                        bulge,
                        2 - bulge > .84 ? 2 - bulge : .84,
                        1,
                        1,
                      ),
                    child: child,
                  ),
                );
              },
              child: GestureDetector(
                key: const ValueKey('voice-pill'),
                onTap: _recording ? null : _toggleRecording,
                onHorizontalDragStart: _recording
                    ? (_) => setState(() => _dragging = true)
                    : null,
                onHorizontalDragUpdate: _recording
                    ? (details) => setState(
                        () => _dragDx = (_dragDx + details.delta.dx).clamp(
                          -90.0,
                          90.0,
                        ),
                      )
                    : null,
                onHorizontalDragEnd: _recording
                    ? (_) {
                        HapticFeedback.selectionClick();
                        setState(() {
                          _dragging = false;
                          _dragDx = 0;
                        });
                        if (!_reduceMotion) _jiggle.forward(from: 0);
                      }
                    : null,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 560),
                  curve: Curves.elasticOut,
                  width: _recording ? double.infinity : boxHeight,
                  height: boxHeight,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(boxHeight / 2),
                    color: Colors.white.withValues(alpha: .13),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: .55),
                      width: 1.2,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color:
                            (_recording
                                    ? const Color(0xFFF04BC8)
                                    : BizColors.lime)
                                .withValues(alpha: .22 + _level * .22),
                        blurRadius: 22 + _level * 18,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(boxHeight / 2),
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        // شیشهٔ مات زیرین
                        Positioned.fill(
                          child: BackdropFilter(
                            filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
                            child: Container(
                              color: Colors.black.withValues(alpha: .24),
                            ),
                          ),
                        ),
                        // موج واکنشی: طول و رنگ هر میله با سطح صدا تغییر
                        // می‌کند و بلور زیادی دارد تا نرم و مات دیده شود.
                        if (_recording)
                          Positioned(
                            left: 0,
                            right: 0,
                            bottom: 0,
                            height: boxHeight / 2,
                            child: TweenAnimationBuilder<double>(
                              tween: Tween(end: _level),
                              duration: const Duration(milliseconds: 110),
                              builder: (context, level, _) => ImageFiltered(
                                imageFilter: ImageFilter.blur(
                                  sigmaX: 7,
                                  sigmaY: 7,
                                ),
                                child: CustomPaint(
                                  painter: _VoiceWavePainter(level: level),
                                  size: Size.infinite,
                                ),
                              ),
                            ),
                          ),
                        // برق لبهٔ بالا (highlight rim)
                        Positioned(
                          top: 1,
                          right: 24,
                          left: 24,
                          child: Container(
                            height: 1.4,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(999),
                              gradient: LinearGradient(
                                colors: [
                                  Colors.white.withValues(alpha: 0),
                                  Colors.white.withValues(alpha: .75),
                                  Colors.white.withValues(alpha: 0),
                                ],
                              ),
                            ),
                          ),
                        ),
                        if (!_recording) ...[
                          // لبهٔ داخلی هم‌مرکز دایرهٔ بیکار
                          Center(
                            child: Container(
                              width: boxHeight - 16,
                              height: boxHeight - 16,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: Colors.white.withValues(alpha: .10),
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: .45),
                                  width: 1.1,
                                ),
                              ),
                            ),
                          ),
                          Center(child: _micIcon(level: 0, size: 34)),
                        ] else ...[
                          // تایمر دقیقاً وسط قرص
                          Center(
                            child: Text(
                              _timerText,
                              key: const ValueKey('voice-timer'),
                              textAlign: TextAlign.center,
                              style:
                                  vazir(
                                    30,
                                    Colors.white,
                                    weight: FontWeight.w700,
                                  ).copyWith(
                                    height: 1,
                                    shadows: const [
                                      Shadow(
                                        color: Color(0x66000000),
                                        blurRadius: 10,
                                        offset: Offset(0, 1),
                                      ),
                                    ],
                                  ),
                            ),
                          ),
                          // میکروفون سمت راست (شروع RTL)، وسط عمودی
                          Positioned(
                            right: 26,
                            top: 0,
                            bottom: 0,
                            width: 36,
                            child: Center(
                              child: Transform.translate(
                                offset: const Offset(0, 2),
                                child: Transform.scale(
                                  scale: 1.5,
                                  child: ThinkingOrb(
                                    state: ThinkingOrbState.listening,
                                    size: 28,
                                    dark: false,
                                    level: _level,
                                    paused: _reduceMotion,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          // توقف سمت چپ؛ فاصلهٔ یکسان ۱۳ از بالا، پایین و لبه
                          Positioned(
                            left: 13,
                            top: 13,
                            width: boxHeight - 26,
                            height: boxHeight - 26,
                            child: GestureDetector(
                              key: const ValueKey('voice-stop'),
                              onTap: _stopRecording,
                              child: Container(
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: Colors.white.withValues(alpha: .16),
                                  border: Border.all(
                                    color: Colors.white.withValues(alpha: .55),
                                    width: 1.1,
                                  ),
                                ),
                                child: Container(
                                  width: boxHeight - 42,
                                  height: boxHeight - 42,
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: Colors.black.withValues(alpha: .18),
                                    border: Border.all(
                                      color: Colors.white.withValues(
                                        alpha: .35,
                                      ),
                                    ),
                                  ),
                                  child: Container(
                                    width: 21,
                                    height: 21,
                                    decoration: BoxDecoration(
                                      color: Colors.white,
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: .55),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                      _recording
                          ? 'در حال شنیدن…'
                          : (_recognizer.supported
                                ? 'برای شروع ضبط، میکروفون را بزنید.'
                                : 'تشخیص گفتار اینجا در دسترس نیست؛ متن را بالا بنویسید.'),
                      style: vazir(11, Colors.white.withValues(alpha: .92)),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// میکروفون که با سطح صدا از پایین قرمز پر می‌شود؛ قاب ثابت و وسط‌چین.
  Widget _micIcon({required double level, required double size}) {
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          HugeIcon(
            icon: HugeIcons.strokeRoundedMic01,
            size: size,
            color: Colors.white.withValues(alpha: .9),
          ),
          ClipRect(
            child: Align(
              alignment: Alignment.bottomCenter,
              heightFactor: level.clamp(0.0, 1.0),
              child: HugeIcon(
                icon: HugeIcons.strokeRoundedMic01,
                size: size,
                color: const Color(0xFFFF3B30),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _VoiceWavePainter extends CustomPainter {
  const _VoiceWavePainter({required this.level});
  final double level;

  @override
  void paint(Canvas canvas, Size size) {
    final lvl = level.clamp(0.0, 1.0);
    // موج رنگی نرم و پرشده، نه خط/میله؛ دامنه و شفافیت با صدا.
    const layers = <(Color, double, double, double)>[
      (Color(0xFFFF8A2A), 0.0, 1.0, .50),
      (Color(0xFFF04BC8), 1.6, .78, .55),
      (Color(0xFF8F5BFF), 3.1, .58, .60),
      (Color(0xFF59A2E7), 4.7, .40, .65),
    ];
    for (final (color, phase, ampScale, alpha) in layers) {
      final amp = (3 + (size.height * .42) * lvl) * ampScale;
      final midY = size.height - amp - 2;
      final path = Path()..moveTo(0, size.height);
      for (var x = 0.0; x <= size.width; x += 4) {
        final t = x / size.width;
        final envelope = math.sin(t * math.pi).clamp(0.0, 1.0);
        final y =
            midY +
            math.sin(t * math.pi * 5 + phase + lvl * 4) * amp * envelope +
            math.sin(t * math.pi * 11 + phase * 2) * amp * .28 * envelope;
        path.lineTo(x, y);
      }
      path
        ..lineTo(size.width, size.height)
        ..close();
      final paint = Paint()
        ..shader = LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [
            color.withValues(alpha: alpha * (.35 + lvl * .65)),
            color.withValues(alpha: alpha * (.15 + lvl * .45)),
          ],
        ).createShader(Offset.zero & size);
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _VoiceWavePainter oldDelegate) =>
      oldDelegate.level != level;
}
