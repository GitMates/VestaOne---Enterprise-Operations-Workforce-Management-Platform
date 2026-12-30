-- VestaOne: queries reach the dependent person/department, are answered there,
-- and the task can only be completed once every query on it is answered.
-- Run this in Supabase SQL Editor AFTER migration_queries.sql and
-- migration_task_department_work.sql. Safe to run more than once.

alter table public.queries
  add column if not exists resolved_by_name text;

-- Raising: the task's team, its creator, and the MD/GM
drop policy if exists "Task holders can insert queries" on public.queries;
create policy "Task holders can insert queries"
  on public.queries for insert to authenticated
  with check (
    raised_by = auth.uid()
    and exists (
      select 1 from public.tasks t
      where t.id = task_id
        and (
          t.assigned_by = auth.uid()
          or public.can_work_on_task(auth.uid(), t.assigned_to, t.department)
          or public.is_md_or_gm(auth.uid())
        )
    )
  );

-- Answering: the named person or, if nobody is named, anyone in the department.
-- The person who raised it can close it, and the MD can always step in.
create or replace function public.resolve_query(p_query_id uuid, p_resolution text)
returns void language plpgsql security definer set search_path = public as $$
declare
  q queries%rowtype;
  actor profiles%rowtype;
begin
  if coalesce(trim(p_resolution), '') = '' then
    raise exception 'Please write an answer';
  end if;

  select * into actor from profiles where id = auth.uid() and status = 'active';
  if not found then
    raise exception 'Not allowed to answer this query';
  end if;

  select * into q from queries where id = p_query_id for update;
  if not found then
    raise exception 'Query not found';
  end if;

  if not (
    q.raised_by = actor.id
    or actor.role_id = 'md'
    or public.can_work_on_task(
         actor.id, q.assigned_to_user,
         case when q.assigned_to_user is null then q.assigned_to_department end)
  ) then
    raise exception 'Only the person or department this query was sent to can answer it';
  end if;

  if q.status <> 'open' then
    raise exception 'This query is already answered';
  end if;

  update queries
  set status = 'resolved', resolution = trim(p_resolution), resolved_by_name = actor.full_name
  where id = p_query_id;
end;
$$;

revoke execute on function public.resolve_query(uuid, text) from public, anon;
grant execute on function public.resolve_query(uuid, text) to authenticated;

-- A task cannot be completed while a query on it is waiting for an answer
create or replace function public.guard_task_open_queries()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  if new.status = 'completed' and old.status <> 'completed'
     and exists (select 1 from queries where task_id = new.id and status = 'open') then
    raise exception 'This task has an open query. It can be completed once the query is answered';
  end if;
  return new;
end;
$$;

drop trigger if exists tasks_open_queries on public.tasks;
create trigger tasks_open_queries
  before update on public.tasks
  for each row execute function public.guard_task_open_queries();

-- Make the API pick up the new function straight away
notify pgrst, 'reload schema';
