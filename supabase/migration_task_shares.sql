-- Optional RPCs to allow shared task links to be viewed and completed
-- even when the recipient is not logged in.

create or replace function public.get_shared_tasks(p_ids uuid[])
returns setof jsonb
language sql
security definer
set search_path = public
as $$
  select to_jsonb(t.*) || jsonb_build_object(
    'assignee', (select jsonb_build_object('full_name', p.full_name, 'department_id', p.department_id) from profiles p where p.id = t.assigned_to),
    'creator', (select jsonb_build_object('full_name', p.full_name) from profiles p where p.id = t.assigned_by)
  )
  from tasks t
  where t.id = any(p_ids)
  order by t.created_at desc;
$$;

grant execute on function public.get_shared_tasks(uuid[]) to anon, authenticated;

create or replace function public.update_shared_task_checklist(p_task_id uuid, p_checklist jsonb)
returns void
language sql
security definer
set search_path = public
as $$
  update tasks
  set checklist = p_checklist,
      updated_at = now()
  where id = p_task_id;
$$;

grant execute on function public.update_shared_task_checklist(uuid, jsonb) to anon, authenticated;

create or replace function public.update_shared_task_status(p_task_id uuid, p_status text)
returns void
language sql
security definer
set search_path = public
as $$
  update tasks
  set status = p_status,
      updated_at = now()
  where id = p_task_id
    and p_status in ('pending', 'in_progress', 'completed');
$$;

grant execute on function public.update_shared_task_status(uuid, text) to anon, authenticated;
