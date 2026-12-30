-- VestaOne: a reason is required when the MD/GM sends a completed task back
-- Run this in Supabase SQL Editor AFTER migration_task_reopen.sql.
-- Safe to run more than once.

-- Every send-back, oldest first: [{reason, by_name, by_role, at}, ...]
alter table public.tasks
  add column if not exists reopen_notes jsonb not null default '[]'::jsonb;

-- Assignees may update their own tasks, so stop them changing the notes
create or replace function public.guard_task_reopen_notes()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  if tg_op = 'INSERT' then
    new.reopen_notes := '[]'::jsonb;
  elsif new.reopen_notes is distinct from old.reopen_notes
        and not public.is_md_or_gm(auth.uid()) then
    new.reopen_notes := old.reopen_notes;
  end if;
  return new;
end;
$$;

drop trigger if exists tasks_reopen_notes_guard on public.tasks;
create trigger tasks_reopen_notes_guard
  before insert or update on public.tasks
  for each row execute function public.guard_task_reopen_notes();

-- Replaces the version without a reason
drop function if exists public.reopen_task(uuid);

create or replace function public.reopen_task(p_task_id uuid, p_reason text)
returns void language plpgsql security definer set search_path = public as $$
declare
  actor profiles%rowtype;
begin
  if not public.is_md_or_gm(auth.uid()) then
    raise exception 'Only the MD or GM can send a task back';
  end if;
  if coalesce(trim(p_reason), '') = '' then
    raise exception 'A reason is required to send a task back';
  end if;

  select * into actor from profiles where id = auth.uid();

  -- is_read = false shows the task as NEW to the assignee again.
  -- The tasks_verification trigger clears verified_at / verified_by.
  update tasks
  set status = 'in_progress',
      is_read = case when assigned_to is null then is_read else false end,
      reopen_notes = reopen_notes || jsonb_build_array(jsonb_build_object(
        'reason', trim(p_reason),
        'by_name', actor.full_name,
        'by_role', upper(actor.role_id),
        'at', now()
      ))
  where id = p_task_id and status = 'completed';

  if not found then
    raise exception 'Task is not completed';
  end if;
end;
$$;

revoke execute on function public.reopen_task(uuid, text) from public, anon;
grant execute on function public.reopen_task(uuid, text) to authenticated;
