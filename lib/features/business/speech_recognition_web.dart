import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'voice_recognizer_contract.dart';

/// تشخیص گفتار فارسی مرورگر (Web Speech API) + سطح واقعی صدای
/// میکروفون از AnalyserNode. اگر سطح صدا در دسترس نباشد،
/// [levelIsReal] نادرست می‌ماند و رابط کاربری سطح تخمینی را
/// فقط هنگام ضبط و با برچسب روشن نشان می‌دهد.
class VoiceRecognizer implements VoiceRecognizerContract {
  JSObject? _recognition;
  Timer? _restartTimer;
  bool _wantRecognition = false;
  int _restarts = 0;
  bool _levelIsReal = false;
  bool _usingTinyAsr = false;
  String _finalTranscript = '';

  JSObject? get _tinyBridge {
    if (!globalContext.hasProperty('DataDateTinyAsr'.toJS).toDart) return null;
    return globalContext.getProperty('DataDateTinyAsr'.toJS) as JSObject?;
  }

  @override
  bool get tinyAsrSupported => _tinyBridge != null;

  @override
  Future<String> tinyAsrStatus() async {
    final bridge = _tinyBridge;
    if (bridge == null) return 'unsupported';
    try {
      final promise = bridge.callMethod('status'.toJS) as JSPromise<JSString>;
      return (await promise.toDart).toDart;
    } catch (_) {
      return 'unsupported';
    }
  }

  @override
  Future<bool> downloadTinyAsr(
    void Function(double progress) onProgress,
  ) async {
    final bridge = _tinyBridge;
    if (bridge == null) return false;
    try {
      final promise =
          bridge.callMethodVarArgs('download'.toJS, [
                ((JSNumber value) => onProgress(value.toDartDouble)).toJS,
              ])
              as JSPromise<JSBoolean>;
      return (await promise.toDart).toDart;
    } catch (_) {
      return false;
    }
  }

  @override
  bool get supported =>
      globalContext.hasProperty('SpeechRecognition'.toJS).toDart ||
      globalContext.hasProperty('webkitSpeechRecognition'.toJS).toDart;

  @override
  bool get levelIsReal => _levelIsReal;

  @override
  Future<bool> start({
    required void Function(String transcript, bool isFinal) onResult,
    required void Function(double level) onLevel,
    required void Function(String errorFa) onError,
  }) async {
    _finalTranscript = '';
    _restarts = 0;
    final tinyStatus = await tinyAsrStatus();
    if (tinyStatus == 'downloaded' || tinyStatus == 'ready') {
      try {
        final bridge = _tinyBridge!;
        final promise =
            bridge.callMethodVarArgs('start'.toJS, [
                  ((JSString text, JSBoolean isFinal) => onResult(
                    text.toDart,
                    isFinal.toDart,
                  )).toJS,
                  ((JSNumber level) => onLevel(level.toDartDouble)).toJS,
                  ((JSString error) => onError(error.toDart)).toJS,
                ])
                as JSPromise<JSBoolean>;
        _usingTinyAsr = (await promise.toDart).toDart;
        _levelIsReal = _usingTinyAsr;
        return _usingTinyAsr;
      } catch (_) {
        _usingTinyAsr = false;
        // سقوط به تشخیص گفتار مرورگر در ادامه.
      }
    }
    if (!supported) {
      onError(
        'کتابخانهٔ تبدیل ویس به متن دانلود نشده و تشخیص گفتار مرورگر هم در دسترس نیست؛ اول کتابخانه را دانلود کنید یا متن فاکتور را بنویسید.',
      );
      return false;
    }
    try {
      final ctor =
          (globalContext.getProperty('SpeechRecognition'.toJS) ??
                  globalContext.getProperty('webkitSpeechRecognition'.toJS))
              as JSFunction;
      final recognition = ctor.callAsConstructor<JSObject>();
      _recognition = recognition;
      recognition.setProperty('lang'.toJS, 'fa-IR'.toJS);
      recognition.setProperty('continuous'.toJS, true.toJS);
      recognition.setProperty('interimResults'.toJS, true.toJS);
      recognition.setProperty('maxAlternatives'.toJS, 1.toJS);
      recognition.setProperty(
        'onresult'.toJS,
        ((JSAny? event) {
          try {
            final e = event as JSObject;
            final results = e.getProperty('results'.toJS) as JSObject;
            final length =
                (results.getProperty('length'.toJS) as JSNumber).toDartInt;
            var interim = '';
            for (var i = 0; i < length; i++) {
              final result = results.getProperty(i.toJS) as JSObject;
              final alternative = result.getProperty(0.toJS) as JSObject;
              final transcript =
                  (alternative.getProperty('transcript'.toJS) as JSString)
                      .toDart
                      .trim();
              final isFinal =
                  (result.getProperty('isFinal'.toJS) as JSBoolean).toDart;
              if (isFinal) {
                if (transcript.isNotEmpty &&
                    !_finalTranscript.endsWith(transcript)) {
                  _finalTranscript = _finalTranscript.isEmpty
                      ? transcript
                      : '$_finalTranscript $transcript';
                }
              } else {
                interim = transcript;
              }
            }
            final combined = interim.isEmpty
                ? _finalTranscript
                : (_finalTranscript.isEmpty
                      ? interim
                      : '$_finalTranscript $interim');
            onResult(combined.trim(), interim.isEmpty);
          } catch (_) {
            // نتیجهٔ ناقص مرورگر نادیده گرفته می‌شود؛ ضبط ادامه دارد.
          }
        }).toJS,
      );
      recognition.setProperty(
        'onerror'.toJS,
        ((JSAny? event) {
          var code = '';
          try {
            code = ((event as JSObject).getProperty('error'.toJS) as JSString)
                .toDart;
          } catch (_) {}
          // «صدایی شنیده نشد» و قطع موقت نباید ضبط را بکشد؛
          // onend آن را خودکار دوباره شروع می‌کند.
          if (code == 'no-speech' || code == 'aborted') return;
          _wantRecognition = false;
          onError(switch (code) {
            'not-allowed' || 'service-not-allowed' =>
              'دسترسی به میکروفون داده نشد؛ از تنظیمات مرورگر اجازهٔ میکروفون را بدهید یا متن را بنویسید.',
            'audio-capture' => 'میکروفونی پیدا نشد؛ متن فاکتور را بنویسید.',
            'network' =>
              'سرویس تشخیص گفتار مرورگر در دسترس نیست؛ کتابخانهٔ تبدیل ویس به متن را دانلود کنید تا بدون اینترنت کار کند.',
            _ => 'تشخیص گفتار متوقف شد؛ دوباره تلاش کنید یا متن را بنویسید.',
          });
        }).toJS,
      );
      recognition.setProperty(
        'onend'.toJS,
        ((JSAny? _) {
          // کروم اندروید با continuous هم بعد از مکث قطع می‌کند؛
          // تا وقتی کاربر خودش متوقف نکرده، دوباره شروع شود.
          if (!_wantRecognition || _restarts >= 40) return;
          _restarts++;
          _restartTimer?.cancel();
          _restartTimer = Timer(const Duration(milliseconds: 250), () {
            if (!_wantRecognition) return;
            try {
              recognition.callMethod('start'.toJS);
            } catch (_) {}
          });
        }).toJS,
      );
      _wantRecognition = true;
      recognition.callMethod('start'.toJS);
    } catch (_) {
      onError('شروع تشخیص گفتار ممکن نشد؛ متن فاکتور را بنویسید.');
      return false;
    }
    // میکروفون دوم برای سطح صدا باز نمی‌شود: روی اندروید همان
    // میکروفون را از تشخیص گفتار می‌گیرد و متن ساخته نمی‌شود.
    // سطح صدا در این مسیر تخمینی است؛ مسیر TinyASR سطح واقعی دارد.
    _levelIsReal = false;
    return true;
  }

  @override
  Future<void> stop() async {
    if (_usingTinyAsr) {
      _usingTinyAsr = false;
      _levelIsReal = false;
      try {
        final promise =
            _tinyBridge?.callMethod('stop'.toJS) as JSPromise<JSBoolean>?;
        if (promise != null) await promise.toDart;
      } catch (_) {}
      return;
    }
    _wantRecognition = false;
    _restartTimer?.cancel();
    _restartTimer = null;
    try {
      _recognition?.callMethod('stop'.toJS);
    } catch (_) {}
    _recognition = null;
    // فرصت رسیدن متن نهایی مرورگر قبل از تبدیل به فاکتور.
    await Future<void>.delayed(const Duration(milliseconds: 450));
    _levelIsReal = false;
  }
}
