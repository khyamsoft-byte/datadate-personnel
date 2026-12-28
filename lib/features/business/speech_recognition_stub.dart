/// تشخیص گفتار در این پلتفرم در دسترس نیست؛ رابط کاربری به ورودی
/// متنی برمی‌گردد و همین را روشن به کاربر می‌گوید.
class VoiceRecognizer {
  bool get supported => false;
  bool get levelIsReal => false;
  bool get tinyAsrSupported => false;

  Future<String> tinyAsrStatus() async => 'unsupported';

  Future<bool> downloadTinyAsr(
    void Function(double progress) onProgress,
  ) async => false;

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

  Future<void> stop() async {}
}
