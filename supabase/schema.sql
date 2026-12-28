-- ============================================================================
-- DateTime / دیتادیت — Supabase schema (cloud sync + license + subscription)
-- اسکیمای کامل ابری: کسب‌وکار، پرسنل، حضور و غیاب، شیفت، فاکتور، حقوق،
-- اشتراک و لایسنس. در SQL Editor سوپابیس اجرا شود.
--
-- امنیت / Security:
--   * RLS روی همه جدول‌ها فعال است.
--   * اعضای یک کسب‌وکار فقط داده همان کسب‌وکار را می‌بینند
--     (profiles.business_id = row.business_id).
--   * نقش admin (profiles.role = 'admin') دسترسی کامل دارد.
--   * جدول licenses برای anon/authenticated مستقیم قابل خواندن نیست؛
--     فعال‌سازی فقط از طریق RPC امن validate_license انجام می‌شود
--     (security definer) تا کلیدها قابل شمارش/سرقت نباشند.
--   * هرگز service_role / sb_secret را در اپ کلاینت قرار ندهید.
-- ============================================================================

create extension if not exists pgcrypto;

-- ----------------------------------------------------------------------------
-- توابع کمکی / helpers
-- ----------------------------------------------------------------------------

-- به‌روزرسانی خودکار updated_at
create or replace function public.set_updated_at()
returns trigger
language plpgsql
as $$
begin
  new.updated_at := now();
  return new;
end;
$$;

-- ----------------------------------------------------------------------------
-- جدول‌ها / tables
-- ----------------------------------------------------------------------------

-- کسب‌وکارها (مجموعه‌ها)
create table if not exists public.businesses (
  id          uuid primary key default gen_random_uuid(),
  name        text not null check (length(trim(name)) between 1 and 160),
  owner_id    uuid references auth.users (id) on delete set null,
  phone       text,
  address     text,
  settings    jsonb not null default '{}'::jsonb
              check (jsonb_typeof(settings) = 'object'),
  payload     jsonb not null default '{}'::jsonb
              check (jsonb_typeof(payload) = 'object'),
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now()
);

-- سازگاری با نسخه قبلی businesses (اگر جدول از قبل ساخته شده باشد)
alter table public.businesses add column if not exists owner_id uuid;
alter table public.businesses add column if not exists phone text;
alter table public.businesses add column if not exists address text;
alter table public.businesses add column if not exists settings jsonb not null default '{}'::jsonb;
alter table public.businesses add column if not exists payload jsonb not null default '{}'::jsonb;

-- پلن‌های اشتراک (پیکربندی محصول)
create table if not exists public.plans (
  id              uuid primary key default gen_random_uuid(),
  code            text not null unique check (code in ('basic', 'pro', 'enterprise')),
  name_fa         text not null,
  description_fa  text,
  price_monthly   bigint not null default 0 check (price_monthly >= 0),  -- تومان
  price_yearly    bigint not null default 0 check (price_yearly >= 0),   -- تومان
  max_personnel   int check (max_personnel is null or max_personnel > 0), -- null = نامحدود
  max_devices     int not null default 1 check (max_devices > 0),
  max_branches    int not null default 1 check (max_branches > 0),
  features        jsonb not null default '{}'::jsonb
                  check (jsonb_typeof(features) = 'object'),
  is_active       boolean not null default true,
  sort_order      int not null default 0,
  created_at      timestamptz not null default now(),
  updated_at      timestamptz not null default now()
);

-- پروفایل کاربران؛ هر کاربر عضو یک کسب‌وکار است و یک نقش دارد
create table if not exists public.profiles (
  id           uuid primary key references auth.users (id) on delete cascade,
  business_id  uuid references public.businesses (id) on delete set null,
  role         text not null default 'staff'
               check (role in ('admin', 'owner', 'manager', 'staff')),
  full_name    text,
  phone        text,
  email        text,
  is_active    boolean not null default true,
  created_at   timestamptz not null default now(),
  updated_at   timestamptz not null default now()
);

-- ستون‌های مشترک همگام‌سازی آفلاین‌اول (offline-first sync):
--   local_id   = شناسه رکورد در اپ (کلید یکتا داخل هر کسب‌وکار)
--   payload    = کل رکورد به صورت JSON (منبع اصلی همگام‌سازی)
--   deleted_at = حذف نرم (tombstone) برای انتشار حذف به بقیه دستگاه‌ها

-- پرسنل
create table if not exists public.personnel (
  id           uuid primary key default gen_random_uuid(),
  business_id  uuid not null references public.businesses (id) on delete cascade,
  local_id     text not null check (length(trim(local_id)) between 1 and 180),
  full_name    text,
  phone        text,
  role_title   text,
  status       text not null default 'active'
               check (status in ('active', 'inactive', 'on_leave')),
  payload      jsonb not null default '{}'::jsonb
               check (jsonb_typeof(payload) = 'object'),
  deleted_at   timestamptz,
  created_at   timestamptz not null default now(),
  updated_at   timestamptz not null default now(),
  unique (business_id, local_id)
);

-- حضور و غیاب
create table if not exists public.attendance (
  id             uuid primary key default gen_random_uuid(),
  business_id    uuid not null references public.businesses (id) on delete cascade,
  personnel_id   uuid references public.personnel (id) on delete set null,
  local_id       text not null check (length(trim(local_id)) between 1 and 180),
  personnel_local_id text,
  work_date      date,
  check_in_at    timestamptz,
  check_out_at   timestamptz,
  status         text not null default 'present'
                 check (status in ('present', 'absent', 'late', 'leave', 'half_day')),
  payload        jsonb not null default '{}'::jsonb
                 check (jsonb_typeof(payload) = 'object'),
  deleted_at     timestamptz,
  created_at     timestamptz not null default now(),
  updated_at     timestamptz not null default now(),
  unique (business_id, local_id)
);

-- شیفت‌ها / برنامه کاری
create table if not exists public.shifts (
  id             uuid primary key default gen_random_uuid(),
  business_id    uuid not null references public.businesses (id) on delete cascade,
  personnel_id   uuid references public.personnel (id) on delete set null,
  local_id       text not null check (length(trim(local_id)) between 1 and 180),
  personnel_local_id text,
  title          text,
  starts_at      timestamptz,
  ends_at        timestamptz,
  payload        jsonb not null default '{}'::jsonb
                 check (jsonb_typeof(payload) = 'object'),
  deleted_at     timestamptz,
  created_at     timestamptz not null default now(),
  updated_at     timestamptz not null default now(),
  unique (business_id, local_id),
  check (ends_at is null or starts_at is null or ends_at >= starts_at)
);

-- فاکتورها
create table if not exists public.invoices (
  id             uuid primary key default gen_random_uuid(),
  business_id    uuid not null references public.businesses (id) on delete cascade,
  local_id       text not null check (length(trim(local_id)) between 1 and 180),
  number         text,
  customer_name  text,
  customer_phone text,
  status         text not null default 'issued'
                 check (status in ('draft', 'issued', 'paid', 'partial', 'cancelled')),
  subtotal       numeric(18, 2) not null default 0,
  discount       numeric(18, 2) not null default 0,
  tax            numeric(18, 2) not null default 0,
  total          numeric(18, 2) not null default 0,
  paid_amount    numeric(18, 2) not null default 0,
  issued_at      timestamptz,
  due_at         timestamptz,
  payload        jsonb not null default '{}'::jsonb
                 check (jsonb_typeof(payload) = 'object'),
  deleted_at     timestamptz,
  created_at     timestamptz not null default now(),
  updated_at     timestamptz not null default now(),
  unique (business_id, local_id)
);

-- اقلام فاکتور
create table if not exists public.invoice_items (
  id           uuid primary key default gen_random_uuid(),
  business_id  uuid not null references public.businesses (id) on delete cascade,
  invoice_id   uuid not null references public.invoices (id) on delete cascade,
  local_id     text,
  title        text not null,
  quantity     numeric(12, 3) not null default 1 check (quantity > 0),
  unit_price   numeric(18, 2) not null default 0,
  total        numeric(18, 2) not null default 0,
  payload      jsonb not null default '{}'::jsonb
               check (jsonb_typeof(payload) = 'object'),
  deleted_at   timestamptz,
  created_at   timestamptz not null default now(),
  updated_at   timestamptz not null default now()
);

-- فیش‌های حقوقی
create table if not exists public.payrolls (
  id             uuid primary key default gen_random_uuid(),
  business_id    uuid not null references public.businesses (id) on delete cascade,
  personnel_id   uuid references public.personnel (id) on delete set null,
  local_id       text not null check (length(trim(local_id)) between 1 and 180),
  personnel_local_id text,
  period         text,  -- مثل 1405-10
  status         text not null default 'draft'
                 check (status in ('draft', 'approved', 'paid')),
  gross_amount   numeric(18, 2) not null default 0,
  deductions     numeric(18, 2) not null default 0,
  net_amount     numeric(18, 2) not null default 0,
  paid_at        timestamptz,
  payload        jsonb not null default '{}'::jsonb
                 check (jsonb_typeof(payload) = 'object'),
  deleted_at     timestamptz,
  created_at     timestamptz not null default now(),
  updated_at     timestamptz not null default now(),
  unique (business_id, local_id)
);

-- اشتراک هر کسب‌وکار
create table if not exists public.subscriptions (
  id            uuid primary key default gen_random_uuid(),
  business_id   uuid not null references public.businesses (id) on delete cascade,
  plan_id       uuid not null references public.plans (id) on delete restrict,
  status        text not null default 'active'
                check (status in ('trial', 'active', 'past_due', 'cancelled', 'expired')),
  billing_cycle text not null default 'monthly'
                check (billing_cycle in ('monthly', 'yearly')),
  starts_at     timestamptz not null default now(),
  ends_at       timestamptz,
  auto_renew    boolean not null default false,
  payload       jsonb not null default '{}'::jsonb
                check (jsonb_typeof(payload) = 'object'),
  created_at    timestamptz not null default now(),
  updated_at    timestamptz not null default now()
);

-- لایسنس‌ها (کلید فعال‌سازی) — فقط ادمین مستقیم می‌بیند؛ فعال‌سازی با RPC
create table if not exists public.licenses (
  id            uuid primary key default gen_random_uuid(),
  license_key   text not null unique
                check (length(trim(license_key)) between 8 and 128),
  plan_id       uuid not null references public.plans (id) on delete restrict,
  business_id   uuid references public.businesses (id) on delete set null,
  status        text not null default 'active'
                check (status in ('active', 'suspended', 'revoked', 'expired')),
  max_devices   int not null default 1 check (max_devices > 0),
  issued_at     timestamptz not null default now(),
  activated_at  timestamptz,
  expires_at    timestamptz,
  note          text,
  created_at    timestamptz not null default now(),
  updated_at    timestamptz not null default now()
);

-- دستگاه‌های فعال‌شده با هر لایسنس
create table if not exists public.license_devices (
  id            uuid primary key default gen_random_uuid(),
  license_id    uuid not null references public.licenses (id) on delete cascade,
  fingerprint   text not null check (length(trim(fingerprint)) between 8 and 256),
  device_name   text,
  platform      text,
  first_seen_at timestamptz not null default now(),
  last_seen_at  timestamptz not null default now(),
  created_at    timestamptz not null default now(),
  updated_at    timestamptz not null default now(),
  unique (license_id, fingerprint)
);

-- ----------------------------------------------------------------------------
-- ایندکس‌ها / indexes
-- ----------------------------------------------------------------------------
create index if not exists profiles_business_idx      on public.profiles (business_id);
create index if not exists profiles_role_idx          on public.profiles (role);
create index if not exists businesses_owner_idx       on public.businesses (owner_id);

create index if not exists personnel_business_updated_idx
  on public.personnel (business_id, updated_at desc);
create index if not exists attendance_business_date_idx
  on public.attendance (business_id, work_date desc);
create index if not exists attendance_personnel_idx
  on public.attendance (personnel_id);
create index if not exists attendance_business_updated_idx
  on public.attendance (business_id, updated_at desc);
create index if not exists shifts_business_start_idx
  on public.shifts (business_id, starts_at);
create index if not exists shifts_personnel_idx
  on public.shifts (personnel_id);
create index if not exists invoices_business_issued_idx
  on public.invoices (business_id, issued_at desc);
create index if not exists invoices_business_status_idx
  on public.invoices (business_id, status);
create index if not exists invoices_business_updated_idx
  on public.invoices (business_id, updated_at desc);
create index if not exists invoice_items_invoice_idx
  on public.invoice_items (invoice_id);
create index if not exists invoice_items_business_idx
  on public.invoice_items (business_id);
create index if not exists payrolls_business_period_idx
  on public.payrolls (business_id, period);
create index if not exists payrolls_personnel_idx
  on public.payrolls (personnel_id);
create index if not exists subscriptions_business_idx
  on public.subscriptions (business_id, status);
create index if not exists subscriptions_plan_idx
  on public.subscriptions (plan_id);
create index if not exists licenses_business_idx
  on public.licenses (business_id);
create index if not exists licenses_plan_idx
  on public.licenses (plan_id);
create index if not exists licenses_status_expiry_idx
  on public.licenses (status, expires_at);
create index if not exists license_devices_license_idx
  on public.license_devices (license_id);

-- ----------------------------------------------------------------------------
-- تریگر updated_at روی همه جدول‌ها
-- ----------------------------------------------------------------------------
do $$
declare
  t text;
begin
  foreach t in array array[
    'businesses', 'plans', 'profiles', 'personnel', 'attendance', 'shifts',
    'invoices', 'invoice_items', 'payrolls', 'subscriptions', 'licenses',
    'license_devices'
  ]
  loop
    execute format('drop trigger if exists trg_%s_updated_at on public.%I', t, t);
    execute format(
      'create trigger trg_%s_updated_at before update on public.%I
         for each row execute function public.set_updated_at()', t, t);
  end loop;
end;
$$;

-- جلوگیری از ارتقای نقش/کسب‌وکار توسط خود کاربر (فقط ادمین می‌تواند)
create or replace function public.guard_profile_privileges()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  if (new.role is distinct from old.role
      or new.business_id is distinct from old.business_id)
     and not exists (
       select 1 from public.profiles p
       where p.id = auth.uid() and p.role = 'admin' and p.is_active
     )
     and auth.role() <> 'service_role' then
    raise exception 'تغییر نقش یا کسب‌وکار فقط توسط مدیر سیستم ممکن است.';
  end if;
  return new;
end;
$$;

drop trigger if exists trg_profiles_guard on public.profiles;
create trigger trg_profiles_guard
  before update on public.profiles
  for each row execute function public.guard_profile_privileges();

-- ----------------------------------------------------------------------------
-- توابع کمکی RLS (security definer برای جلوگیری از بازگشت بی‌نهایت پالیسی)
-- ----------------------------------------------------------------------------
create or replace function public.current_business_id()
returns uuid
language sql
stable
security definer
set search_path = public
as $$
  select business_id from public.profiles
  where id = auth.uid() and is_active
  limit 1;
$$;

create or replace function public.is_admin()
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1 from public.profiles
    where id = auth.uid() and role = 'admin' and is_active
  );
$$;

-- ----------------------------------------------------------------------------
-- فعال‌سازی RLS
-- ----------------------------------------------------------------------------
alter table public.businesses      enable row level security;
alter table public.plans           enable row level security;
alter table public.profiles        enable row level security;
alter table public.personnel       enable row level security;
alter table public.attendance      enable row level security;
alter table public.shifts          enable row level security;
alter table public.invoices        enable row level security;
alter table public.invoice_items   enable row level security;
alter table public.payrolls        enable row level security;
alter table public.subscriptions   enable row level security;
alter table public.licenses        enable row level security;
alter table public.license_devices enable row level security;

-- ----------------------------------------------------------------------------
-- دسترسی‌های پایه (grant) — RLS روی آن‌ها اعمال می‌شود
-- ----------------------------------------------------------------------------
grant select, insert, update, delete on
  public.businesses, public.profiles, public.personnel, public.attendance,
  public.shifts, public.invoices, public.invoice_items, public.payrolls
  to authenticated;
grant select on public.plans to anon, authenticated;
grant select on public.subscriptions to authenticated;
-- licenses و license_devices عمداً grant مستقیم ندارند (فقط ادمین + RPC).

-- ----------------------------------------------------------------------------
-- پالیسی‌ها / policies
-- ----------------------------------------------------------------------------

-- کسب‌وکار: عضو همان کسب‌وکار، مالک، یا ادمین
drop policy if exists businesses_member_all on public.businesses;
create policy businesses_member_all on public.businesses
  for all to authenticated
  using (
    id = public.current_business_id()
    or owner_id = (select auth.uid())
    or public.is_admin()
  )
  with check (
    id = public.current_business_id()
    or owner_id = (select auth.uid())
    or public.is_admin()
  );

-- پروفایل: خود کاربر، اعضای همان کسب‌وکار (خواندن)، یا ادمین (کامل)
drop policy if exists profiles_select_own_or_business on public.profiles;
create policy profiles_select_own_or_business on public.profiles
  for select to authenticated
  using (
    id = (select auth.uid())
    or (business_id is not null and business_id = public.current_business_id())
    or public.is_admin()
  );

drop policy if exists profiles_insert_self on public.profiles;
create policy profiles_insert_self on public.profiles
  for insert to authenticated
  with check (id = (select auth.uid()) or public.is_admin());

drop policy if exists profiles_update_own_or_admin on public.profiles;
create policy profiles_update_own_or_admin on public.profiles
  for update to authenticated
  using (id = (select auth.uid()) or public.is_admin())
  with check (id = (select auth.uid()) or public.is_admin());

drop policy if exists profiles_delete_admin on public.profiles;
create policy profiles_delete_admin on public.profiles
  for delete to authenticated
  using (public.is_admin());

-- پلن‌ها: خواندن عمومی (صفحه قیمت‌گذاری)، نوشتن فقط ادمین
drop policy if exists plans_select_public on public.plans;
create policy plans_select_public on public.plans
  for select to anon, authenticated
  using (is_active or public.is_admin());

drop policy if exists plans_admin_all on public.plans;
create policy plans_admin_all on public.plans
  for all to authenticated
  using (public.is_admin())
  with check (public.is_admin());

-- جدول‌های داده کسب‌وکار: عضو همان کسب‌وکار یا ادمین (دسترسی کامل)
do $$
declare
  t text;
begin
  foreach t in array array[
    'personnel', 'attendance', 'shifts', 'invoices', 'invoice_items', 'payrolls'
  ]
  loop
    execute format('drop policy if exists %s_member_all on public.%I', t, t);
    execute format(
      'create policy %s_member_all on public.%I
         for all to authenticated
         using (business_id = public.current_business_id() or public.is_admin())
         with check (business_id = public.current_business_id() or public.is_admin())',
      t, t);
  end loop;
end;
$$;

-- اشتراک: عضو کسب‌وکار فقط می‌خواند؛ تغییر با ادمین/پرداخت سمت سرور
drop policy if exists subscriptions_select_member_or_admin on public.subscriptions;
create policy subscriptions_select_member_or_admin on public.subscriptions
  for select to authenticated
  using (business_id = public.current_business_id() or public.is_admin());

drop policy if exists subscriptions_admin_all on public.subscriptions;
create policy subscriptions_admin_all on public.subscriptions
  for all to authenticated
  using (public.is_admin())
  with check (public.is_admin());

-- لایسنس و دستگاه‌ها: فقط ادمین به‌صورت مستقیم؛ بقیه از RPC
drop policy if exists licenses_admin_all on public.licenses;
create policy licenses_admin_all on public.licenses
  for all to authenticated
  using (public.is_admin())
  with check (public.is_admin());

drop policy if exists license_devices_admin_all on public.license_devices;
create policy license_devices_admin_all on public.license_devices
  for all to authenticated
  using (public.is_admin())
  with check (public.is_admin());

-- ----------------------------------------------------------------------------
-- RPC اعتبارسنجی و فعال‌سازی لایسنس / validate_license
-- ورودی: کلید + اثرانگشت دستگاه. خروجی JSON با وضعیت و مشخصات پلن.
-- دستگاه جدید فقط وقتی ثبت می‌شود که لایسنس معتبر و ظرفیت خالی باشد.
-- وضعیت‌ها: ok | not_found | inactive | expired | device_limit | invalid_input
-- ----------------------------------------------------------------------------
create or replace function public.validate_license(
  p_key text,
  p_fingerprint text,
  p_device_name text default null,
  p_platform text default null
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_license public.licenses%rowtype;
  v_plan    public.plans%rowtype;
  v_devices int;
  v_known   boolean;
begin
  if p_key is null or length(trim(p_key)) < 8
     or p_fingerprint is null or length(trim(p_fingerprint)) < 8 then
    return jsonb_build_object('status', 'invalid_input');
  end if;

  select * into v_license
  from public.licenses
  where license_key = trim(p_key)
  for update;

  if not found then
    return jsonb_build_object('status', 'not_found');
  end if;

  select * into v_plan from public.plans where id = v_license.plan_id;

  if v_license.status <> 'active' then
    return jsonb_build_object(
      'status', 'inactive',
      'license_status', v_license.status,
      'plan_code', v_plan.code,
      'plan_name_fa', v_plan.name_fa,
      'expires_at', v_license.expires_at
    );
  end if;

  if v_license.expires_at is not null and v_license.expires_at <= now() then
    update public.licenses set status = 'expired' where id = v_license.id;
    return jsonb_build_object(
      'status', 'expired',
      'plan_code', v_plan.code,
      'plan_name_fa', v_plan.name_fa,
      'expires_at', v_license.expires_at
    );
  end if;

  select count(*) into v_devices
  from public.license_devices where license_id = v_license.id;

  select exists (
    select 1 from public.license_devices
    where license_id = v_license.id and fingerprint = trim(p_fingerprint)
  ) into v_known;

  if not v_known and v_devices >= v_license.max_devices then
    return jsonb_build_object(
      'status', 'device_limit',
      'plan_code', v_plan.code,
      'plan_name_fa', v_plan.name_fa,
      'max_devices', v_license.max_devices,
      'device_count', v_devices,
      'expires_at', v_license.expires_at
    );
  end if;

  -- ثبت/به‌روزرسانی دستگاه
  insert into public.license_devices (license_id, fingerprint, device_name, platform)
  values (v_license.id, trim(p_fingerprint), p_device_name, p_platform)
  on conflict (license_id, fingerprint) do update
    set last_seen_at = now(),
        device_name = coalesce(excluded.device_name, public.license_devices.device_name),
        platform = coalesce(excluded.platform, public.license_devices.platform);

  if v_license.activated_at is null then
    update public.licenses set activated_at = now() where id = v_license.id;
  end if;

  select count(*) into v_devices
  from public.license_devices where license_id = v_license.id;

  return jsonb_build_object(
    'status', 'ok',
    'plan_code', v_plan.code,
    'plan_name_fa', v_plan.name_fa,
    'features', v_plan.features,
    'max_personnel', v_plan.max_personnel,
    'max_branches', v_plan.max_branches,
    'max_devices', v_license.max_devices,
    'device_count', v_devices,
    'business_id', v_license.business_id,
    'expires_at', v_license.expires_at,
    'activated_at', coalesce(v_license.activated_at, now())
  );
end;
$$;

revoke all on function public.validate_license(text, text, text, text) from public;
grant execute on function public.validate_license(text, text, text, text)
  to anon, authenticated;


-- مشتریان
create table if not exists public.customers (
  id           uuid primary key default gen_random_uuid(),
  business_id  uuid not null references public.businesses (id) on delete cascade,
  local_id     text check (local_id is null or length(trim(local_id)) between 1 and 180),
  name         text not null check (length(trim(name)) between 1 and 160),
  phone        text,
  address      text,
  national_id  text,
  notes        text,
  payload      jsonb not null default '{}'::jsonb
               check (jsonb_typeof(payload) = 'object'),
  deleted_at   timestamptz,
  created_at   timestamptz not null default now(),
  updated_at   timestamptz not null default now(),
  unique (business_id, local_id)
);

-- اتصال فاکتور به مشتری (مشتری دارای فاکتور حذف نمی‌شود)
alter table public.invoices
  add column if not exists customer_id uuid
  references public.customers (id) on delete restrict;
-- فروش نقدی مشتری ثبت‌شده ندارد؛ پس customer_id می‌تواند خالی باشد.
alter table public.invoices
  alter column customer_id drop not null;

-- پرداخت‌های هر فاکتور
create table if not exists public.payments (
  id           uuid primary key default gen_random_uuid(),
  business_id  uuid not null references public.businesses (id) on delete cascade,
  invoice_id   uuid not null references public.invoices (id) on delete cascade,
  local_id     text check (local_id is null or length(trim(local_id)) between 1 and 180),
  amount       numeric(18, 2) not null check (amount > 0),
  paid_at      timestamptz not null default now(),
  method       text not null default 'cash'
               check (method in ('cash', 'card', 'transfer', 'online', 'other')),
  note         text,
  payload      jsonb not null default '{}'::jsonb
               check (jsonb_typeof(payload) = 'object'),
  deleted_at   timestamptz,
  created_at   timestamptz not null default now(),
  updated_at   timestamptz not null default now(),
  unique (business_id, local_id)
);

create index if not exists customers_business_name_idx
  on public.customers (business_id, name);
create index if not exists customers_business_phone_idx
  on public.customers (business_id, phone);
create index if not exists invoices_customer_idx
  on public.invoices (customer_id);
create index if not exists payments_invoice_idx
  on public.payments (invoice_id, paid_at desc);
create index if not exists payments_business_paid_idx
  on public.payments (business_id, paid_at desc);

drop trigger if exists trg_customers_updated_at on public.customers;
create trigger trg_customers_updated_at
  before update on public.customers
  for each row execute function public.set_updated_at();

drop trigger if exists trg_payments_updated_at on public.payments;
create trigger trg_payments_updated_at
  before update on public.payments
  for each row execute function public.set_updated_at();

alter table public.customers enable row level security;
alter table public.payments  enable row level security;

grant select, insert, update, delete on
  public.customers, public.payments to authenticated;

drop policy if exists customers_member_all on public.customers;
create policy customers_member_all on public.customers
  for all to authenticated
  using (business_id = public.current_business_id() or public.is_admin())
  with check (business_id = public.current_business_id() or public.is_admin());

drop policy if exists payments_member_all on public.payments;
create policy payments_member_all on public.payments
  for all to authenticated
  using (business_id = public.current_business_id() or public.is_admin())
  with check (business_id = public.current_business_id() or public.is_admin());

-- پروژه‌ها
create table if not exists public.projects (
  id           uuid primary key default gen_random_uuid(),
  business_id  uuid not null references public.businesses (id) on delete cascade,
  local_id     text check (local_id is null or length(trim(local_id)) between 1 and 180),
  customer_id  uuid references public.customers (id) on delete set null,
  title        text not null check (length(trim(title)) between 1 and 200),
  description  text,
  status       text not null default 'active'
               check (status in ('planned', 'active', 'on_hold', 'done', 'cancelled')),
  starts_at    date,
  ends_at      date,
  budget       numeric(18, 2) not null default 0,
  payload      jsonb not null default '{}'::jsonb
               check (jsonb_typeof(payload) = 'object'),
  deleted_at   timestamptz,
  created_at   timestamptz not null default now(),
  updated_at   timestamptz not null default now(),
  unique (business_id, local_id),
  check (ends_at is null or starts_at is null or ends_at >= starts_at)
);

-- اتصال فاکتور به پروژه (اختیاری)
alter table public.invoices
  add column if not exists project_id uuid
  references public.projects (id) on delete set null;

-- مصالح/مواد مصرفی پروژه
create table if not exists public.project_materials (
  id           uuid primary key default gen_random_uuid(),
  business_id  uuid not null references public.businesses (id) on delete cascade,
  project_id   uuid not null references public.projects (id) on delete cascade,
  local_id     text check (local_id is null or length(trim(local_id)) between 1 and 180),
  title        text not null,
  unit         text,
  quantity     numeric(12, 3) not null default 1 check (quantity > 0),
  unit_price   numeric(18, 2) not null default 0,
  total        numeric(18, 2) not null default 0,
  payload      jsonb not null default '{}'::jsonb
               check (jsonb_typeof(payload) = 'object'),
  deleted_at   timestamptz,
  created_at   timestamptz not null default now(),
  updated_at   timestamptz not null default now(),
  unique (business_id, local_id)
);

-- پرسنل تخصیص‌یافته به پروژه
create table if not exists public.project_personnel (
  id             uuid primary key default gen_random_uuid(),
  business_id    uuid not null references public.businesses (id) on delete cascade,
  project_id     uuid not null references public.projects (id) on delete cascade,
  personnel_id   uuid references public.personnel (id) on delete set null,
  personnel_local_id text,
  local_id       text check (local_id is null or length(trim(local_id)) between 1 and 180),
  role_title     text,
  daily_rate     numeric(18, 2) not null default 0,
  days           numeric(8, 2) not null default 0,
  payload        jsonb not null default '{}'::jsonb
                 check (jsonb_typeof(payload) = 'object'),
  deleted_at     timestamptz,
  created_at     timestamptz not null default now(),
  updated_at     timestamptz not null default now(),
  unique (business_id, local_id)
);

-- هزینه‌های پروژه
create table if not exists public.project_expenses (
  id           uuid primary key default gen_random_uuid(),
  business_id  uuid not null references public.businesses (id) on delete cascade,
  project_id   uuid not null references public.projects (id) on delete cascade,
  local_id     text check (local_id is null or length(trim(local_id)) between 1 and 180),
  title        text not null,
  category     text,
  amount       numeric(18, 2) not null check (amount >= 0),
  spent_at     timestamptz not null default now(),
  note         text,
  payload      jsonb not null default '{}'::jsonb
               check (jsonb_typeof(payload) = 'object'),
  deleted_at   timestamptz,
  created_at   timestamptz not null default now(),
  updated_at   timestamptz not null default now(),
  unique (business_id, local_id)
);

create index if not exists projects_business_status_idx
  on public.projects (business_id, status);
create index if not exists projects_customer_idx
  on public.projects (customer_id);
create index if not exists invoices_project_idx
  on public.invoices (project_id);
create index if not exists project_materials_project_idx
  on public.project_materials (project_id);
create index if not exists project_materials_business_idx
  on public.project_materials (business_id);
create index if not exists project_personnel_project_idx
  on public.project_personnel (project_id);
create index if not exists project_personnel_personnel_idx
  on public.project_personnel (personnel_id);
create index if not exists project_personnel_business_idx
  on public.project_personnel (business_id);
create index if not exists project_expenses_project_idx
  on public.project_expenses (project_id, spent_at desc);
create index if not exists project_expenses_business_idx
  on public.project_expenses (business_id, spent_at desc);

do $$
declare
  t text;
begin
  foreach t in array array[
    'projects', 'project_materials', 'project_personnel', 'project_expenses'
  ]
  loop
    execute format('drop trigger if exists trg_%s_updated_at on public.%I', t, t);
    execute format(
      'create trigger trg_%s_updated_at before update on public.%I
         for each row execute function public.set_updated_at()', t, t);
    execute format('alter table public.%I enable row level security', t);
    execute format(
      'grant select, insert, update, delete on public.%I to authenticated', t);
    execute format('drop policy if exists %s_member_all on public.%I', t, t);
    execute format(
      'create policy %s_member_all on public.%I
         for all to authenticated
         using (business_id = public.current_business_id() or public.is_admin())
         with check (business_id = public.current_business_id() or public.is_admin())',
      t, t);
  end loop;
end;
$$;

-- چک‌ها (دریافتی / پرداختی)
create table if not exists public.checks (
  id             uuid primary key default gen_random_uuid(),
  business_id    uuid not null references public.businesses (id) on delete cascade,
  customer_id    uuid references public.customers (id) on delete set null,
  invoice_id     uuid references public.invoices (id) on delete set null,
  project_id     uuid references public.projects (id) on delete set null,
  local_id       text check (local_id is null or length(trim(local_id)) between 1 and 180),
  kind           text not null default 'received'
                 check (kind in ('received', 'issued')),
  amount         numeric(18, 2) not null check (amount > 0),
  bank           text,
  check_number   text,
  due_date       date,
  status         text not null default 'pending'
                 check (status in ('pending', 'deposited', 'cleared', 'bounced', 'cancelled')),
  photo_url      text,
  reminder_days  int not null default 3 check (reminder_days between 0 and 90),
  note           text,
  payload        jsonb not null default '{}'::jsonb
                 check (jsonb_typeof(payload) = 'object'),
  deleted_at     timestamptz,
  created_at     timestamptz not null default now(),
  updated_at     timestamptz not null default now(),
  unique (business_id, local_id)
);

create index if not exists checks_business_due_idx
  on public.checks (business_id, due_date);
create index if not exists checks_business_status_idx
  on public.checks (business_id, status);
create index if not exists checks_customer_idx
  on public.checks (customer_id);
create index if not exists checks_invoice_idx
  on public.checks (invoice_id);
create index if not exists checks_project_idx
  on public.checks (project_id);

drop trigger if exists trg_checks_updated_at on public.checks;
create trigger trg_checks_updated_at
  before update on public.checks
  for each row execute function public.set_updated_at();

alter table public.checks enable row level security;

grant select, insert, update, delete on public.checks to authenticated;

drop policy if exists checks_member_all on public.checks;
create policy checks_member_all on public.checks
  for all to authenticated
  using (business_id = public.current_business_id() or public.is_admin())
  with check (business_id = public.current_business_id() or public.is_admin());

-- نسخه‌های منتشرشده برنامه (به‌روزرسانی داخل برنامه)
create table if not exists public.app_versions (
  id            uuid primary key default gen_random_uuid(),
  app           text not null default 'personnel',
  version       text not null,               -- مثل 1.1.0
  build         int not null default 1,
  min_supported text,                        -- پایین‌تر از این، به‌روزرسانی اجباری است
  changelog_fa  text,
  download_url  text,
  force_update  boolean not null default false,
  created_at    timestamptz not null default now(),
  unique (app, build)
);

create index if not exists app_versions_app_build_idx
  on public.app_versions (app, build desc);

alter table public.app_versions enable row level security;

grant select on public.app_versions to anon, authenticated;
grant insert, update, delete on public.app_versions to authenticated;

-- خواندن عمومی (بررسی نسخه بدون ورود)، نوشتن فقط ادمین
drop policy if exists app_versions_select_public on public.app_versions;
create policy app_versions_select_public on public.app_versions
  for select to anon, authenticated
  using (true);

drop policy if exists app_versions_admin_write on public.app_versions;
create policy app_versions_admin_write on public.app_versions
  for all to authenticated
  using (public.is_admin())
  with check (public.is_admin());

-- ----------------------------------------------------------------------------
-- Realtime برای فاکتور و حضور و غیاب (همگام‌سازی زنده)
-- ----------------------------------------------------------------------------
do $$
begin
  begin
    alter publication supabase_realtime add table public.invoices;
  exception when duplicate_object then null;
  end;
  begin
    alter publication supabase_realtime add table public.attendance;
  exception when duplicate_object then null;
  end;
end;
$$;

-- ----------------------------------------------------------------------------
-- داده اولیه پلن‌ها (پیکربندی محصول، نه داده نمونه کسب‌وکار)
-- قیمت‌ها به تومان و قابل ویرایش توسط ادمین.
-- ----------------------------------------------------------------------------
insert into public.plans
  (code, name_fa, description_fa, price_monthly, price_yearly,
   max_personnel, max_devices, max_branches, features, sort_order)
values
  ('basic', 'پایه', 'برای مجموعه‌های کوچک و شروع کار',
   290000, 2900000, 10, 1, 1,
   '{"ai": false, "reports": false, "multi_branch": false,
     "cloud_sync": true, "sms": false, "online_booking": true}'::jsonb, 1),
  ('pro', 'حرفه‌ای', 'برای مجموعه‌های در حال رشد',
   590000, 5900000, 50, 3, 1,
   '{"ai": true, "reports": true, "multi_branch": false,
     "cloud_sync": true, "sms": true, "online_booking": true}'::jsonb, 2),
  ('enterprise', 'سازمانی', 'چندشعبه‌ای و بدون محدودیت پرسنل',
   1290000, 12900000, null, 10, 10,
   '{"ai": true, "reports": true, "multi_branch": true,
     "cloud_sync": true, "sms": true, "online_booking": true}'::jsonb, 3)
on conflict (code) do update set
  name_fa = excluded.name_fa,
  description_fa = excluded.description_fa,
  price_monthly = excluded.price_monthly,
  price_yearly = excluded.price_yearly,
  max_personnel = excluded.max_personnel,
  max_devices = excluded.max_devices,
  max_branches = excluded.max_branches,
  features = excluded.features,
  sort_order = excluded.sort_order,
  is_active = true;

-- ----------------------------------------------------------------------------
-- ساخت اولین ادمین (دستی، بعد از ساخت کاربر در Auth):
--   insert into public.profiles (id, role, email)
--   values ('<AUTH_USER_UUID>', 'admin', 'admin@example.com')
--   on conflict (id) do update set role = 'admin';
--
-- ساخت لایسنس نمونه (دستی توسط ادمین):
--   insert into public.licenses (license_key, plan_id, max_devices, expires_at)
--   select 'DT-' || upper(substr(md5(random()::text), 1, 16)), id, 3,
--          now() + interval '1 year'
--   from public.plans where code = 'pro';
-- ============================================================================

-- ============================================================================
-- پیش‌فاکتورها و انبارداری
-- ============================================================================
create table if not exists public.quotations (
  id uuid primary key default gen_random_uuid(),
  business_id uuid not null references public.businesses(id) on delete cascade,
  customer_id uuid references public.customers(id) on delete restrict,
  converted_invoice_id uuid references public.invoices(id) on delete set null,
  local_id text, number text, status text not null default 'draft'
    check (status in ('draft','sent','accepted','rejected','expired')),
  issue_date date, valid_until date, total numeric(18,2) not null default 0,
  letterhead text, notes text, payload jsonb not null default '{}'::jsonb,
  deleted_at timestamptz, created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(), unique (business_id, local_id)
);
create table if not exists public.quotation_items (
  id uuid primary key default gen_random_uuid(),
  business_id uuid not null references public.businesses(id) on delete cascade,
  quotation_id uuid not null references public.quotations(id) on delete cascade,
  name text not null, quantity numeric(18,3) not null default 1, unit text,
  unit_price numeric(18,2) not null default 0, discount numeric(18,2) not null default 0,
  tax_rate numeric(6,2) not null default 0, payload jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now(), updated_at timestamptz not null default now()
);
create table if not exists public.inventory_items (
  id uuid primary key default gen_random_uuid(),
  business_id uuid not null references public.businesses(id) on delete cascade,
  local_id text, name text not null, sku text, unit text,
  stock_qty numeric(18,3) not null default 0, min_stock numeric(18,3) not null default 0,
  purchase_price numeric(18,2) not null default 0, sale_price numeric(18,2) not null default 0,
  payload jsonb not null default '{}'::jsonb, deleted_at timestamptz,
  created_at timestamptz not null default now(), updated_at timestamptz not null default now(),
  unique (business_id, local_id)
);
create table if not exists public.stock_movements (
  id uuid primary key default gen_random_uuid(),
  business_id uuid not null references public.businesses(id) on delete cascade,
  item_id uuid not null references public.inventory_items(id) on delete cascade,
  invoice_id uuid references public.invoices(id) on delete set null,
  project_id uuid references public.projects(id) on delete set null,
  kind text not null check (kind in ('in','out','adjust')),
  quantity numeric(18,3) not null, note text,
  payload jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now(), updated_at timestamptz not null default now()
);
create index if not exists quotations_business_status_idx on public.quotations(business_id,status);
create index if not exists quotations_customer_idx on public.quotations(customer_id);
create index if not exists quotation_items_quotation_idx on public.quotation_items(quotation_id);
create index if not exists inventory_business_idx on public.inventory_items(business_id);
create index if not exists stock_movements_item_idx on public.stock_movements(item_id,created_at);
do $$
declare t text;
begin
  foreach t in array array['quotations','quotation_items','inventory_items','stock_movements'] loop
    execute format('drop trigger if exists trg_%s_updated_at on public.%I', t, t);
    execute format('create trigger trg_%s_updated_at before update on public.%I for each row execute function public.set_updated_at()', t, t);
    execute format('alter table public.%I enable row level security', t);
    execute format('grant select, insert, update, delete on public.%I to authenticated', t);
    execute format('drop policy if exists %s_member_all on public.%I', t, t);
    execute format('create policy %s_member_all on public.%I for all to authenticated using (business_id = public.current_business_id() or public.is_admin()) with check (business_id = public.current_business_id() or public.is_admin())', t, t);
  end loop;
end $$;

-- مرخصی‌ها
create table if not exists public.leave_requests (
  id uuid primary key default gen_random_uuid(),
  business_id uuid not null references public.businesses(id) on delete cascade,
  personnel_id uuid references public.personnel(id) on delete set null,
  local_id text, leave_type text not null default 'annual'
    check (leave_type in ('annual','sick','unpaid','hourly')),
  from_date date not null, to_date date not null, hours numeric(8,2) not null default 0,
  status text not null default 'pending' check (status in ('pending','approved','rejected')),
  overtime_comp_hours numeric(8,2) not null default 0, note text,
  payload jsonb not null default '{}'::jsonb, deleted_at timestamptz,
  created_at timestamptz not null default now(), updated_at timestamptz not null default now(),
  unique (business_id, local_id)
);
alter table public.personnel add column if not exists annual_leave_quota_days numeric(8,2) not null default 26;
create index if not exists leave_requests_business_status_idx on public.leave_requests(business_id,status);
create index if not exists leave_requests_personnel_idx on public.leave_requests(personnel_id);
drop trigger if exists trg_leave_requests_updated_at on public.leave_requests;
create trigger trg_leave_requests_updated_at before update on public.leave_requests
  for each row execute function public.set_updated_at();
alter table public.leave_requests enable row level security;
grant select, insert, update, delete on public.leave_requests to authenticated;
drop policy if exists leave_requests_member_all on public.leave_requests;
create policy leave_requests_member_all on public.leave_requests for all to authenticated
  using (business_id = public.current_business_id() or public.is_admin())
  with check (business_id = public.current_business_id() or public.is_admin());

-- ============================================================================
-- DataDate readiness: annual sales plans, push device tokens, subscription
-- orders, realtime publication and a boolean-only readiness RPC.
--
-- Run after supabase/schema.sql. This file is idempotent and can be re-run.
-- Never put service_role / sb_secret / VAPID private keys in the client app.
-- ============================================================================

create extension if not exists pgcrypto;

-- ----------------------------------------------------------------------------
-- Annual-only sales model: one product, all features, two devices.
-- Duration offers are 1/2/3 years. Legacy basic/pro/enterprise rows are kept
-- for historical foreign keys but deactivated.
-- ----------------------------------------------------------------------------
alter table public.plans drop constraint if exists plans_code_check;
alter table public.plans
  add column if not exists duration_years int not null default 1
    check (duration_years between 1 and 10);
alter table public.plans
  add column if not exists discount_percent numeric(5,2) not null default 0
    check (discount_percent between 0 and 90);
alter table public.plans
  add column if not exists total_price_toman bigint
    check (total_price_toman is null or total_price_toman >= 0);

update public.plans
set is_active = false
where code in ('basic', 'pro', 'enterprise');

insert into public.plans (
  code, name_fa, description_fa, price_monthly, price_yearly,
  total_price_toman, duration_years, discount_percent,
  max_personnel, max_devices, max_branches, features, sort_order, is_active
)
values
  (
    'annual_1', 'لایسنس سالانه', 'همه امکانات، دو دستگاه، یک سال',
    0, 4900000, 4900000, 1, 0, null, 2, 1,
    '{"all_features": true, "personnel": true, "attendance": true,
      "invoices": true, "ai": true, "reports": true,
      "cloud_sync": true, "backup": true}'::jsonb,
    10, true
  ),
  (
    'annual_2', 'لایسنس دوساله', 'همه امکانات، دو دستگاه، دو سال با ۵٪ تخفیف',
    0, 4655000, 9310000, 2, 5, null, 2, 1,
    '{"all_features": true, "personnel": true, "attendance": true,
      "invoices": true, "ai": true, "reports": true,
      "cloud_sync": true, "backup": true}'::jsonb,
    11, true
  ),
  (
    'annual_3', 'لایسنس سه‌ساله', 'همه امکانات، دو دستگاه، سه سال با ۱۰٪ تخفیف',
    0, 4410000, 13230000, 3, 10, null, 2, 1,
    '{"all_features": true, "personnel": true, "attendance": true,
      "invoices": true, "ai": true, "reports": true,
      "cloud_sync": true, "backup": true}'::jsonb,
    12, true
  )
on conflict (code) do update set
  name_fa = excluded.name_fa,
  description_fa = excluded.description_fa,
  price_monthly = excluded.price_monthly,
  price_yearly = excluded.price_yearly,
  total_price_toman = excluded.total_price_toman,
  duration_years = excluded.duration_years,
  discount_percent = excluded.discount_percent,
  max_personnel = excluded.max_personnel,
  max_devices = excluded.max_devices,
  max_branches = excluded.max_branches,
  features = excluded.features,
  sort_order = excluded.sort_order,
  is_active = true;

-- ----------------------------------------------------------------------------
-- Push device registrations. The client stores only its own subscription;
-- sending is done server-side (Edge Function / FCM / APNs) with secrets that
-- never ship in the app.
-- ----------------------------------------------------------------------------
create table if not exists public.device_tokens (
  id uuid primary key default gen_random_uuid(),
  business_id uuid not null references public.businesses(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  platform text not null check (platform in ('web', 'android', 'ios')),
  token text not null check (length(trim(token)) between 8 and 4096),
  endpoint text,
  subscription jsonb not null default '{}'::jsonb
    check (jsonb_typeof(subscription) = 'object'),
  preferences jsonb not null default '{}'::jsonb
    check (jsonb_typeof(preferences) = 'object'),
  is_active boolean not null default true,
  last_seen_at timestamptz not null default now(),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (business_id, token)
);

create index if not exists device_tokens_business_active_idx
  on public.device_tokens (business_id, is_active, last_seen_at desc);
create index if not exists device_tokens_user_idx
  on public.device_tokens (user_id, is_active);

drop trigger if exists trg_device_tokens_updated_at on public.device_tokens;
create trigger trg_device_tokens_updated_at
  before update on public.device_tokens
  for each row execute function public.set_updated_at();

alter table public.device_tokens enable row level security;
grant select, insert, update, delete on public.device_tokens to authenticated;

drop policy if exists device_tokens_own_or_admin on public.device_tokens;
create policy device_tokens_own_or_admin on public.device_tokens
  for all to authenticated
  using (user_id = (select auth.uid()) or public.is_admin())
  with check (
    public.is_admin()
    or (
      user_id = (select auth.uid())
      and business_id = public.current_business_id()
    )
  );

-- ----------------------------------------------------------------------------
-- Subscription orders. A signed-in business member can create a pending
-- order whose amount must match the active server plan. Only an admin (or a
-- server-side payment webhook using service_role) can mark it paid/fulfilled.
-- ----------------------------------------------------------------------------
create table if not exists public.subscription_orders (
  id uuid primary key default gen_random_uuid(),
  business_id uuid not null references public.businesses(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete restrict,
  plan_code text not null references public.plans(code) on delete restrict,
  duration_years int not null check (duration_years between 1 and 10),
  amount_toman bigint not null check (amount_toman >= 0),
  currency text not null default 'IRT' check (currency = 'IRT'),
  status text not null default 'pending'
    check (status in ('pending', 'paid', 'fulfilled', 'cancelled', 'expired')),
  payment_provider text,
  payment_reference text,
  payment_url text,
  customer_name text,
  customer_phone text,
  payload jsonb not null default '{}'::jsonb
    check (jsonb_typeof(payload) = 'object'),
  paid_at timestamptz,
  fulfilled_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists subscription_orders_business_idx
  on public.subscription_orders (business_id, created_at desc);
create index if not exists subscription_orders_status_idx
  on public.subscription_orders (status, created_at desc);
create unique index if not exists subscription_orders_payment_reference_idx
  on public.subscription_orders (payment_provider, payment_reference)
  where payment_reference is not null;

drop trigger if exists trg_subscription_orders_updated_at
  on public.subscription_orders;
create trigger trg_subscription_orders_updated_at
  before update on public.subscription_orders
  for each row execute function public.set_updated_at();

alter table public.subscription_orders enable row level security;
grant select, insert, update, delete on public.subscription_orders
  to authenticated;

drop policy if exists subscription_orders_select_member_or_admin
  on public.subscription_orders;
create policy subscription_orders_select_member_or_admin
  on public.subscription_orders
  for select to authenticated
  using (
    business_id = public.current_business_id()
    or public.is_admin()
  );

drop policy if exists subscription_orders_insert_member
  on public.subscription_orders;
create policy subscription_orders_insert_member
  on public.subscription_orders
  for insert to authenticated
  with check (
    user_id = (select auth.uid())
    and business_id = public.current_business_id()
    and status = 'pending'
    and paid_at is null
    and fulfilled_at is null
    and exists (
      select 1
      from public.plans p
      where p.code = subscription_orders.plan_code
        and p.is_active
        and p.duration_years = subscription_orders.duration_years
        and p.total_price_toman = subscription_orders.amount_toman
        and p.max_devices = 2
    )
  );

drop policy if exists subscription_orders_admin_update
  on public.subscription_orders;
create policy subscription_orders_admin_update
  on public.subscription_orders
  for update to authenticated
  using (public.is_admin())
  with check (public.is_admin());

drop policy if exists subscription_orders_admin_delete
  on public.subscription_orders;
create policy subscription_orders_admin_delete
  on public.subscription_orders
  for delete to authenticated
  using (public.is_admin());

-- ----------------------------------------------------------------------------
-- Realtime publication for the collections the app syncs.
-- ----------------------------------------------------------------------------
do $$
declare
  t text;
begin
  foreach t in array array[
    'invoices', 'attendance', 'personnel', 'customers', 'checks',
    'projects', 'quotations', 'inventory_items', 'leave_requests'
  ]
  loop
    if to_regclass('public.' || t) is not null then
      begin
        execute format('alter publication supabase_realtime add table public.%I', t);
      exception when duplicate_object then null;
      end;
    end if;
  end loop;
end;
$$;

-- ----------------------------------------------------------------------------
-- Boolean-only readiness probe for the signed-in app. It exposes no rows,
-- counts, keys or business data.
-- ----------------------------------------------------------------------------
create or replace function public.datadate_readiness()
returns jsonb
language sql
stable
security definer
set search_path = public, pg_catalog
as $$
  with required(table_name) as (
    values
      ('businesses'), ('plans'), ('profiles'), ('personnel'),
      ('attendance'), ('shifts'), ('invoices'), ('payrolls'),
      ('customers'), ('checks'), ('projects'), ('quotations'),
      ('inventory_items'), ('leave_requests'), ('licenses'),
      ('license_devices'), ('device_tokens'), ('subscription_orders')
  ),
  table_state as (
    select
      count(*) filter (where c.oid is not null) as present_count,
      count(*) filter (where c.oid is not null and c.relrowsecurity) as rls_count,
      count(*) as required_count
    from required r
    left join pg_class c
      on c.relname = r.table_name
     and c.relnamespace = 'public'::regnamespace
     and c.relkind in ('r', 'p')
  )
  select jsonb_build_object(
    'schema_ready',
      (select present_count = required_count from table_state)
      and to_regprocedure('public.validate_license(text,text,text,text)') is not null,
    'rls_ready',
      (select rls_count = required_count from table_state),
    'realtime_ready', (
      select count(*) = 2
      from pg_publication_tables
      where pubname = 'supabase_realtime'
        and schemaname = 'public'
        and tablename in ('invoices', 'attendance')
    ),
    'push_ready', to_regclass('public.device_tokens') is not null,
    'orders_ready',
      to_regclass('public.subscription_orders') is not null
      and exists (
        select 1 from public.plans
        where code in ('annual_1', 'annual_2', 'annual_3')
          and is_active and max_devices = 2
        having count(*) = 3
      )
  );
$$;

revoke all on function public.datadate_readiness() from public, anon;
grant execute on function public.datadate_readiness() to authenticated;
