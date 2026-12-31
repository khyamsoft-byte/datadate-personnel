import 'voice_recognizer_contract.dart';

/// تشخیص گفتار در این پلتفرم در دسترس نیست؛ رابط کاربری به ورودی
/// متنی برمی‌گردد و همین را روشن به کاربر می‌گوید.

class VoiceRecognizer implements VoiceRecognizerContract {
  @override
  bool get supported => false;
  @override
  bool get levelIsReal => false;
  @override
  bool get tinyAsrSupported => false;

  @override
  Future<String> tinyAsrStatus() async => 'unsupported';

  @override
  Future<bool> downloadTinyAsr(
    void Function(double progress) onProgress,
  ) async => false;

  @override
  Future<bool> start({
    required void Function(String transcript, bool isFinal) onResult,
    required void Function(double level) onLevel,
    required void Function(String errorFa) onError,
  }) async {
    onError(
      'تشخیص گفتار در این دستگاه/مرورگر در دسترس نیست؛ متن فاکتور را بنویسید.',
    );
    return false;
  }

  @override
  Future<void> stop() async {}
}
