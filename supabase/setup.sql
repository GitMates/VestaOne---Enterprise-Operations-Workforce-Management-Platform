-- VestaOne Database Setup
-- Run this in Supabase SQL Editor (Dashboard > SQL Editor)

-- ============================================================
-- TABLE: profiles
-- ============================================================
create table if not exists public.profiles (
  id uuid references auth.users(id) on delete cascade primary key,
  employee_code text unique not null,
  full_name text not null,
  email text not null,
  mobile text,
  role_id text not null default 'employee'
    check (role_id in ('md', 'gm', 'hod', 'employee')),
  department_id text,
  designation text,
  reporting_manager_id uuid references public.profiles(id) on delete set null,
  joining_date date default current_date,
  status text not null default 'pending'
    check (status in ('active', 'pending', 'inactive')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

-- ============================================================
-- TABLE: org_settings (singleton)
-- ============================================================
create table if not exists public.org_settings (
  id int primary key default 1 check (id = 1),
  org_name text not null default 'Vesta',
  org_secret_code text not null default 'VESTA-2026',
  timezone text not null default 'Asia/Kolkata',
  date_format text not null default 'dd/MM/yyyy',
  updated_by uuid references public.profiles(id),
  updated_at timestamptz not null default now()
);

-- ============================================================
-- ROW LEVEL SECURITY
-- ============================================================
alter table public.profiles enable row level security;
alter table public.org_settings enable row level security;

create policy "profiles_select_authenticated"
  on public.profiles for select to authenticated using (true);

create policy "profiles_insert_own"
  on public.profiles for insert to authenticated
  with check (id = auth.uid());

create policy "profiles_update_own"
  on public.profiles for update to authenticated
  using (id = auth.uid());

create policy "profiles_update_md"
  on public.profiles for update to authenticated
  using (
    exists (
      select 1 from public.profiles
      where id = auth.uid() and role_id = 'md' and status = 'active'
    )
  );

create policy "profiles_delete_md"
  on public.profiles for delete to authenticated
  using (
    exists (
      select 1 from public.profiles
      where id = auth.uid() and role_id = 'md' and status = 'active'
    )
  );

create policy "org_settings_select_authenticated"
  on public.org_settings for select to authenticated using (true);

create policy "org_settings_insert_bootstrap"
  on public.org_settings for insert to authenticated
  with check (not exists (select 1 from public.org_settings));

create policy "org_settings_update_md"
  on public.org_settings for update to authenticated
  using (
    exists (
      select 1 from public.profiles
      where id = auth.uid() and role_id = 'md' and status = 'active'
    )
  );

-- ============================================================
-- RPC FUNCTIONS
-- ============================================================
create or replace function public.is_org_bootstrapped()
returns boolean language plpgsql security definer as $$
begin
  return exists (select 1 from public.profiles);
end;
$$;

create or replace function public.verify_org_secret_code(code text)
returns boolean language plpgsql security definer as $$
begin
  return exists (
    select 1 from public.org_settings where org_secret_code = code
  );
end;
$$;

create or replace function public.generate_employee_code()
returns text language plpgsql security definer as $$
declare
  next_num int;
begin
  select coalesce(max(substring(employee_code from 5)::int), 0) + 1
  into next_num
  from public.profiles
  where employee_code ~ '^VST-\d+$';
  return 'VST-' || lpad(next_num::text, 3, '0');
end;
$$;

create or replace function public.handle_updated_at()
returns trigger language plpgsql as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

create trigger profiles_updated_at
  before update on public.profiles
  for each row execute function public.handle_updated_at();

create trigger org_settings_updated_at
  before update on public.org_settings
  for each row execute function public.handle_updated_at();

-- Allow anon calls for bootstrap check and code verification
grant execute on function public.is_org_bootstrapped() to anon;
grant execute on function public.verify_org_secret_code(text) to anon;
grant execute on function public.generate_employee_code() to authenticated;
