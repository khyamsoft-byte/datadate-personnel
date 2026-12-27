import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:math' as math;

/// تشخیص گفتار فارسی مرورگر (Web Speech API) + سطح واقعی صدای
/// میکروفون از AnalyserNode. اگر سطح صدا در دسترس نباشد،
/// [levelIsReal] نادرست می‌ماند و رابط کاربری سطح تخمینی را
/// فقط هنگام ضبط و با برچسب روشن نشان می‌دهد.
class VoiceRecognizer {
  JSObject? _recognition;
  JSObject? _stream;
  JSObject? _audioContext;
  Timer? _levelTimer;
  bool _levelIsReal = false;
  String _finalTranscript = '';

  bool get supported =>
      globalContext.hasProperty('SpeechRecognition'.toJS).toDart ||
      globalContext.hasProperty('webkitSpeechRecognition'.toJS).toDart;

  bool get levelIsReal => _levelIsReal;

  Future<bool> start({
    required void Function(String transcript, bool isFinal) onResult,
    required void Function(double level) onLevel,
    required void Function(String errorFa) onError,
  }) async {
    if (!supported) {
      onError(
        'تشخیص گفتار در این مرورگر پشتیبانی نمی‌شود؛ متن فاکتور را بنویسید یا از مرورگر دیگری استفاده کنید.',
      );
      return false;
    }
    _finalTranscript = '';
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
          onError(switch (code) {
            'not-allowed' || 'service-not-allowed' =>
              'دسترسی به میکروفون داده نشد؛ از تنظیمات مرورگر اجازهٔ میکروفون را بدهید یا متن را بنویسید.',
            'no-speech' => 'صدایی شنیده نشد؛ نزدیک‌تر به میکروفون صحبت کنید.',
            'audio-capture' => 'میکروفونی پیدا نشد؛ متن فاکتور را بنویسید.',
            'network' =>
              'سرویس تشخیص گفتار مرورگر در دسترس نیست؛ اتصال را بررسی کنید یا متن را بنویسید.',
            _ => 'تشخیص گفتار متوقف شد؛ دوباره تلاش کنید یا متن را بنویسید.',
          });
        }).toJS,
      );
      recognition.callMethod('start'.toJS);
    } catch (_) {
      onError('شروع تشخیص گفتار ممکن نشد؛ متن فاکتور را بنویسید.');
      return false;
    }
    unawaited(_startLevelMeter(onLevel));
    return true;
  }

  Future<void> _startLevelMeter(void Function(double level) onLevel) async {
    try {
      final navigator = globalContext.getProperty('navigator'.toJS) as JSObject;
      final mediaDevices =
          navigator.getProperty('mediaDevices'.toJS) as JSObject;
      final constraints = JSObject();
      constraints.setProperty('audio'.toJS, true.toJS);
      final promise =
          mediaDevices.callMethod('getUserMedia'.toJS, constraints)
              as JSPromise<JSObject>;
      final stream = await promise.toDart;
      _stream = stream;
      final audioCtor =
          (globalContext.getProperty('AudioContext'.toJS) ??
                  globalContext.getProperty('webkitAudioContext'.toJS))
              as JSFunction;
      final context = audioCtor.callAsConstructor<JSObject>();
      _audioContext = context;
      final source =
          context.callMethod('createMediaStreamSource'.toJS, stream)
              as JSObject;
      final analyser = context.callMethod('createAnalyser'.toJS) as JSObject;
      analyser.setProperty('fftSize'.toJS, 512.toJS);
      source.callMethod('connect'.toJS, analyser);
      final bufferLength =
          (analyser.getProperty('frequencyBinCount'.toJS) as JSNumber)
              .toDartInt;
      final uint8Ctor =
          globalContext.getProperty('Uint8Array'.toJS) as JSFunction;
      final data = uint8Ctor.callAsConstructor<JSObject>(bufferLength.toJS);
      _levelIsReal = true;
      _levelTimer?.cancel();
      _levelTimer = Timer.periodic(const Duration(milliseconds: 80), (_) {
        try {
          analyser.callMethod('getByteTimeDomainData'.toJS, data);
          var sum = 0.0;
          for (var i = 0; i < bufferLength; i++) {
            final v =
                ((data.getProperty(i.toJS) as JSNumber).toDartDouble - 128) /
                128;
            sum += v * v;
          }
          final rms = math.sqrt(sum / bufferLength);
          onLevel((rms * 3.2).clamp(0.0, 1.0));
        } catch (_) {}
      });
    } catch (_) {
      _levelIsReal = false;
    }
  }

  Future<void> stop() async {
    _levelTimer?.cancel();
    _levelTimer = null;
    try {
      _recognition?.callMethod('stop'.toJS);
    } catch (_) {}
    _recognition = null;
    try {
      final tracks = _stream?.callMethod('getTracks'.toJS) as JSObject?;
      if (tracks != null) {
        final length =
            (tracks.getProperty('length'.toJS) as JSNumber).toDartInt;
        for (var i = 0; i < length; i++) {
          (tracks.getProperty(i.toJS) as JSObject).callMethod('stop'.toJS);
        }
      }
    } catch (_) {}
    _stream = null;
    try {
      _audioContext?.callMethod('close'.toJS);
    } catch (_) {}
    _audioContext = null;
    _levelIsReal = false;
  }
}
