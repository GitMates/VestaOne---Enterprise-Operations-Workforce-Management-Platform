-- VestaOne: Reminders Table
-- Run this in Supabase SQL Editor (Dashboard > SQL Editor)

-- ============================================================
-- TABLE: reminders
-- ============================================================
create table if not exists public.reminders (
  id uuid primary key default gen_random_uuid(),
  title text not null,
  description text,
  due_date date not null,
  priority text not null default 'medium',
  status text not null default 'pending',
  created_by uuid not null references public.profiles(id) on delete cascade,
  assigned_to uuid not null references public.profiles(id) on delete cascade,
  completed_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

-- Auto updated_at trigger
create trigger reminders_updated_at
  before update on public.reminders
  for each row execute function public.handle_updated_at();

-- ============================================================
-- ROW LEVEL SECURITY
-- ============================================================
alter table public.reminders enable row level security;

-- MD and GM can read all reminders (they are the only participants)
create policy "reminders_select_authenticated"
  on public.reminders for select to authenticated
  using (
    auth.uid() = created_by
    or auth.uid() = assigned_to
  );

-- Only GM can insert reminders (assigned to MD)
create policy "reminders_insert_gm"
  on public.reminders for insert to authenticated
  with check (
    exists (
      select 1 from public.profiles
      where id = auth.uid()
        and role_id = 'gm'
        and status = 'active'
    )
  );

-- GM can update their own reminders, MD can mark as completed
create policy "reminders_update"
  on public.reminders for update to authenticated
  using (
    auth.uid() = created_by
    or auth.uid() = assigned_to
  );

-- Only GM (creator) can delete reminders
create policy "reminders_delete_gm"
  on public.reminders for delete to authenticated
  using (
    auth.uid() = created_by
  );
