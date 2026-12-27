-- VestaOne: Attendance Table
-- Run this in Supabase SQL Editor (Dashboard > SQL Editor)

-- ============================================================
-- TABLE: attendance
-- ============================================================
create table if not exists public.attendance (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete cascade,
  date date not null default current_date,
  check_in timestamptz,
  check_out timestamptz,
  status text not null default 'present',
  approved boolean not null default false,
  approved_by uuid references public.profiles(id) on delete set null,
  approved_at timestamptz,
  remarks text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique(user_id, date)
);

-- Auto updated_at trigger
create trigger attendance_updated_at
  before update on public.attendance
  for each row execute function public.handle_updated_at();

-- ============================================================
-- ROW LEVEL SECURITY
-- ============================================================
alter table public.attendance enable row level security;

-- Everyone can read attendance (filtering is done in the app layer by role)
create policy "attendance_select_authenticated"
  on public.attendance for select to authenticated using (true);

-- Users can insert their own attendance
create policy "attendance_insert_own"
  on public.attendance for insert to authenticated
  with check (auth.uid() = user_id);

-- Users can update their own attendance (check-out), MD/GM can update any (approve)
create policy "attendance_update"
  on public.attendance for update to authenticated
  using (
    auth.uid() = user_id
    or exists (
      select 1 from public.profiles
      where id = auth.uid()
        and role_id in ('md', 'gm')
        and status = 'active'
    )
  );

-- Only MD can delete attendance records
create policy "attendance_delete_md"
  on public.attendance for delete to authenticated
  using (
    exists (
      select 1 from public.profiles
      where id = auth.uid() and role_id = 'md' and status = 'active'
    )
  );
