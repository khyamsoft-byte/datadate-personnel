// انتخاب تصویر/فایل: در وب با ورودی فایل مرورگر، در بقیه پلتفرم‌ها غیرفعال
// (پکیج image_picker/file_picker در پروژه موجود نیست؛ جایگزین: لینک یا base64).
export 'image_pick_stub.dart' if (dart.library.html) 'image_pick_web.dart';
