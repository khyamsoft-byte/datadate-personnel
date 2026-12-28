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
