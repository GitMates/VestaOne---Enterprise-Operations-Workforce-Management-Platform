-- VestaOne: Tasks Table
-- Run this in Supabase SQL Editor (Dashboard > SQL Editor)

-- ============================================================
-- TABLE: tasks
-- ============================================================
create table if not exists public.tasks (
  id uuid primary key default gen_random_uuid(),
  task_code text unique not null,
  title text not null,
  description text,
  department text not null,
  assigned_to uuid references public.profiles(id) on delete set null,
  assigned_by uuid references public.profiles(id) on delete set null,
  priority text not null default 'medium'
    check (priority in (
      'low', 'medium', 'high', 'critical',
      'meetings_appointments', 'personal_task', 'clients', 'follow_ups'
    )),
  visibility text not null default 'organization'
    check (visibility in ('organization', 'department', 'assigned', 'md_private')),
  status text not null default 'pending'
    check (status in ('pending', 'in_progress', 'completed', 'overdue')),
  start_date date not null default current_date,
  due_date date not null default current_date,
  project_reference text,
  remarks text,
  checklist jsonb default '[]'::jsonb,
  depends_on_department text,
  depends_on_user uuid references public.profiles(id) on delete set null,
  depend_reason text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

-- Auto-generate task codes: TSK-001, TSK-002...
create or replace function public.generate_task_code()
returns text language plpgsql security definer as $$
declare
  next_num int;
begin
  select coalesce(max(substring(task_code from 5)::int), 0) + 1
  into next_num
  from public.tasks
  where task_code ~ '^TSK-\d+$';
  return 'TSK-' || lpad(next_num::text, 3, '0');
end;
$$;

grant execute on function public.generate_task_code() to authenticated;

-- Auto updated_at trigger
create trigger tasks_updated_at
  before update on public.tasks
  for each row execute function public.handle_updated_at();

-- ============================================================
-- ROW LEVEL SECURITY
-- ============================================================
alter table public.tasks enable row level security;

-- Everyone can read tasks (visibility filtering is done in app)
create policy "tasks_select_authenticated"
  on public.tasks for select to authenticated using (true);

-- MD/GM/HOD can create tasks
create policy "tasks_insert_authenticated"
  on public.tasks for insert to authenticated
  with check (
    exists (
      select 1 from public.profiles
      where id = auth.uid()
        and role_id in ('md', 'gm', 'hod')
        and status = 'active'
    )
  );

-- MD can update any task; others can update their own assigned tasks
create policy "tasks_update_own_or_md"
  on public.tasks for update to authenticated
  using (
    assigned_to = auth.uid()
    or assigned_by = auth.uid()
    or exists (
      select 1 from public.profiles
      where id = auth.uid() and role_id = 'md' and status = 'active'
    )
  );

-- Only MD can delete tasks
create policy "tasks_delete_md"
  on public.tasks for delete to authenticated
  using (
    exists (
      select 1 from public.profiles
      where id = auth.uid() and role_id = 'md' and status = 'active'
    )
  );
