# راه‌اندازی Supabase برای دیتادیت

برنامه بدون Supabase هم محلی کار می‌کند. اتصال ابری فقط بعد از وارد
کردن تنظیمات پروژه و ورود کاربر فعال می‌شود.

## قانون امنیتی

- در برنامه فقط **Project URL** و کلید **anon/publishable** وارد شود.
- هرگز `service_role`، `sb_secret`، کلید خصوصی VAPID، کلید درگاه
  پرداخت یا رمز دیتابیس را در اپ، GitHub یا اسکرین‌شات قرار ندهید.
- رازهای سمت سرور فقط در Supabase Edge Function secrets یا محیط امن
  سرور پرداخت باشند.
- RLS روی همهٔ جدول‌های عمومی فعال بماند.

## ۱) اجرای اسکیما

1. در Supabase پروژه بسازید.
2. در **SQL Editor** فایل `supabase/schema.sql` را کامل اجرا کنید.
3. برای پروژهٔ موجود، این migration را هم اجرا کنید:

   `supabase/migrations/20261228040000_datadate_readiness_push_orders.sql`

این migration پلن‌های `annual_1/annual_2/annual_3` (همهٔ امکانات، دو
دستگاه)، جدول `device_tokens`، جدول `subscription_orders`، Realtime
مجموعه‌های همگام‌سازی و تابع بولی `datadate_readiness()` را اضافه
می‌کند. پلن‌های قدیمی حذف نمی‌شوند و فقط غیرفعال می‌شوند.

قیمت seed بر اساس سالانهٔ ۴٬۹۰۰٬۰۰۰ تومان و تخفیف پیشنهادی ۵٪ دوساله
و ۱۰٪ سه‌ساله است. قبل از فروش نهایی قیمت و تخفیف را تأیید کنید و
قیمت اپ و `plans.total_price_toman` را یکی نگه دارید؛ RLS مبلغ سفارش
را با سرور تطبیق می‌دهد.

## ۲) کاربر، کسب‌وکار و پروفایل

در **Authentication > Users** کاربر بسازید و UUID او را بردارید، سپس:

```sql
insert into public.businesses (name, owner_id)
values ('نام کسب‌وکار', '<AUTH_USER_UUID>')
returning id;
```

UUID برگشتی را در دستور بعدی بگذارید:

```sql
insert into public.profiles (id, business_id, role, email, is_active)
values (
  '<AUTH_USER_UUID>', '<BUSINESS_UUID>', 'owner',
  'owner@example.com', true
)
on conflict (id) do update set
  business_id = excluded.business_id,
  role = excluded.role,
  email = excluded.email,
  is_active = true;
```

برای مدیر کل، کاربر جدا با نقش `admin` بسازید. کاربر عادی نباید نقش یا
`business_id` خودش را تغییر دهد.

## ۳) Auth و آدرس بازگشت

در **Authentication > URL Configuration**، Site URL و Redirect URL
نسخهٔ وب را تنظیم کنید. برای GitHub Pages فعلی:

`https://khyamsoft-byte.github.io/datadate-personnel/`

اگر ثبت‌نام عمومی نمی‌خواهید، آن را محدود و کاربرها را خودتان بسازید.

## ۴) اتصال داخل برنامه

1. **تنظیمات > ابری و همگام‌سازی** را باز کنید.
2. Project URL، کلید anon/publishable و UUID کسب‌وکار را وارد کنید.
3. «تست اتصال» را بزنید و با کاربر Auth وارد شوید.
4. در کارت **چک‌لیست آمادگی Supabase**، «بررسی آمادگی اتصال» را اجرا
   کنید. وضعیت‌ها از سرور و پروفایل واقعی خوانده می‌شوند.
5. «همگام‌سازی الان» را اجرا و صف آفلاین و Realtime را با تغییر
   آزمایشی کنترل کنید.

اگر تنظیمات بعد از مقداردهی عوض شد، برنامه را کامل ببندید و باز کنید.

## ۵) اعلان فشاری وب

1. جفت کلید VAPID بسازید.
2. فقط کلید عمومی را هنگام build بدهید:

```bash
flutter build web --release \
  --dart-define=WEB_PUSH_VAPID_PUBLIC_KEY='<PUBLIC_KEY>'
```

3. کلید خصوصی فقط در secret یک Edge Function باشد. تابع باید
   `device_tokens` فعال همان کسب‌وکار، دسته‌ها و ساعت سکوت
   `preferences` را رعایت و payload `{title, body, route, tag}` ارسال
   کند.
4. در **تنظیمات > اعلان فشاری** مجوز بگیرید، تست بفرستید و دستگاه را
   در سرور ثبت کنید.

Android به Firebase/FCM و iOS به APNs نیاز دارد؛ توکن جعلی ساخته
نمی‌شود.

## ۶) سفارش و پرداخت

- عضو واردشدهٔ کسب‌وکار فقط سفارش `pending` با مبلغ دقیق پلن سرور
  می‌سازد و نمی‌تواند آن را پرداخت‌شده کند.
- webhook درگاه سمت سرور پرداخت را تأیید می‌کند؛ سپس ادمین/سرور کلید
  لایسنس صادر می‌کند.
- URL عمومی صفحهٔ پرداخت، اگر آماده است، هنگام build داده شود:

```bash
flutter build web --release \
  --dart-define=DATADATE_PAYMENT_URL='https://example.com/pay'
```

- کلید درگاه و تأیید پرداخت هرگز داخل برنامه نباشد.
- فعال‌سازی با `validate_license` و سقف دو دستگاه انجام می‌شود.

## چک نهایی

- [ ] اسکیما و migration بدون خطا اجرا شده‌اند.
- [ ] RLS فعال است و کاربر کسب‌وکار دیگر داده را نمی‌بیند.
- [ ] پروفایل به `business_id` درست وصل است.
- [ ] چک‌لیست آمادگی داخل برنامه کامل آماده است.
- [ ] همگام‌سازی و Realtime با دو نشست تست شده‌اند.
- [ ] قیمت و تخفیف اپ و سرور یکی و تأییدشده‌اند.
- [ ] همهٔ رازها فقط سمت سرورند.
- [ ] قبل از اولین همگام‌سازی از دادهٔ محلی پشتیبان گرفته شده است.
