-- VestaOne: only the assignee can start or complete a task or tick its checklist
-- Run this in Supabase SQL Editor AFTER migration_task_verification.sql.
-- Safe to run more than once.
--
-- The MD/GM verify, send back and raise queries; they do not do other people's
-- work. Shared task links keep working for the people they are sent to.

-- Deliberately NOT security definer: current_user is 'authenticated' for direct
-- updates from the app, but the function owner inside the shared-link RPCs.
create or replace function public.guard_task_assignee_only()
returns trigger language plpgsql set search_path = public as $$
begin
  if old.assigned_to is not distinct from auth.uid() and auth.uid() is not null then
    return new;
  end if;

  if (
       (new.status is distinct from old.status
         -- reopening a completed task has its own rules
         and not (old.status = 'completed' and new.status = 'in_progress'))
       or new.checklist is distinct from old.checklist
     )
     and (current_user = 'authenticated' or public.is_md_or_gm(auth.uid())) then
    raise exception 'Only the person assigned to this task can start or complete it';
  end if;

  return new;
end;
$$;

drop trigger if exists tasks_assignee_only on public.tasks;
create trigger tasks_assignee_only
  before update on public.tasks
  for each row execute function public.guard_task_assignee_only();
