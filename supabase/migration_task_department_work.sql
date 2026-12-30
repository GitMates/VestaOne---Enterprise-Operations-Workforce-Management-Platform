-- VestaOne: anyone in the task's department can start and complete it;
-- only the MD or GM verifies it.
-- Run this in Supabase SQL Editor AFTER migration_task_verification.sql.
-- Safe to run more than once. Replaces the rule in
-- migration_task_assignee_only.sql (fine whether or not that one was run).

-- The assignee, or an active member of the task's department. The MD's and
-- GM's own groups are 'Managing Director' and 'General Manager'.
create or replace function public.can_work_on_task(p_user uuid, p_assigned_to uuid, p_department text)
returns boolean language sql stable security definer set search_path = public as $$
  select exists (
    select 1 from profiles p
    where p.id = p_user
      and p.status = 'active'
      and (
        p.id = p_assigned_to
        or (p.role_id = 'md' and p_department = 'Managing Director')
        or (p.role_id = 'gm' and p_department = 'General Manager')
        or (p.role_id not in ('md', 'gm') and exists (
          select 1 from departments d
          where d.id::text = p.department_id and d.name = p_department
        ))
      )
  );
$$;

-- Deliberately NOT security definer: current_user is 'authenticated' for direct
-- updates from the app, but the function owner inside the shared-link RPCs.
create or replace function public.guard_task_assignee_only()
returns trigger language plpgsql set search_path = public as $$
begin
  if (
       (new.status is distinct from old.status
         -- reopening a completed task has its own rules
         and not (old.status = 'completed' and new.status = 'in_progress'))
       or new.checklist is distinct from old.checklist
     )
     and (current_user = 'authenticated' or public.is_md_or_gm(auth.uid()))
     and not public.can_work_on_task(auth.uid(), old.assigned_to, old.department) then
    raise exception 'Only members of the % department can start or complete this task', old.department;
  end if;

  return new;
end;
$$;

drop trigger if exists tasks_assignee_only on public.tasks;
create trigger tasks_assignee_only
  before update on public.tasks
  for each row execute function public.guard_task_assignee_only();

-- RPC because row level security only lets the assignee, creator and MD update
-- a task. Department members get progress updates only, not full editing.
create or replace function public.update_task_progress(
  p_task_id uuid, p_status text default null, p_checklist jsonb default null)
returns void language plpgsql security definer set search_path = public as $$
declare
  t tasks%rowtype;
begin
  select * into t from tasks where id = p_task_id for update;
  if not found then
    raise exception 'Task not found';
  end if;
  if p_status is not null and p_status not in ('pending', 'in_progress', 'completed') then
    raise exception 'Invalid status';
  end if;

  if not public.can_work_on_task(auth.uid(), t.assigned_to, t.department)
     -- an HOD may still reopen a task they created (MD/GM use reopen_task)
     and not (t.assigned_by is not distinct from auth.uid() and auth.uid() is not null
              and not public.is_md_or_gm(auth.uid())
              and t.status = 'completed' and p_status = 'in_progress' and p_checklist is null) then
    raise exception 'Only members of the % department can start or complete this task', t.department;
  end if;

  update tasks
  set status = coalesce(p_status, status),
      checklist = coalesce(p_checklist, checklist)
  where id = p_task_id;
end;
$$;

revoke execute on function public.update_task_progress(uuid, text, jsonb) from public, anon;
grant execute on function public.update_task_progress(uuid, text, jsonb) to authenticated;
