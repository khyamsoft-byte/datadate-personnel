# پنل مدیریت لایسنس دیتادیت (license-admin)

اپ دوم: مدیریت لایسنس، پلن، کسب‌وکار، دستگاه‌های فعال و نسخه‌های اپ.
مشکی `#141416` / لیمویی `#BFE35C`، Liquid Glass، فقط HugeIcons (+ آیکون‌های سه‌بعدی
`assets/icons3d/`)، وزیرمتن + لاله‌زار، فارسی RTL، واکنش‌گرا (وب + موبایل).
**بدون داده نمونه** — همه‌چیز از Supabase می‌آید.

## اتصال به Supabase (همان پروژه اپ پرسنلی)

```bash
flutter run -d chrome \
  --dart-define=SUPABASE_URL=https://xxxx.supabase.co \
  --dart-define=SUPABASE_ANON_KEY=sb_publishable_...
# یا SUPABASE_PUBLISHABLE_KEY
```

بدون dart-define، صفحه راه‌اندازی آدرس و کلید anon/publishable را می‌گیرد و در
`shared_preferences` ذخیره می‌کند. کلید `service_role`/`sb_secret` هرگز وارد اپ نشود.

## آماده‌سازی پایگاه داده

`supabase/license_schema.sql` را در SQL Editor همان پروژه اجرا کنید: جدول‌های
`licenses`، `license_devices`، `plans`، `app_versions`، `settings`، `profiles`
+ RLS مدیر. بعد ایمیل خودتان را با کوئری انتهای فایل مدیر کنید
(`profiles.role='admin'` یا `app_metadata.role='admin'`).

## امکانات

- ورود مدیر با ایمیل/رمز؛ غیرمدیر با پیام فارسی رد و خارج می‌شود.
- داشبورد: فعال/منقضی/معلق، درآمد کل و بر اساس پلن (نمودار میله‌ای متحرک fl_chart)،
  نمودار وضعیت، کسب‌وکارهای جدید ۳۰ روز، نزدیک به انقضا، شمارنده افزایشی.
- لایسنس‌ها: جستجو، فیلتر وضعیت/پلن، ساخت با کلید خودکار `DD-XXXX-XXXX-XXXX`
  (پلن پایه/حرفه‌ای/سازمانی، مدت، سقف دستگاه/کاربر، قیمت)، ویرایش، تمدید،
  تعلیق/فعال‌سازی، حذف با تأیید، کپی کلید، خروجی CSV با share_plus.
- کسب‌وکارها از جدول `businesses` + لایسنس‌های هرکدام.
- پلن‌ها: تعریف قابل ویرایش؛ ذخیره در `plans`، وگرنه `settings` (کلید
  `license_plans`)، وگرنه فقط روی همان دستگاه با هشدار روشن.
- دستگاه‌ها: تاریخچه فعال‌سازی `license_devices` + لغو دستگاه.
- نسخه‌های اپ: انتشار/ویرایش/حذف در `app_versions`
  (app: `personnel`/`license-admin`، نسخه، بیلد، حداقل نسخه، تغییرات فارسی،
  لینک دانلود، اجباری). بررسی به‌روزرسانی هنگام ورود و دستی در تنظیمات؛
  دیالوگ شیشه‌ای «بعداً/به‌روزرسانی کن»، صفحه اجباری زیر حداقل نسخه یا
  `force_update`، روی وب بارگذاری دوباره صفحه.
- حالت خالی طراحی‌شده (آیکون سه‌بعدی + عنوان/توضیح + اقدام) برای همه فهرست‌ها،
  اسکلتون بارگذاری، خطای فارسی با تلاش مجدد، اعتبارسنجی فارسی فرم‌ها، بنر آفلاین.
- حرکت iOS-soft: fade-through راست‌به‌چپ بین بخش‌ها، push پارالاکس فرم‌ها،
  کارت‌های پلکانی، بازخورد فشردن، فقط transform/opacity، احترام به reduced-motion.

## ساخت

```bash
~/workspace/toolchain/flutter/bin/flutter pub get
~/workspace/toolchain/flutter/bin/flutter analyze
~/workspace/toolchain/flutter/bin/flutter build web --release \
  --dart-define=SUPABASE_URL=... --dart-define=SUPABASE_ANON_KEY=...
```

نسخه فعلی پنل: `1.0.0 (1)` — برای انتشار نسخه تازه، همین عددها را در
`lib/main.dart` (`appVersion`/`appBuild`) و `pubspec.yaml` بالا ببرید و رکوردش را
در بخش «نسخه‌های اپ» منتشر کنید.
