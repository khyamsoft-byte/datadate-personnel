import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:provider/provider.dart';

import '../../app/theme/app_palette.dart';
import '../../core/utils/fa_num.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/voice_ring.dart';
import 'ai_service.dart';
import 'business_models.dart';
import 'business_provider.dart';
import 'speech_recognition.dart';
import 'voice_recognizer_contract.dart';
import 'widgets.dart';

enum _VoiceStage { customer, row }

/// دامنهٔ اعمال یک متن: ویس هر مرحله فقط همان مرحله را پر می‌کند.
enum _VoiceScope { unrestricted, customerOnly, singleRow }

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

  factory _EditableItem.empty(String unit) => _EditableItem(
    InvoiceItem(
      id: BusinessSuiteProvider.newId(),
      name: '',
      qty: 1,
      unit: unit,
    ),
  );

  final String id;
  String unit;
  String? inventoryItemId;

  /// قیمت دستی کاربر؛ پرشدن زنده روی آن نمی‌نویسد.
  bool priceTouched = false;
  final nameFocus = FocusNode();
  final priceFocus = FocusNode();
  final qtyFocus = FocusNode();
  final TextEditingController name, qty, price;

  bool get hasAnyData =>
      name.text.trim().isNotEmpty || price.text.trim().isNotEmpty;
  bool get isComplete =>
      name.text.trim().isNotEmpty &&
      parseAmount(price.text) > 0 &&
      parseAmount(qty.text) > 0 &&
      unit.trim().isNotEmpty;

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
    nameFocus.dispose();
    priceFocus.dispose();
    qtyFocus.dispose();
  }
}

/// فاکتور صوتی مرحله‌ای تأییدشده:
/// مشتری ← ردیف جاری ← قلم ثبت‌شده ← ردیف بعدی.
///
/// دکمهٔ ویس و VoiceRing سبک همیشه پایین صفحه‌اند. ذخیرهٔ نهایی فقط با
/// زدن «ثبت فاکتور» انجام می‌شود؛ مکث دوثانیه‌ای فقط مرحله/ردیف را
/// جلو می‌برد و فاکتور را ذخیره نمی‌کند.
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
    this.recognizerOverride,
    this.onChromeVisibilityChanged,
  });

  final Future<void> Function(ParsedInvoiceDraft draft) onSave;
  final void Function(ParsedInvoiceDraft draft) onEditManual;
  final String initialTranscript;
  final bool autoParseOnInit;

  /// فقط برای پیش‌نمایش/اسکرین‌شات تست؛ در اپ همیشه نادرست است.
  final bool initiallyRecording;

  /// فقط برای پیش‌نمایش/اسکرین‌شات تست.
  final String? tinyAsrStatusOverride;
  final double? tinyAsrProgressOverride;

  /// فقط برای تست نشست‌های ضبط؛ در اپ recognizer واقعی ساخته می‌شود.
  final VoiceRecognizerContract? recognizerOverride;

  /// اسکرول رو به پایین بخش هوش مصنوعی: تب‌ها/اپ‌بار/ناوبری پایین
  /// پنهان و با اسکرول رو به بالا دوباره ظاهر می‌شوند.
  final ValueChanged<bool>? onChromeVisibilityChanged;

  @override
  State<VoiceInvoicePanel> createState() => _VoiceInvoicePanelState();
}

class _VoiceInvoicePanelState extends State<VoiceInvoicePanel> {
  late final VoiceRecognizerContract _recognizer =
      widget.recognizerOverride ?? VoiceRecognizer();

  /// متن بخش جاری (مشتری یا ردیف جاری) در فیلد پایین صفحه.
  final _transcript = TextEditingController();
  final _customer = TextEditingController();
  final _discountPercent = TextEditingController(text: '0');
  final _taxPercent = TextEditingController(text: '0');
  final _settlementDays = TextEditingController();
  final _level = ValueNotifier<double>(0);
  final _scrollController = ScrollController();
  final _currentRowKey = GlobalKey();

  _VoiceStage _stage = _VoiceStage.customer;
  final List<_EditableItem> _registered = [];
  late _EditableItem _current = _EditableItem.empty('عدد');
  BizCustomer? _matchedCustomer;

  bool _recording = false;
  bool _stoppingRecording = false;
  int _nextVoiceSession = 0;
  int? _activeVoiceSession;
  _VoiceStage? _activeVoiceStage;
  Future<void>? _stopVoiceFuture;
  bool _parsing = false;
  bool _saving = false;
  bool _priceMissing = false;
  int _elapsedSeconds = 0;
  double _swipeDy = 0;
  bool _swiping = false;
  bool _rowPointerActive = false;
  double? _swipeStartY;

  /// کشیدن ردیف به بالا باید کمی بیشتر از قبل باشد تا ردیف بعدی
  /// با یک حرکت کوتاه و اتفاقی ساخته نشود.
  static const double _rowSwipeThreshold = 72;
  static const double _rowSwipeMax = 150;
  String? _error;
  String? _sourceLabel;
  String _tinyStatus = 'checking';
  double? _tinyProgress;
  bool _tinyCardVisible = true;
  bool _tinyFading = false;
  num _discountAmount = 0;

  Timer? _timer;
  Timer? _levelFallbackTimer;
  Timer? _levelCheckTimer;
  Timer? _liveParseTimer;
  Timer? _autoTimer;
  DateTime _lastTimerReset = DateTime.fromMillisecondsSinceEpoch(0);
  bool _chromeHidden = false;
  double _lastScrollOffset = 0;
  double _scrollAccum = 0;

  /// متن تجمعی recognizer تا پایان بخش قبلی؛ بخش جاری از آن جدا می‌شود
  /// تا ردیف ثبت‌شده دوباره تجزیه نشود.
  String _consumedRecognizerText = '';
  final List<String> _allSegments = [];

  bool get _reduceMotion =>
      MediaQuery.maybeOf(context)?.disableAnimations ?? false;
  bool get _hasAnyItem => _registered.isNotEmpty || _current.hasAnyData;
  int get _currentRowNumber => _registered.length + 1;

  @override
  void initState() {
    super.initState();
    _transcript.text = widget.initialTranscript;
    if (widget.initiallyRecording) {
      _recording = true;
      _elapsedSeconds = 12;
      _level.value = .72;
      _startTimers(simulatedLevel: true);
    }
    if (widget.tinyAsrStatusOverride != null) {
      _tinyStatus = widget.tinyAsrStatusOverride!;
      _tinyProgress = widget.tinyAsrProgressOverride;
      if (_tinyStatus == 'downloaded' || _tinyStatus == 'ready') {
        _tinyCardVisible = false;
      }
    } else {
      _refreshTinyStatus();
    }
    if (widget.autoParseOnInit && _transcript.text.trim().isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _parseInitial());
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _levelFallbackTimer?.cancel();
    _levelCheckTimer?.cancel();
    _liveParseTimer?.cancel();
    _autoTimer?.cancel();
    _activeVoiceSession = null;
    _activeVoiceStage = null;
    if (_chromeHidden) widget.onChromeVisibilityChanged?.call(false);
    _scrollController.dispose();
    unawaited(_recognizer.stop());
    _level.dispose();
    _transcript.dispose();
    _customer.dispose();
    _discountPercent.dispose();
    _taxPercent.dispose();
    _settlementDays.dispose();
    _current.dispose();
    for (final item in _registered) {
      item.dispose();
    }
    super.dispose();
  }

  bool _onPanelScroll(ScrollNotification notification) {
    if (notification.depth != 0) return false;
    final metrics = notification.metrics;
    final offset = metrics.pixels;
    if (offset < 0 || offset > metrics.maxScrollExtent) {
      _lastScrollOffset = offset;
      return false;
    }
    if (offset <= 24) {
      _scrollAccum = 0;
      _setChromeHidden(false);
    } else {
      final delta = offset - _lastScrollOffset;
      _scrollAccum = (_scrollAccum == 0 || delta.sign == _scrollAccum.sign)
          ? _scrollAccum + delta
          : delta;
      if (_scrollAccum > 56) {
        _scrollAccum = 0;
        _setChromeHidden(true);
      } else if (_scrollAccum < -56) {
        _scrollAccum = 0;
        _setChromeHidden(false);
      }
    }
    _lastScrollOffset = offset;
    return false;
  }

  void _setChromeHidden(bool hidden) {
    if (_chromeHidden == hidden) return;
    _chromeHidden = hidden;
    widget.onChromeVisibilityChanged?.call(hidden);
  }

  void _startTimers({required bool simulatedLevel}) {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && _recording) setState(() => _elapsedSeconds++);
    });
    _levelFallbackTimer?.cancel();
    if (simulatedLevel) {
      var tick = 0;
      _levelFallbackTimer = Timer.periodic(const Duration(milliseconds: 140), (
        _,
      ) {
        if (!mounted || !_recording) return;
        tick++;
        // فقط ValueNotifier حلقه عوض می‌شود؛ کل پنل rebuild نمی‌شود.
        _level.value = (.42 + .38 * (tick % 5) / 4).clamp(0.0, 1.0);
      });
    }
  }

  Future<void> _refreshTinyStatus() async {
    final status = await _recognizer.tinyAsrStatus();
    if (!mounted) return;
    setState(() {
      _tinyStatus = status;
      if (status == 'downloaded' || status == 'ready') {
        _tinyCardVisible = false;
      }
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

  static String _normName(String value) => value
      .replaceAll('ي', 'ی')
      .replaceAll('ك', 'ک')
      .replaceAll('\u200c', ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();

  InventoryItem? _matchInventory(String name, BusinessSuiteProvider provider) {
    final spoken = _normName(name);
    if (spoken.isEmpty) return null;
    InventoryItem? contains;
    for (final product in provider.activeInventory) {
      final stored = _normName(product.name);
      if (stored == spoken) return product;
      if (contains == null &&
          (stored.contains(spoken) || spoken.contains(stored))) {
        contains = product;
      }
    }
    return contains;
  }

  /// قیمت گفته‌شده مقدم است؛ بدون قیمت، قیمت و واحد انبار می‌نشیند.
  void _applyInventory(_EditableItem row, BusinessSuiteProvider provider) {
    final product = _matchInventory(row.name.text, provider);
    if (product == null) {
      row.inventoryItemId = null;
      return;
    }
    row.inventoryItemId = product.id;
    if (!row.priceTouched && parseAmount(row.price.text) <= 0) {
      row.price.text = groupedAmountText(amountText(product.salePrice));
      row.unit = product.unit;
    }
  }

  ParsedInvoiceDraft _withInventoryPrices(
    ParsedInvoiceDraft draft,
    BusinessSuiteProvider provider,
  ) {
    draft.items = [
      for (final item in draft.items)
        if (_matchInventory(item.name, provider) case final product?)
          item.copyWith(
            unitPrice: item.unitPrice > 0 ? item.unitPrice : product.salePrice,
            unit: item.unit == 'عدد' ? product.unit : item.unit,
            inventoryItemId: product.id,
          )
        else
          item,
    ];
    return draft;
  }

  BizCustomer? _matchCustomer(String spoken, BusinessSuiteProvider provider) {
    final digits = FaNum.toLatin(spoken).replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.length >= 7) {
      for (final c in provider.customers) {
        for (final phone in [c.phone, c.phone2]) {
          final stored = FaNum.toLatin(phone).replaceAll(RegExp(r'[^0-9]'), '');
          if (stored.isNotEmpty &&
              (stored.endsWith(digits) || digits.endsWith(stored))) {
            return c;
          }
        }
      }
    }
    var name = _normName(spoken);
    for (final title in ['آقای ', 'خانم ', 'جناب ']) {
      if (name.startsWith(title)) name = name.substring(title.length).trim();
    }
    if (name.length < 2) return null;
    BizCustomer? contains;
    for (final c in provider.customers) {
      final stored = _normName(c.name);
      if (stored == name) return c;
      if (contains == null &&
          name.length >= 3 &&
          (stored.contains(name) || name.contains(stored))) {
        contains = c;
      }
    }
    return contains;
  }

  void _setCustomer(String spoken, BusinessSuiteProvider provider) {
    final clean = spoken.trim();
    if (clean.isEmpty) return;
    _matchedCustomer = _matchCustomer(clean, provider);
    final shown = _matchedCustomer?.name ?? clean;
    if (_customer.text != shown) {
      _customer.value = TextEditingValue(
        text: shown,
        selection: TextSelection.collapsed(offset: shown.length),
      );
    }
  }

  String _customerNameFromSegment(String segment) {
    var text = segment.trim();
    for (final prefix in ['برای ', 'مشتری ', 'اسم مشتری ', 'نام مشتری ']) {
      if (text.startsWith(prefix)) text = text.substring(prefix.length).trim();
    }
    return text;
  }

  void _applyParsedItem(
    InvoiceItem parsed,
    BusinessSuiteProvider provider, {
    required bool preserveManualPrice,
  }) {
    final manualPrice = preserveManualPrice && _current.priceTouched
        ? _current.price.text
        : null;
    _current.name.text = parsed.name;
    _current.qty.text = amountText(parsed.qty);
    _current.unit = parsed.unit;
    _current.inventoryItemId = parsed.inventoryItemId;
    if (manualPrice != null && manualPrice.trim().isNotEmpty) {
      _current.price.text = manualPrice;
    } else {
      _current.price.text = parsed.unitPrice == 0
          ? ''
          : groupedAmountText(amountText(parsed.unitPrice));
      _current.priceTouched = false;
    }
    _applyInventory(_current, provider);
    _priceMissing =
        _current.name.text.trim().isNotEmpty &&
        parseAmount(_current.price.text) <= 0;
  }

  void _applyDraft(
    ParsedInvoiceDraft draft,
    BusinessSuiteProvider provider, {
    _VoiceScope scope = _VoiceScope.unrestricted,
  }) {
    final withInventory = _withInventoryPrices(draft, provider);
    setState(() {
      _sourceLabel = withInventory.sourceLabel;
      if (scope != _VoiceScope.singleRow &&
          withInventory.customerName.isNotEmpty) {
        _setCustomer(withInventory.customerName, provider);
      }
      if (scope == _VoiceScope.unrestricted) {
        _discountPercent.text = amountText(withInventory.discountPercent);
        _discountAmount = withInventory.discountAmount;
        _taxPercent.text = amountText(withInventory.taxPercent);
        _settlementDays.text = withInventory.settlementDays?.toString() ?? '';
      }

      if (scope == _VoiceScope.customerOnly) {
        // ویس مشتری فقط مشتری را پر می‌کند؛ اگر در همان گفته قلمی هم
        // آمده باشد، وارد ردیف محصول نمی‌شود و برای محصول ویس جدا لازم است.
      } else if (scope == _VoiceScope.singleRow) {
        // هر محصول فقط یک ویس جدا دارد: از یک نشست فقط اولین قلم،
        // آن هم فقط در ردیف جاری، اعمال می‌شود.
        if (withInventory.items.isNotEmpty) {
          _applyParsedItem(
            withInventory.items.first,
            provider,
            preserveManualPrice: true,
          );
          _stage = _VoiceStage.row;
        }
      } else if (withInventory.items.isNotEmpty) {
        // متن تایپی/اولیه می‌تواند چند قلم داشته باشد؛ کامل‌های قبلی
        // ثبت و آخری ردیف جاری است. این مسیر ویس مرحله‌ای نیست.
        for (final item in withInventory.items.take(
          withInventory.items.length - 1,
        )) {
          final row = _EditableItem(item);
          _applyInventory(row, provider);
          if (row.isComplete) {
            _registered.add(row);
          } else {
            row.dispose();
          }
        }
        _applyParsedItem(
          withInventory.items.last,
          provider,
          preserveManualPrice: true,
        );
        _stage = _VoiceStage.row;
      } else if (_stage == _VoiceStage.customer &&
          _customer.text.trim().isNotEmpty) {
        // مشتری فقط گفته شده؛ در همان مرحله می‌مانیم تا مکث/تأیید.
      }
    });
    _scheduleAuto();
    _scrollToCurrent();
  }

  Future<void> _parseInitial() async {
    final text = _transcript.text.trim();
    if (text.isEmpty) return;
    final provider = context.read<BusinessSuiteProvider>();
    final draft =
        AiService.parseInvoiceLivePartial(text) ??
        await AiService.parseInvoice(
          transcript: text,
          settings: provider.aiSettings,
          apiKey: provider.aiSettings.enabled
              ? await provider.readApiKey()
              : null,
        );
    if (!mounted) return;
    if (draft == null) {
      setState(() => _setCustomer(_customerNameFromSegment(text), provider));
      _scheduleAuto();
      return;
    }
    _applyDraft(draft, provider);
  }

  void _scheduleLiveFill({int? voiceSession}) {
    _liveParseTimer?.cancel();
    _autoTimer?.cancel();
    _liveParseTimer = Timer(const Duration(milliseconds: 180), () {
      if (!mounted) return;
      // نتیجهٔ دیررس نشست قبلی نباید مرحلهٔ بعدی را پر کند.
      if (voiceSession != null && voiceSession != _activeVoiceSession) return;
      final segment = _transcript.text.trim();
      if (segment.isEmpty) return;
      final provider = context.read<BusinessSuiteProvider>();
      final draft = AiService.parseInvoiceLivePartial(segment);
      final voiceStage = (voiceSession ?? _activeVoiceSession) == null
          ? null
          : _activeVoiceStage;
      if (voiceStage == _VoiceStage.customer) {
        setState(() {
          if (draft != null && draft.customerName.isNotEmpty) {
            _setCustomer(draft.customerName, provider);
          } else {
            _setCustomer(_customerNameFromSegment(segment), provider);
          }
        });
      } else if (voiceStage == _VoiceStage.row) {
        if (draft == null || draft.items.isEmpty) {
          // نام محصول تنها ممکن است هنوز قلم کامل نسازد؛ در فیلد متن
          // می‌ماند و با ادامهٔ همان ویس یا متن نهایی اعمال می‌شود.
          _scheduleAuto();
          return;
        }
        _applyDraft(draft, provider, scope: _VoiceScope.singleRow);
        return;
      } else if (draft == null) {
        if (_stage == _VoiceStage.customer) {
          setState(
            () => _setCustomer(_customerNameFromSegment(segment), provider),
          );
        }
      } else if (_stage == _VoiceStage.customer && draft.customerName.isEmpty) {
        setState(
          () => _setCustomer(_customerNameFromSegment(segment), provider),
        );
      } else {
        _applyDraft(draft, provider);
        return;
      }
      _scheduleAuto();
    });
  }

  /// مکث دوثانیه‌ای: مشتری کامل ← ردیف‌ها؛ ردیف کامل ← ثبت قلم و ردیف بعد.
  void _scheduleAuto() {
    _autoTimer?.cancel();
    if (_parsing || _saving) return;
    final ready =
        (_stage == _VoiceStage.customer && _customer.text.trim().isNotEmpty) ||
        (_stage == _VoiceStage.row && _current.isComplete);
    if (!ready) {
      if (_stage == _VoiceStage.row &&
          _current.name.text.trim().isNotEmpty &&
          parseAmount(_current.price.text) <= 0 &&
          !_recording) {
        _priceMissing = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _current.priceFocus.requestFocus();
        });
      }
      return;
    }
    _autoTimer = Timer(const Duration(seconds: 2), () {
      if (!mounted || _parsing || _saving) return;
      // مکث کامل شد: اول ویس همین مرحله استوپ و متن نهاییش اعمال
      // می‌شود، بعد مرحله جلو می‌رود و میکروفون خاموش می‌ماند.
      if (_stage == _VoiceStage.customer) {
        unawaited(_confirmCustomer());
      } else if (_current.isComplete) {
        unawaited(_registerCurrentRow());
      }
    });
  }

  void _onEdited() {
    _autoTimer?.cancel();
    _error = null;
    _scheduleAuto();
  }

  void _finishSegment() {
    final segment = _transcript.text.trim();
    if (segment.isNotEmpty) _allSegments.add(segment);
    _transcript.clear();
  }

  Future<void> _confirmCustomer() async {
    _autoTimer?.cancel();
    // مشتری دریافت شد: ویس مشتری همین‌جا تمام می‌شود و به ردیف
    // محصول ادامه پیدا نمی‌کند؛ برای محصول باید دوباره میکروفون زده شود.
    await _stopVoiceSession();
    if (!mounted) return;
    if (_customer.text.trim().isEmpty) {
      setState(() => _error = 'اول اسم مشتری را بگویید یا بنویسید.');
      return;
    }
    _autoTimer?.cancel();
    final provider = context.read<BusinessSuiteProvider>();
    setState(() {
      _matchedCustomer = _matchCustomer(_customer.text, provider);
      if (_matchedCustomer != null) _customer.text = _matchedCustomer!.name;
      _stage = _VoiceStage.row;
      _error = null;
    });
    _finishSegment();
    HapticFeedback.selectionClick();
    _scrollToCurrent();
  }

  Future<bool> _registerCurrentRow() async {
    _autoTimer?.cancel();
    // هر محصول یک ویس جدا: پیش از ساخت ردیف بعدی، ضبط همین محصول
    // استوپ و متن نهاییش فقط روی همین ردیف اعمال می‌شود.
    await _stopVoiceSession();
    if (!mounted) return false;
    final provider = context.read<BusinessSuiteProvider>();
    _applyInventory(_current, provider);
    if (!_current.isComplete) {
      setState(() {
        _priceMissing = parseAmount(_current.price.text) <= 0;
        _error = _priceMissing
            ? 'قیمت این قلم گفته نشده و در انبار هم پیدا نشد؛ قیمت را بنویسید.'
            : 'نام، قیمت، تعداد و واحد ردیف را کامل کنید.';
        _swipeDy = 0;
      });
      if (_priceMissing) _current.priceFocus.requestFocus();
      return false;
    }
    _autoTimer?.cancel();
    setState(() {
      _registered.add(_current);
      _current = _EditableItem.empty(provider.defaultUnit);
      _stage = _VoiceStage.row;
      _priceMissing = false;
      _swipeDy = 0;
      _swiping = false;
      _error = null;
    });
    _finishSegment();
    HapticFeedback.selectionClick();
    _scrollToCurrent();
    return true;
  }

  Future<void> _clearCurrentStage() async {
    _autoTimer?.cancel();
    _liveParseTimer?.cancel();
    // پاک‌کردن مرحله یعنی پایان ویس همان مرحله؛ متن نهایی دور ریخته
    // می‌شود و به مرحلهٔ بعد نمی‌رود.
    await _stopVoiceSession(parseFinal: false);
    if (!mounted) return;
    final provider = context.read<BusinessSuiteProvider>();
    setState(() {
      _error = null;
      _transcript.clear();
      if (_stage == _VoiceStage.customer) {
        _customer.clear();
        _matchedCustomer = null;
      } else {
        _current.dispose();
        _current = _EditableItem.empty(provider.defaultUnit);
        _priceMissing = false;
        _swipeDy = 0;
      }
    });
    HapticFeedback.selectionClick();
  }

  void _scrollToCurrent() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = _currentRowKey.currentContext;
      if (ctx != null && mounted) {
        Scrollable.ensureVisible(
          ctx,
          alignment: .18,
          duration: _reduceMotion
              ? Duration.zero
              : const Duration(milliseconds: 450),
          curve: Curves.easeOutCubic,
        );
      }
    });
  }

  String _segmentFromRecognizer(String cumulative) {
    if (_consumedRecognizerText.isNotEmpty &&
        cumulative.startsWith(_consumedRecognizerText)) {
      return cumulative.substring(_consumedRecognizerText.length).trim();
    }
    return cumulative.trim();
  }

  Future<void> _toggleRecording() async {
    if (_stoppingRecording || _parsing) return;
    if (_recording) {
      HapticFeedback.mediumImpact();
      await _stopVoiceSession();
      return;
    }

    // هر مرحله/محصول فقط با زدن دوبارهٔ میکروفون ویس تازه می‌گیرد؛
    // هیچ نشست قبلی خودکار به مرحلهٔ بعد ادامه پیدا نمی‌کند.
    HapticFeedback.mediumImpact();
    _autoTimer?.cancel();
    _liveParseTimer?.cancel();
    final session = ++_nextVoiceSession;
    final sessionStage = _stage;
    setState(() {
      _error = null;
      _elapsedSeconds = 0;
      _level.value = 0;
      _consumedRecognizerText = '';
      _activeVoiceSession = session;
      _activeVoiceStage = sessionStage;
    });
    final started = await _recognizer.start(
      onResult: (transcript, isFinal) {
        // فقط نتیجهٔ همین نشست پذیرفته می‌شود؛ نتیجهٔ دیررس ویس
        // مشتری/محصول قبلی وارد مرحلهٔ بعدی نمی‌شود.
        if (!mounted || session != _activeVoiceSession) return;
        final segment = _segmentFromRecognizer(transcript);
        _transcript.value = TextEditingValue(
          text: segment,
          selection: TextSelection.collapsed(offset: segment.length),
        );
        if (!_stoppingRecording) {
          _autoTimer?.cancel();
          _scheduleLiveFill(voiceSession: session);
        }
      },
      onLevel: (level) {
        if (!mounted || !_recording || session != _activeVoiceSession) return;
        _level.value = (_level.value * .55 + level * .45).clamp(0.0, 1.0);
        // صدای واقعی یعنی کاربر هنوز حرف می‌زند؛ مکث دوثانیه‌ای
        // از آخرین صدا دوباره شمرده می‌شود، نه اینکه حذف شود.
        final now = DateTime.now();
        if (level > .18 &&
            now.difference(_lastTimerReset).inMilliseconds > 500) {
          _lastTimerReset = now;
          _scheduleAuto();
        }
      },
      onError: (errorFa) {
        if (!mounted || session != _activeVoiceSession) return;
        _activeVoiceSession = null;
        _activeVoiceStage = null;
        setState(() {
          _error = errorFa;
          _recording = false;
          _level.value = 0;
        });
        _timer?.cancel();
        _levelFallbackTimer?.cancel();
        _levelCheckTimer?.cancel();
      },
    );
    if (!mounted) return;
    if (started && session == _activeVoiceSession) {
      setState(() => _recording = true);
      _startTimers(simulatedLevel: false);
      _levelCheckTimer?.cancel();
      _levelCheckTimer = Timer(const Duration(milliseconds: 900), () {
        if (mounted &&
            _recording &&
            session == _activeVoiceSession &&
            !_recognizer.levelIsReal) {
          _startTimers(simulatedLevel: true);
        }
      });
    } else if (session == _activeVoiceSession) {
      _activeVoiceSession = null;
      _activeVoiceStage = null;
      setState(() {
        _recording = false;
        _level.value = 0;
      });
    }
  }

  /// پایان قطعی ویس مرحلهٔ جاری.
  ///
  /// در طول [VoiceRecognizerContract.stop] متن نهایی همان نشست هنوز
  /// پذیرفته می‌شود؛ بعد نشست باطل، حلقه خاموش و متن فقط روی همان
  /// مشتری/ردیف اعمال می‌شود. مرحلهٔ بعد تا زدن میکروفون خاموش است.
  Future<void> _stopVoiceSession({bool parseFinal = true}) {
    final running = _stopVoiceFuture;
    if (running != null) return running;
    if (!_recording && _activeVoiceSession == null) {
      return Future<void>.value();
    }
    final future = _stopVoiceSessionInternal(parseFinal: parseFinal);
    _stopVoiceFuture = future;
    return future.whenComplete(() {
      if (identical(_stopVoiceFuture, future)) _stopVoiceFuture = null;
    });
  }

  Future<void> _stopVoiceSessionInternal({required bool parseFinal}) async {
    final session = _activeVoiceSession;
    final sessionStage = _activeVoiceStage ?? _stage;
    _autoTimer?.cancel();
    _liveParseTimer?.cancel();
    if (mounted) {
      setState(() {
        _stoppingRecording = true;
        _level.value = 0;
      });
    }
    try {
      await _recognizer.stop();
    } finally {
      _timer?.cancel();
      _levelFallbackTimer?.cancel();
      _levelCheckTimer?.cancel();
      if (session == _activeVoiceSession) {
        _activeVoiceSession = null;
        _activeVoiceStage = null;
      }
      if (mounted) {
        setState(() {
          _recording = false;
          _stoppingRecording = false;
          _level.value = 0;
        });
      } else {
        _recording = false;
        _stoppingRecording = false;
      }
    }
    if (!mounted || !parseFinal) return;

    final segment = _transcript.text.trim();
    if (segment.isEmpty) {
      if (sessionStage == _VoiceStage.customer && _customer.text.isEmpty) {
        setState(
          () => _error =
              'متنی از صدا ساخته نشد؛ نزدیک میکروفون صحبت کنید و اگر کتابخانهٔ تبدیل ویس به متن را دانلود نکرده‌اید، اول آن را دانلود کنید.',
        );
      }
      _scheduleAuto();
      return;
    }
    await _parseSegmentFinal(segment, sessionStage: sessionStage);
  }

  Future<void> _parseSegmentFinal(
    String segment, {
    required _VoiceStage sessionStage,
  }) async {
    if (_parsing) return;
    final provider = context.read<BusinessSuiteProvider>();
    setState(() {
      _parsing = true;
      _error = null;
    });
    var draft = await AiService.parseInvoice(
      transcript: segment,
      settings: provider.aiSettings,
      apiKey: provider.aiSettings.enabled ? await provider.readApiKey() : null,
    );
    draft ??= AiService.parseInvoiceLivePartial(segment);
    if (!mounted) return;
    setState(() => _parsing = false);
    if (sessionStage == _VoiceStage.customer) {
      setState(() {
        if (draft != null && draft.customerName.isNotEmpty) {
          _setCustomer(draft.customerName, provider);
        } else {
          _setCustomer(_customerNameFromSegment(segment), provider);
        }
      });
      _scheduleAuto();
      return;
    }
    if (draft == null || draft.items.isEmpty) {
      setState(
        () => _error =
            'از این متن قلمی ساخته نشد؛ مثلاً بگویید: «۲ عدد دریل شارژی تسکو، پنج میلیون تومان».',
      );
      return;
    }
    _applyDraft(draft, provider, scope: _VoiceScope.singleRow);
  }

  ParsedInvoiceDraft _currentDraft({bool includeCurrent = true}) {
    final items = [
      ..._registered.map((i) => i.toItem()),
      if (includeCurrent && _current.isComplete) _current.toItem(),
    ];
    final transcript = [
      ..._allSegments,
      if (_transcript.text.trim().isNotEmpty) _transcript.text.trim(),
    ].join(' ');
    return ParsedInvoiceDraft(
      customerName: _customer.text.trim(),
      items: items,
      discountPercent: parseAmount(_discountPercent.text),
      discountAmount: _discountAmount,
      taxPercent: parseAmount(_taxPercent.text),
      settlementDays: int.tryParse(FaNum.toLatin(_settlementDays.text).trim()),
      sourceLabel: _sourceLabel ?? 'تجزیه محلی',
      transcript: transcript,
    );
  }

  Future<void> _saveFinal() async {
    if (_saving) return;
    _autoTimer?.cancel();
    // ثبت نهایی هم ویس مرحلهٔ جاری را اول تمام می‌کند تا متن نهایی
    // همان محصول پیش از ذخیره اعمال شود و ضبط ادامه پیدا نکند.
    await _stopVoiceSession();
    if (!mounted) return;
    _autoTimer?.cancel();
    if (_current.isComplete) {
      if (!await _registerCurrentRow()) return;
    }
    if (_registered.isEmpty) {
      setState(() => _error = 'اول حداقل یک قلم کامل ثبت کنید.');
      if (_current.name.text.trim().isNotEmpty &&
          parseAmount(_current.price.text) <= 0) {
        setState(() => _priceMissing = true);
        _current.priceFocus.requestFocus();
      }
      return;
    }
    if (_current.hasAnyData && !_current.isComplete) {
      setState(() {
        _priceMissing = parseAmount(_current.price.text) <= 0;
        _error =
            'ردیف جاری کامل نیست؛ کاملش کنید یا با دکمهٔ دوباره از اول شروع کنید.';
      });
      if (_priceMissing) _current.priceFocus.requestFocus();
      return;
    }
    setState(() => _saving = true);
    await widget.onSave(_currentDraft(includeCurrent: false));
    if (mounted) setState(() => _saving = false);
  }

  String get _timerText {
    final m = (_elapsedSeconds ~/ 60).toString().padLeft(2, '0');
    final s = (_elapsedSeconds % 60).toString().padLeft(2, '0');
    return FaNum.convert('$m:$s');
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<BusinessSuiteProvider>();
    final pal = context.pal;
    return ColoredBox(
      color: pal.background,
      child: Column(
        children: [
          Expanded(
            child: NotificationListener<ScrollNotification>(
              onNotification: _onPanelScroll,
              child: ListView(
                key: const ValueKey('voice-panel-scroll'),
                controller: _scrollController,
                // اسکرول صفحه آزاد است؛ فقط وقتی انگشت روی کارت ردیف
                // کامل می‌نشیند، اسکرول قفل و کشیدن ردیف فعال می‌شود.
                physics: _rowPointerActive
                    ? const NeverScrollableScrollPhysics()
                    : null,
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 18),
                children: [
                  if (_tinyCardVisible &&
                      _tinyStatus != 'unsupported' &&
                      (_recognizer.tinyAsrSupported ||
                          widget.tinyAsrStatusOverride != null)) ...[
                    _tinyAsrCard(),
                    const SizedBox(height: 14),
                  ],
                  AnimatedSize(
                    duration: _reduceMotion
                        ? Duration.zero
                        : const Duration(milliseconds: 420),
                    curve: Curves.easeOutCubic,
                    alignment: Alignment.topCenter,
                    clipBehavior: Clip.none,
                    child: _stage == _VoiceStage.customer
                        ? _customerStage(provider)
                        : _rowStage(provider),
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: pal.dangerSoft,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: pal.danger.withValues(alpha: .45),
                        ),
                      ),
                      child: Text(
                        _error!,
                        style: vazir(12.5, pal.danger, weight: FontWeight.w700),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          _voiceRingSheet(provider),
          _bottomBar(provider),
        ],
      ),
    );
  }

  /// با زدن میکروفون، Voice Ring کوچک‌تر از مرجع (۱۵۶) مثل یک شیت
  /// جمع‌وجور بالای نوار پایین بالا می‌آید؛ فیلدهای مرحله بالای آن
  /// دیده می‌شوند و با پایان ویس همان مرحله خودش جمع می‌شود.
  Widget _voiceRingSheet(BusinessSuiteProvider provider) {
    final pal = context.pal;
    final visible = _recording || _stoppingRecording || _parsing;
    final ringState = _parsing || _stoppingRecording
        ? VoiceRingState.processing
        : VoiceRingState.listening;
    final title = _stage == _VoiceStage.customer
        ? 'اسم مشتریت چیه؟'
        : 'ردیف ${FaNum.ofInt(_currentRowNumber)}';
    final example = _stage == _VoiceStage.customer
        ? 'مثلاً آقای سعیدی'
        : 'مثلاً ۲ عدد دریل شارژی تسکو';
    return AnimatedSize(
      duration: _reduceMotion
          ? Duration.zero
          : const Duration(milliseconds: 380),
      curve: Curves.easeOutCubic,
      alignment: Alignment.bottomCenter,
      child: !visible
          ? const SizedBox(width: double.infinity, height: 0)
          : AnimatedOpacity(
              opacity: 1,
              duration: const Duration(milliseconds: 240),
              child: Container(
                key: const ValueKey('voice-ring-sheet'),
                margin: const EdgeInsets.fromLTRB(14, 8, 14, 4),
                padding: const EdgeInsets.fromLTRB(14, 10, 14, 14),
                decoration: BoxDecoration(
                  color: pal.isDark
                      ? BizColors.black.withValues(alpha: .94)
                      : Colors.white.withValues(alpha: .94),
                  borderRadius: BorderRadius.circular(28),
                  border: Border.all(
                    color: BizColors.lime.withValues(alpha: .45),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: .16),
                      blurRadius: 24,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            title,
                            style: vazir(
                              15,
                              pal.textPrimary,
                              weight: FontWeight.w800,
                            ),
                          ),
                        ),
                        IconButton(
                          key: const ValueKey('voice-ring-close'),
                          tooltip: 'بستن',
                          onPressed: _stoppingRecording || _parsing
                              ? null
                              : () => unawaited(_stopVoiceSession()),
                          icon: HugeIcon(
                            icon: HugeIcons.strokeRoundedCancel01,
                            size: 20,
                            color: pal.textSecondary,
                          ),
                        ),
                      ],
                    ),
                    Row(
                      children: [
                        GestureDetector(
                          key: const ValueKey('voice-ring-overlay-button'),
                          onTap: _stoppingRecording || _parsing
                              ? null
                              : () => unawaited(_stopVoiceSession()),
                          child: VoiceRing(
                            key: const ValueKey('voice-ring-overlay'),
                            state: ringState,
                            level: _level,
                            size: 156,
                            dark: pal.isDark,
                            child: Container(
                              width: 72,
                              height: 72,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: pal.isDark
                                    ? BizColors.black
                                    : BizColors.lime,
                                border: Border.all(
                                  color: pal.isDark
                                      ? BizColors.lime.withValues(alpha: .65)
                                      : BizColors.limeDeep,
                                ),
                              ),
                              child: _stoppingRecording || _parsing
                                  ? HugeIcon(
                                      icon: HugeIcons.strokeRoundedMic01,
                                      size: 30,
                                      color: pal.isDark
                                          ? BizColors.lime
                                          : BizColors.onLime,
                                    )
                                  : Container(
                                      width: 22,
                                      height: 22,
                                      decoration: BoxDecoration(
                                        color: pal.isDark
                                            ? BizColors.lime
                                            : BizColors.onLime,
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                    ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(
                                example,
                                style: vazir(
                                  12,
                                  pal.textMuted,
                                  weight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 8),
                              ValueListenableBuilder<TextEditingValue>(
                                valueListenable: _transcript,
                                builder: (context, value, _) => Text(
                                  value.text.trim().isEmpty
                                      ? (_parsing || _stoppingRecording
                                            ? 'در حال پردازش…'
                                            : 'در حال شنیدن…')
                                      : value.text.trim(),
                                  key: const ValueKey('voice-ring-transcript'),
                                  maxLines: 3,
                                  overflow: TextOverflow.ellipsis,
                                  style: vazir(
                                    14,
                                    pal.textPrimary,
                                    weight: FontWeight.w800,
                                    height: 1.6,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                _parsing || _stoppingRecording
                                    ? 'در حال پردازش…'
                                    : 'در حال شنیدن…  $_timerText',
                                style: vazir(
                                  11.5,
                                  pal.textMuted,
                                  weight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
    );
  }

  Widget _customerStage(BusinessSuiteProvider provider) {
    final pal = context.pal;
    return Column(
      key: const ValueKey('voice-stage-customer'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 18),
        Text(
          'اسم مشتریت چیه؟',
          style: lalezar(34, pal.textPrimary, height: 1.25),
        ),
        const SizedBox(height: 6),
        Text(
          'مثلاً آقای سعیدی',
          style: vazir(14, pal.textMuted, weight: FontWeight.w600),
        ),
        const SizedBox(height: 22),
        _field(
          controller: _customer,
          label: 'نام مشتری',
          hint: 'نام مشتری را بگویید یا بنویسید',
          onChanged: (_) {
            _matchedCustomer = _matchCustomer(_customer.text, provider);
            _onEdited();
          },
        ),
        if (_customer.text.trim().isNotEmpty) ...[
          const SizedBox(height: 10),
          _customerMatchChip(provider),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  key: const ValueKey('voice-customer-confirm'),
                  onPressed: () => unawaited(_confirmCustomer()),
                  style: FilledButton.styleFrom(
                    backgroundColor: BizColors.lime,
                    foregroundColor: BizColors.onLime,
                    padding: const EdgeInsets.symmetric(vertical: 15),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18),
                    ),
                  ),
                  icon: const HugeIcon(
                    icon: HugeIcons.strokeRoundedTick02,
                    size: 19,
                    color: BizColors.onLime,
                  ),
                  label: Text(
                    'تأیید',
                    style: vazir(14, BizColors.onLime, weight: FontWeight.w800),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              _redoButton(),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'اگر کاری نکنی، بعد از ۲ ثانیه خودش می‌ره سراغ ردیف‌ها.',
            textAlign: TextAlign.center,
            style: vazir(11.5, pal.textMuted),
          ),
        ],
      ],
    );
  }

  Widget _rowStage(BusinessSuiteProvider provider) {
    final pal = context.pal;
    final draft = _currentDraft();
    return Column(
      key: const ValueKey('voice-stage-row'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _customerSummary(provider),
        if (_registered.isNotEmpty) ...[
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: Text(
                  'اقلام ثبت‌شده',
                  style: vazir(14, pal.textPrimary, weight: FontWeight.w800),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                decoration: BoxDecoration(
                  color: BizColors.lime,
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Text(
                  FaNum.ofInt(_registered.length),
                  style: vazir(11, BizColors.onLime, weight: FontWeight.w800),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          for (var i = 0; i < _registered.length; i++) ...[
            _registeredItemCard(provider, i),
            const SizedBox(height: 8),
          ],
        ],
        const SizedBox(height: 14),
        Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
              decoration: BoxDecoration(
                color: BizColors.lime.withValues(alpha: pal.isDark ? .18 : .45),
                borderRadius: BorderRadius.circular(99),
                border: Border.all(color: BizColors.limeDeep),
              ),
              child: Text(
                'ردیف ${FaNum.ofInt(_currentRowNumber)}',
                style: vazir(
                  12,
                  pal.isDark ? BizColors.lime : BizColors.onLime,
                  weight: FontWeight.w800,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'مثلاً ۲ عدد دریل شارژی تسکو',
                style: vazir(12.5, pal.textMuted, weight: FontWeight.w600),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        _currentRowCard(provider),
        SizedBox(
          height: 62,
          child: _swipeDy <= -_rowSwipeThreshold
              ? Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Center(
                    child: IconButton.filled(
                      key: const ValueKey('voice-row-plus'),
                      tooltip: 'ثبت ردیف',
                      onPressed: () => unawaited(_registerCurrentRow()),
                      style: IconButton.styleFrom(
                        backgroundColor: BizColors.lime,
                        foregroundColor: BizColors.onLime,
                        fixedSize: const Size.square(52),
                      ),
                      icon: const HugeIcon(
                        icon: HugeIcons.strokeRoundedAdd01,
                        size: 26,
                        color: BizColors.onLime,
                      ),
                    ),
                  ),
                )
              : null,
        ),
        if (_current.isComplete)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              'به بالا بکشید، + را بزنید یا ۲ ثانیه صبر کنید.',
              textAlign: TextAlign.center,
              style: vazir(11.5, pal.textMuted),
            ),
          ),
        if (_hasAnyItem) ...[
          const SizedBox(height: 16),
          _totalsCard(provider, draft),
        ],
      ],
    );
  }

  Widget _customerSummary(BusinessSuiteProvider provider) {
    final pal = context.pal;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: _cardDecoration(pal),
      child: Row(
        children: [
          CircleAvatar(
            radius: 24,
            backgroundColor: BizColors.lime,
            child: const HugeIcon(
              icon: HugeIcons.strokeRoundedUser,
              size: 24,
              color: BizColors.onLime,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _customer.text.trim().isEmpty
                      ? 'فروش نقدی'
                      : _customer.text.trim(),
                  style: vazir(15, pal.textPrimary, weight: FontWeight.w800),
                ),
                const SizedBox(height: 3),
                _customerMatchChip(provider, compact: true),
              ],
            ),
          ),
          TextButton.icon(
            onPressed: () async {
              _autoTimer?.cancel();
              await _stopVoiceSession();
              if (!mounted) return;
              _autoTimer?.cancel();
              _finishSegment();
              setState(() => _stage = _VoiceStage.customer);
            },
            icon: const HugeIcon(
              icon: HugeIcons.strokeRoundedEdit02,
              size: 16,
              color: BizColors.limeDeep,
            ),
            label: Text(
              'ویرایش',
              style: vazir(12, BizColors.limeDeep, weight: FontWeight.w800),
            ),
          ),
        ],
      ),
    );
  }

  Widget _registeredItemCard(BusinessSuiteProvider provider, int index) {
    final pal = context.pal;
    final row = _registered[index];
    final item = row.toItem();
    return AnimatedSize(
      duration: _reduceMotion
          ? Duration.zero
          : const Duration(milliseconds: 360),
      curve: Curves.easeOutCubic,
      alignment: Alignment.topCenter,
      child: Container(
        key: ValueKey('voice-registered-item-${row.id}'),
        padding: const EdgeInsets.fromLTRB(12, 12, 14, 12),
        decoration: _cardDecoration(pal, highlighted: true),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: BizColors.lime.withValues(alpha: pal.isDark ? .16 : .35),
                borderRadius: BorderRadius.circular(15),
              ),
              child: HugeIcon(
                icon: HugeIcons.strokeRoundedPackage,
                size: 24,
                color: pal.isDark ? BizColors.lime : BizColors.onLime,
              ),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: vazir(14, pal.textPrimary, weight: FontWeight.w800),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '${FaNum.convert(amountText(item.qty))} ${item.unit} · ${Fmt.money(item.unitPrice)} · جمع ${Fmt.money(item.gross)}',
                    style: vazir(11.5, pal.textMuted),
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: 'ویرایش قلم',
              onPressed: () => unawaited(_editRegistered(provider, index)),
              icon: HugeIcon(
                icon: HugeIcons.strokeRoundedEdit02,
                size: 18,
                color: pal.textSecondary,
              ),
            ),
            IconButton(
              tooltip: 'حذف قلم',
              onPressed: () {
                _autoTimer?.cancel();
                setState(() => _registered.removeAt(index).dispose());
              },
              icon: HugeIcon(
                icon: HugeIcons.strokeRoundedDelete02,
                size: 18,
                color: pal.danger,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _editRegistered(
    BusinessSuiteProvider provider,
    int index,
  ) async {
    _autoTimer?.cancel();
    await _stopVoiceSession();
    if (!mounted || index >= _registered.length) return;
    _autoTimer?.cancel();
    if (_current.hasAnyData) {
      if (!_current.isComplete) {
        setState(
          () => _error =
              'اول ردیف جاری را کامل یا با دکمهٔ دوباره از اول شروع کنید.',
        );
        return;
      }
      _registered.add(_current);
    } else {
      _current.dispose();
    }
    _finishSegment();
    setState(() {
      _current = _registered.removeAt(index);
      _priceMissing = false;
      _error = null;
    });
    _scrollToCurrent();
  }

  void _swipeDown(PointerDownEvent event) {
    if (!_current.isComplete) return;
    _autoTimer?.cancel();
    FocusManager.instance.primaryFocus?.unfocus();
    _swipeStartY = event.position.dy;
    setState(() {
      _swiping = true;
      _rowPointerActive = true;
    });
  }

  void _swipeMove(PointerMoveEvent event) {
    if (!_current.isComplete || !_swiping || _swipeStartY == null) return;
    setState(() {
      _swipeDy = (event.position.dy - _swipeStartY!).clamp(-_rowSwipeMax, 0.0);
    });
  }

  void _swipeEnd() {
    if (!_current.isComplete) {
      if (_rowPointerActive) setState(() => _rowPointerActive = false);
      return;
    }
    final shouldRegister = _swipeDy <= -_rowSwipeThreshold;
    _swipeStartY = null;
    setState(() {
      _swiping = false;
      _rowPointerActive = false;
    });
    if (shouldRegister) {
      unawaited(_registerCurrentRow());
    } else {
      setState(() => _swipeDy = 0);
      _scheduleAuto();
    }
  }

  Widget _currentRowCard(BusinessSuiteProvider provider) {
    final pal = context.pal;
    return Listener(
      key: const ValueKey('voice-current-row'),
      behavior: HitTestBehavior.opaque,
      onPointerDown: _swipeDown,
      onPointerMove: _swipeMove,
      onPointerUp: (_) => _swipeEnd(),
      onPointerCancel: (_) => _swipeEnd(),
      child: AnimatedContainer(
        key: _currentRowKey,
        duration: _swiping || _reduceMotion
            ? Duration.zero
            : const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
        transform: Matrix4.translationValues(0, _swipeDy, 0),
        padding: const EdgeInsets.all(14),
        decoration: _cardDecoration(
          pal,
          highlighted: _current.isComplete || _swipeDy < -8,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              key: const ValueKey('voice-row-drag-handle'),
              height: 30,
              child: Center(
                child: Container(
                  width: 52,
                  height: 6,
                  decoration: BoxDecoration(
                    color: pal.borderStrong,
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 4),
            _field(
              controller: _current.name,
              focusNode: _current.nameFocus,
              label: 'محصول',
              hint: 'نام محصول',
              onChanged: (_) {
                _applyInventory(_current, provider);
                _priceMissing =
                    _current.name.text.trim().isNotEmpty &&
                    parseAmount(_current.price.text) <= 0;
                _onEdited();
              },
            ),
            const SizedBox(height: 10),
            _field(
              controller: _current.price,
              focusNode: _current.priceFocus,
              label: 'قیمت واحد (تومان)',
              hint: 'قیمت',
              keyboard: const TextInputType.numberWithOptions(decimal: true),
              textAlign: TextAlign.center,
              money: true,
              highlighted: _priceMissing,
              onChanged: (_) {
                _current.priceTouched = true;
                _priceMissing = parseAmount(_current.price.text) <= 0;
                _onEdited();
              },
            ),
            if (_priceMissing) ...[
              const SizedBox(height: 6),
              Text(
                'قیمت این قلم را بگویید یا بنویسید.',
                style: vazir(11.5, pal.danger, weight: FontWeight.w700),
              ),
            ],
            const SizedBox(height: 10),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: _field(
                    controller: _current.qty,
                    focusNode: _current.qtyFocus,
                    label: 'تعداد',
                    keyboard: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    textAlign: TextAlign.center,
                    onChanged: (_) => _onEdited(),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(child: _unitDropdown(provider)),
              ],
            ),
            if (_current.hasAnyData) ...[
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'جمع ردیف',
                      style: vazir(12, pal.textMuted, weight: FontWeight.w700),
                    ),
                  ),
                  Text(
                    Fmt.money(_current.toItem().gross),
                    style: vazir(14, pal.textPrimary, weight: FontWeight.w800),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _totalsCard(BusinessSuiteProvider provider, ParsedInvoiceDraft draft) {
    final pal = context.pal;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: _cardDecoration(pal),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: _field(
                  controller: _discountPercent,
                  label: _discountAmount > 0
                      ? 'تخفیف ${Fmt.money(_discountAmount)}'
                      : 'تخفیف (٪)',
                  keyboard: TextInputType.number,
                  onChanged: (_) => _onEdited(),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _field(
                  controller: _taxPercent,
                  label: 'مالیات (٪)',
                  keyboard: TextInputType.number,
                  onChanged: (_) => _onEdited(),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _field(
                  controller: _settlementDays,
                  label: 'تسویه (روز)',
                  keyboard: TextInputType.number,
                  onChanged: (_) => _onEdited(),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Text(
                  'جمع قابل پرداخت',
                  style: vazir(13, pal.textPrimary, weight: FontWeight.w800),
                ),
              ),
              Text(
                Fmt.money(draft.grandTotal),
                style: lalezar(20, pal.textPrimary),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(
              onPressed: () => widget.onEditManual(_currentDraft()),
              icon: const HugeIcon(
                icon: HugeIcons.strokeRoundedEdit02,
                size: 16,
                color: BizColors.limeDeep,
              ),
              label: Text(
                'ویرایش دستی',
                style: vazir(12.5, BizColors.limeDeep, weight: FontWeight.w800),
              ),
            ),
          ),
        ],
      ),
    );
  }

  BoxDecoration _cardDecoration(AppPalette pal, {bool highlighted = false}) {
    return BoxDecoration(
      color: pal.surface,
      borderRadius: BorderRadius.circular(24),
      border: Border.all(
        color: highlighted
            ? BizColors.limeDeep.withValues(alpha: .75)
            : pal.border,
        width: highlighted ? 1.3 : 1,
      ),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withValues(alpha: pal.isDark ? .18 : .06),
          blurRadius: 18,
          offset: const Offset(0, 8),
        ),
      ],
    );
  }

  Widget _field({
    required TextEditingController controller,
    required String label,
    String? hint,
    List<List<dynamic>>? icon,
    FocusNode? focusNode,
    TextInputType? keyboard,
    TextAlign textAlign = TextAlign.start,
    bool money = false,
    bool highlighted = false,
    ValueChanged<String>? onChanged,
  }) {
    final pal = context.pal;
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(16),
      borderSide: BorderSide(
        color: highlighted ? pal.danger : pal.border,
        width: highlighted ? 1.5 : 1,
      ),
    );
    return TextField(
      controller: controller,
      focusNode: focusNode,
      keyboardType: keyboard,
      textAlign: textAlign,
      inputFormatters: money ? const [ThousandSeparatorFormatter()] : null,
      onChanged: (value) {
        onChanged?.call(value);
        if (mounted) setState(() {});
      },
      style: vazir(14, pal.textPrimary, weight: FontWeight.w700),
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        labelStyle: vazir(12, pal.textMuted),
        floatingLabelStyle: vazir(12, pal.textSecondary),
        hintStyle: vazir(13, pal.textMuted),
        prefixIcon: icon == null
            ? null
            : HugeIcon(icon: icon, size: 19, color: pal.textMuted),
        filled: true,
        fillColor: pal.surfaceAlt,
        constraints: const BoxConstraints(minHeight: 54),
        border: border,
        enabledBorder: border,
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(
            color: highlighted ? pal.danger : BizColors.limeDeep,
            width: 1.5,
          ),
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 13,
        ),
      ),
    );
  }

  Widget _unitDropdown(BusinessSuiteProvider provider) {
    final pal = context.pal;
    final units = provider.units.contains(_current.unit)
        ? provider.units
        : [_current.unit, ...provider.units];
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(16),
      borderSide: BorderSide(color: pal.border),
    );
    return DropdownButtonFormField<String>(
      key: ValueKey('voice-unit-${_current.id}-${_current.unit}'),
      initialValue: _current.unit,
      isExpanded: true,
      icon: HugeIcon(
        icon: HugeIcons.strokeRoundedArrowDown01,
        size: 18,
        color: pal.textMuted,
      ),
      style: vazir(14, pal.textPrimary, weight: FontWeight.w700),
      decoration: InputDecoration(
        labelText: 'واحد',
        labelStyle: vazir(12, pal.textMuted),
        filled: true,
        fillColor: pal.surfaceAlt,
        constraints: const BoxConstraints(minHeight: 54),
        border: border,
        enabledBorder: border,
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: BizColors.limeDeep, width: 1.5),
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 13,
        ),
      ),
      items: [
        for (final unit in units)
          DropdownMenuItem<String>(value: unit, child: Text(unit)),
      ],
      onChanged: (value) {
        if (value == null) return;
        setState(() => _current.unit = value);
        _onEdited();
      },
    );
  }

  Widget _customerMatchChip(
    BusinessSuiteProvider provider, {
    bool compact = false,
  }) {
    final pal = context.pal;
    final matched = _matchedCustomer;
    if (matched == null) {
      return Align(
        alignment: AlignmentDirectional.centerStart,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: pal.surfaceAlt,
            borderRadius: BorderRadius.circular(99),
          ),
          child: Text(
            'مشتری جدید',
            style: vazir(11, pal.textMuted, weight: FontWeight.w800),
          ),
        ),
      );
    }
    final history = provider.invoicesForCustomer(matched.id);
    final last = provider.customerLastVisit(matched.id);
    final parts = <String>[
      'مشتری موجود',
      if (matched.phone.trim().isNotEmpty) FaNum.convert(matched.phone.trim()),
      '${FaNum.ofInt(history.length)} فاکتور',
      if (!compact)
        'خرید ${Fmt.money(provider.customerTotalPurchased(matched.id))}',
      'مانده ${Fmt.money(provider.customerBalance(matched.id))}',
      if (last != null) 'آخرین ${Fmt.jalaliDate(last)}',
    ];
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
      decoration: BoxDecoration(
        color: BizColors.lime.withValues(alpha: pal.isDark ? .18 : .38),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Text(
        parts.join(' · '),
        style: vazir(
          11.5,
          pal.isDark ? BizColors.lime : BizColors.onLime,
          weight: FontWeight.w800,
        ),
      ),
    );
  }

  Widget _redoButton() {
    final pal = context.pal;
    return IconButton.outlined(
      key: const ValueKey('voice-redo'),
      tooltip: _stage == _VoiceStage.customer
          ? 'دوباره از اول مشتری'
          : 'دوباره از اول ردیف جاری',
      onPressed: () => unawaited(_clearCurrentStage()),
      style: IconButton.styleFrom(
        fixedSize: const Size.square(52),
        side: BorderSide(color: pal.border),
        backgroundColor: pal.surface,
      ),
      icon: HugeIcon(
        icon: HugeIcons.strokeRoundedRedo,
        size: 22,
        color: pal.isDark ? BizColors.lime : BizColors.limeDeep,
      ),
    );
  }

  Widget _bottomBar(BusinessSuiteProvider provider) {
    final pal = context.pal;
    final ringState = _parsing || _stoppingRecording
        ? VoiceRingState.processing
        : _recording
        ? VoiceRingState.listening
        : VoiceRingState.idle;
    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 18, 14, 12),
        decoration: BoxDecoration(
          color: pal.background.withValues(alpha: .96),
          border: Border(top: BorderSide(color: pal.border)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                _redoButton(),
                const SizedBox(width: 9),
                Expanded(
                  child: TextField(
                    key: const ValueKey('voice-bottom-text-field'),
                    controller: _transcript,
                    minLines: 1,
                    maxLines: 2,
                    onChanged: (_) {
                      _autoTimer?.cancel();
                      _scheduleLiveFill();
                    },
                    onSubmitted: (_) {
                      if (_stage == _VoiceStage.customer) {
                        unawaited(_confirmCustomer());
                      } else if (_current.isComplete) {
                        unawaited(_registerCurrentRow());
                      }
                    },
                    style: vazir(
                      13.5,
                      pal.textPrimary,
                      weight: FontWeight.w700,
                    ),
                    decoration: InputDecoration(
                      hintText: _stage == _VoiceStage.customer
                          ? 'بنویسید یا با صدا بگویید…'
                          : 'قلم را بنویسید یا با صدا بگویید…',
                      hintStyle: vazir(12.5, pal.textMuted),
                      filled: true,
                      fillColor: pal.surface,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(18),
                        borderSide: BorderSide(color: pal.border),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(18),
                        borderSide: BorderSide(color: pal.border),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(18),
                        borderSide: const BorderSide(
                          color: BizColors.limeDeep,
                          width: 1.5,
                        ),
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 13,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Semantics(
                  button: true,
                  label: _recording && !_stoppingRecording
                      ? 'توقف ضبط'
                      : 'شروع ضبط',
                  child: GestureDetector(
                    key: const ValueKey('voice-ring-button'),
                    onTap: _parsing || _stoppingRecording
                        ? null
                        : _toggleRecording,
                    child: VoiceRing(
                      state: ringState,
                      level: _level,
                      size: 82,
                      dark: pal.isDark,
                      child: Container(
                        width: 54,
                        height: 54,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: pal.isDark ? BizColors.black : BizColors.lime,
                          border: Border.all(
                            color: pal.isDark
                                ? BizColors.lime.withValues(alpha: .65)
                                : BizColors.limeDeep,
                          ),
                        ),
                        child: _recording && !_stoppingRecording
                            ? Container(
                                width: 18,
                                height: 18,
                                decoration: BoxDecoration(
                                  color: pal.isDark
                                      ? BizColors.lime
                                      : BizColors.onLime,
                                  borderRadius: BorderRadius.circular(5),
                                ),
                              )
                            : HugeIcon(
                                icon: HugeIcons.strokeRoundedMic01,
                                size: 27,
                                color: pal.isDark
                                    ? BizColors.lime
                                    : BizColors.onLime,
                              ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (_parsing || _stoppingRecording || _recording)
              const SizedBox(key: ValueKey('voice-status'), height: 10)
            else if (!_recognizer.supported)
              Text(
                'تشخیص گفتار اینجا در دسترس نیست؛ متن را بنویسید.',
                key: const ValueKey('voice-status'),
                style: vazir(11.5, pal.textMuted, weight: FontWeight.w700),
              )
            else
              const SizedBox(key: ValueKey('voice-status'), height: 10),
            if (_registered.isNotEmpty || _current.isComplete) ...[
              const SizedBox(height: 9),
              FilledButton.icon(
                key: const ValueKey('voice-final-save'),
                onPressed: _saving ? null : _saveFinal,
                style: FilledButton.styleFrom(
                  backgroundColor: BizColors.lime,
                  foregroundColor: BizColors.onLime,
                  minimumSize: const Size.fromHeight(52),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                  ),
                ),
                icon: const HugeIcon(
                  icon: HugeIcons.strokeRoundedTick02,
                  size: 20,
                  color: BizColors.onLime,
                ),
                label: Text(
                  _saving ? 'در حال ثبت…' : 'ثبت فاکتور',
                  style: vazir(14.5, BizColors.onLime, weight: FontWeight.w800),
                ),
              ),
            ],
          ],
        ),
      ),
    );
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
}
