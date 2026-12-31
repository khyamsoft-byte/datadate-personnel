/// قرارداد تشخیص گفتار فاکتور صوتی.
///
/// هر فراخوانی [start] یک نشست مستقل برای همان مرحله است و [stop]
/// باید پیش از رفتن به مرحلهٔ بعد کامل شود؛ متن نهایی همان نشست
/// ممکن است در طول توقف برسد و فقط به همان مرحله تعلق دارد.
abstract interface class VoiceRecognizerContract {
  bool get supported;
  bool get levelIsReal;
  bool get tinyAsrSupported;

  Future<String> tinyAsrStatus();

  Future<bool> downloadTinyAsr(void Function(double progress) onProgress);

  Future<bool> start({
    required void Function(String transcript, bool isFinal) onResult,
    required void Function(double level) onLevel,
    required void Function(String errorFa) onError,
  });

  Future<void> stop();
}
