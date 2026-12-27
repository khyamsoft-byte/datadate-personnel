/// انتخاب تصویر در پلتفرم‌های غیر وب پشتیبانی نمی‌شود (پکیج image_picker موجود نیست).
bool get imagePickSupported => false;

Future<String?> pickImageDataUrl() async => null;

Future<String?> pickTextFile() async => null;

Future<(String, List<int>)?> pickSpreadsheetFile() async => null;
