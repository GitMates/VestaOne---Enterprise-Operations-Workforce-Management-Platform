-- VestaOne: let the GM (as well as the MD) send a completed task back
-- Run this in Supabase SQL Editor AFTER migration_task_verification.sql.
-- Safe to run more than once.

-- RPC because row level security does not let the GM update other people's
-- tasks; this allows reopening only, not editing the rest of the task.
create or replace function public.reopen_task(p_task_id uuid)
returns void language plpgsql security definer set search_path = public as $$
begin
  if not public.is_md_or_gm(auth.uid()) then
    raise exception 'Only the MD or GM can send a task back';
  end if;

  -- The tasks_verification trigger clears verified_at / verified_by
  update tasks set status = 'in_progress'
  where id = p_task_id and status = 'completed';

  if not found then
    raise exception 'Task is not completed';
  end if;
end;
$$;

revoke execute on function public.reopen_task(uuid) from public, anon;
grant execute on function public.reopen_task(uuid) to authenticated;
