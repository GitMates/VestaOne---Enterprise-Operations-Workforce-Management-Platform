-- VestaOne: MD/GM verification of completed tasks
-- Run this in Supabase SQL Editor AFTER migration_tasks.sql.
-- Safe to run more than once.
--
-- A completed task stays in the performance matrix until the MD or GM
-- verifies it, then it moves to the Completed bucket (verified_at is set).
-- Tasks completed by, or belonging to, the MD/GM are verified automatically.

alter table public.tasks
  add column if not exists verified_at timestamptz,
  add column if not exists verified_by uuid references public.profiles(id) on delete set null;

drop trigger if exists tasks_verification on public.tasks;

-- Existing completed MD/GM tasks go straight to the Completed bucket
update public.tasks t
set verified_at = now(), verified_by = t.assigned_to
where t.status = 'completed'
  and t.verified_at is null
  and (
    t.department in ('Managing Director', 'General Manager')
    or exists (select 1 from public.profiles p where p.id = t.assigned_to and p.role_id in ('md', 'gm'))
  );

create or replace function public.is_md_or_gm(p_user uuid)
returns boolean language sql stable security definer set search_path = public as $$
  select exists (
    select 1 from profiles
    where id = p_user and role_id in ('md', 'gm') and status = 'active'
  );
$$;

create or replace function public.handle_task_verification()
returns trigger language plpgsql security definer set search_path = public as $$
declare
  actor_is_exec boolean := public.is_md_or_gm(auth.uid());
begin
  -- Only MD/GM can take a task back out of the Completed bucket
  if tg_op = 'UPDATE' and old.verified_at is not null
     and (new.status <> 'completed' or new.verified_at is null)
     and not actor_is_exec then
    raise exception 'Only the MD or GM can reopen a verified task';
  end if;

  if new.status <> 'completed' then
    new.verified_at := null;
    new.verified_by := null;
  elsif tg_op = 'INSERT' or old.status <> 'completed' then
    -- Just completed: MD/GM tasks are verified automatically
    if actor_is_exec
       or public.is_md_or_gm(new.assigned_to)
       or new.department in ('Managing Director', 'General Manager') then
      new.verified_at := now();
      new.verified_by := case when actor_is_exec then auth.uid() else new.assigned_to end;
    else
      new.verified_at := null;
      new.verified_by := null;
    end if;
  elsif new.verified_at is distinct from old.verified_at then
    if not actor_is_exec then
      raise exception 'Only the MD or GM can verify tasks';
    end if;
    new.verified_by := case when new.verified_at is null then null else auth.uid() end;
  elsif new.verified_by is not null then
    new.verified_by := old.verified_by;
  end if;

  return new;
end;
$$;

create trigger tasks_verification
  before insert or update on public.tasks
  for each row execute function public.handle_task_verification();

-- RPC because row level security does not let the GM update other people's tasks
create or replace function public.verify_task(p_task_id uuid)
returns void language plpgsql security definer set search_path = public as $$
begin
  if not public.is_md_or_gm(auth.uid()) then
    raise exception 'Only the MD or GM can verify tasks';
  end if;

  update tasks set verified_at = now()
  where id = p_task_id and status = 'completed' and verified_at is null;

  if not found then
    raise exception 'Task is not completed or is already verified';
  end if;
end;
$$;

revoke execute on function public.verify_task(uuid) from public, anon;
grant execute on function public.verify_task(uuid) to authenticated;
