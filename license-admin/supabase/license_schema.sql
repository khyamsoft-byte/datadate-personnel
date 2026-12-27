-- DataDate license-admin schema (run in Supabase SQL Editor of the SAME project
-- as the personnel app). Never put service_role / sb_secret keys in the app.
-- Admin = profiles.role = 'admin' OR app_metadata.role = 'admin'.

create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  email text,
  role text not null default 'user',
  business_id uuid,
  created_at timestamptz not null default now()
);

create table if not exists public.licenses (
  id uuid primary key default gen_random_uuid(),
  key text not null unique check (key ~ '^DD-[A-Z0-9]{4}-[A-Z0-9]{4}-[A-Z0-9]{4}$'),
  plan text not null default 'پایه',
  status text not null default 'active' check (status in ('active','suspended','expired')),
  starts_at timestamptz not null default now(),
  expires_at timestamptz,
  max_devices int not null default 1 check (max_devices > 0),
  max_users int not null default 3 check (max_users > 0),
  business_id uuid references public.businesses(id) on delete set null,
  business_name text,
  contact_email text,
  price numeric not null default 0 check (price >= 0),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index if not exists licenses_status_idx on public.licenses(status);
create index if not exists licenses_business_idx on public.licenses(business_id);
create index if not exists licenses_expires_idx on public.licenses(expires_at);

create table if not exists public.license_devices (
  id uuid primary key default gen_random_uuid(),
  license_id uuid not null references public.licenses(id) on delete cascade,
  device_fingerprint text not null,
  device_name text,
  activated_at timestamptz not null default now(),
  last_seen_at timestamptz,
  unique (license_id, device_fingerprint)
);

create table if not exists public.plans (
  id uuid primary key default gen_random_uuid(),
  name text not null unique,
  price numeric not null default 0 check (price >= 0),
  duration_days int not null default 30 check (duration_days > 0),
  max_devices int not null default 1 check (max_devices > 0),
  max_users int not null default 3 check (max_users > 0),
  description text default '',
  is_active boolean not null default true,
  created_at timestamptz not null default now()
);

create table if not exists public.app_versions (
  id uuid primary key default gen_random_uuid(),
  app text not null check (app in ('personnel','license-admin')),
  version text not null check (version ~ '^\d+\.\d+\.\d+$'),
  build int not null default 1 check (build > 0),
  min_supported text check (min_supported is null or min_supported ~ '^\d+\.\d+\.\d+$'),
  changelog_fa text default '',
  download_url text,
  force_update boolean not null default false,
  created_at timestamptz not null default now(),
  unique (app, version, build)
);

-- Optional fallback store for plan definitions (key/value jsonb).
create table if not exists public.settings (
  key text primary key,
  value jsonb,
  updated_at timestamptz not null default now()
);

create or replace function public.is_admin()
returns boolean language sql stable security definer set search_path = public as $$
  select coalesce((auth.jwt() -> 'app_metadata' ->> 'role') = 'admin', false)
      or exists (select 1 from public.profiles p where p.id = auth.uid() and p.role = 'admin');
$$;

alter table public.profiles enable row level security;
alter table public.licenses enable row level security;
alter table public.license_devices enable row level security;
alter table public.plans enable row level security;
alter table public.app_versions enable row level security;
alter table public.settings enable row level security;

grant select, insert, update, delete on public.licenses, public.license_devices,
  public.plans, public.app_versions, public.settings to authenticated;
grant select on public.profiles to authenticated;

-- profiles: read own row (admin check) or admin reads all.
drop policy if exists profiles_read_self_or_admin on public.profiles;
create policy profiles_read_self_or_admin on public.profiles
  for select to authenticated using (id = auth.uid() or public.is_admin());

-- Admin-only full access for license management tables.
do $$
declare t text;
begin
  foreach t in array array['licenses','license_devices','plans','app_versions','settings']
  loop
    execute format('drop policy if exists %I_admin_all on public.%I', t, t);
    execute format(
      'create policy %I_admin_all on public.%I for all to authenticated using (public.is_admin()) with check (public.is_admin())',
      t, t);
  end loop;
end $$;

-- app_versions must also be readable by signed-in app users (update check).
drop policy if exists app_versions_read_authenticated on public.app_versions;
create policy app_versions_read_authenticated on public.app_versions
  for select to authenticated using (true);

-- Make yourself admin (replace the email):
-- insert into public.profiles (id, email, role)
-- select id, email, 'admin' from auth.users where email = 'admin@example.com'
-- on conflict (id) do update set role = 'admin', email = excluded.email;
