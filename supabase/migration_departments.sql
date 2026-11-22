-- VestaOne: Departments Table
-- Run this in Supabase SQL Editor (Dashboard > SQL Editor)

-- ============================================================
-- TABLE: departments
-- ============================================================
create table if not exists public.departments (
  id uuid primary key default gen_random_uuid(),
  code text unique not null,
  name text unique not null,
  head_employee_id uuid references public.profiles(id) on delete set null,
  description text not null default '',
  active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

-- Auto updated_at trigger
create trigger departments_updated_at
  before update on public.departments
  for each row execute function public.handle_updated_at();

-- ============================================================
-- ROW LEVEL SECURITY
-- ============================================================
alter table public.departments enable row level security;

-- Everyone can read departments
create policy "departments_select_authenticated"
  on public.departments for select to authenticated using (true);

-- MD/GM can create departments
create policy "departments_insert_md_gm"
  on public.departments for insert to authenticated
  with check (
    exists (
      select 1 from public.profiles
      where id = auth.uid()
        and role_id in ('md', 'gm')
        and status = 'active'
    )
  );

-- MD/GM can update departments
create policy "departments_update_md_gm"
  on public.departments for update to authenticated
  using (
    exists (
      select 1 from public.profiles
      where id = auth.uid()
        and role_id in ('md', 'gm')
        and status = 'active'
    )
  );

-- Only MD can delete departments
create policy "departments_delete_md"
  on public.departments for delete to authenticated
  using (
    exists (
      select 1 from public.profiles
      where id = auth.uid() and role_id = 'md' and status = 'active'
    )
  );

-- ============================================================
-- SEED: Default departments (matching POC)
-- ============================================================
insert into public.departments (code, name, description) values
  ('HR',   'HR & Admin',                'Human resources, attendance governance, recruitment, statutory compliance, and Coimbatore office administration.'),
  ('FIN',  'Finance & Accounts',        'Project budgeting, vendor disbursements, GST & RERA escrow reconciliation, and financial reporting.'),
  ('TECH', 'Technical',                 'Structural engineering review, MEP specifications, quality audits, and CAD/BIM documentation.'),
  ('PROJ', 'Project Development',       'On-site execution across Coimbatore residential & commercial developments, contractor tracking, and material planning.'),
  ('CRM',  'CRM',                       'Customer bookings, milestone demand notes, handover coordination, and post-sales support.'),
  ('MKT',  'Marketing & Channel Partner','Brand campaigns, digital lead generation, site walk-ins, and Coimbatore channel partner network.')
on conflict (code) do nothing;
