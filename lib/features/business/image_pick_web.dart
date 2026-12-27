// ignore_for_file: deprecated_member_use, avoid_web_libraries_in_flutter
import 'dart:async';
import 'dart:html' as html;

bool get imagePickSupported => true;

/// انتخاب فایل تصویر در وب و برگرداندن آن به‌صورت data URL (base64).
Future<String?> pickImageDataUrl() async {
  final input = html.FileUploadInputElement()
    ..accept = '.png,.jpg,.jpeg,.webp,image/png,image/jpeg,image/webp';
  final completer = Completer<String?>();
  input.onChange.listen((_) {
    final file = input.files?.firstOrNull;
    if (file == null) {
      completer.complete(null);
      return;
    }
    final reader = html.FileReader();
    reader.onLoadEnd.listen((_) {
      final result = reader.result;
      completer.complete(result is String ? result : null);
    });
    reader.onError.listen((_) => completer.complete(null));
    reader.readAsDataUrl(file);
  });
  input.click();
  return completer.future;
}

/// انتخاب فایل متنی/JSON در وب (برای بازیابی پشتیبان).
Future<String?> pickTextFile() async {
  final input = html.FileUploadInputElement()
    ..accept = '.json,application/json,text/plain';
  final completer = Completer<String?>();
  input.onChange.listen((_) {
    final file = input.files?.firstOrNull;
    if (file == null) {
      completer.complete(null);
      return;
    }
    final reader = html.FileReader();
    reader.onLoadEnd.listen((_) {
      final result = reader.result;
      completer.complete(result is String ? result : null);
    });
    reader.onError.listen((_) => completer.complete(null));
    reader.readAsText(file);
  });
  input.click();
  return completer.future;
}

/// انتخاب فایل اکسل/CSV در وب؛ نام و بایت‌های فایل برگردانده می‌شود.
Future<(String, List<int>)?> pickSpreadsheetFile() async {
  final input = html.FileUploadInputElement()
    ..accept =
        '.xlsx,.csv,.txt,application/vnd.openxmlformats-officedocument.spreadsheetml.sheet,text/csv';
  final completer = Completer<(String, List<int>)?>();
  input.onChange.listen((_) {
    final file = input.files?.firstOrNull;
    if (file == null) {
      completer.complete(null);
      return;
    }
    final reader = html.FileReader();
    reader.onLoadEnd.listen((_) {
      final result = reader.result;
      completer.complete(result is List<int> ? (file.name, result) : null);
    });
    reader.onError.listen((_) => completer.complete(null));
    reader.readAsArrayBuffer(file);
  });
  input.click();
  return completer.future;
}
