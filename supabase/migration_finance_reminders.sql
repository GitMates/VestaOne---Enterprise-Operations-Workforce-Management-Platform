-- VestaOne: finance reminders (Finance card) created by the GM for the MD
-- Run this in Supabase SQL Editor AFTER setup.sql. Safe to run more than once.
--
-- Kept apart from tasks: most have no due date, and only the MD and GM may
-- read them (tasks are readable by every signed-in user).

create table if not exists public.finance_reminders (
  id uuid primary key default gen_random_uuid(),
  head text not null default '',
  title text not null check (trim(title) <> ''),
  amount numeric(14, 2) check (amount >= 0),
  due_date date,
  status text not null default 'pending' check (status in ('pending', 'done')),
  done_at timestamptz,
  created_by uuid references public.profiles(id) on delete set null,
  assigned_to uuid references public.profiles(id) on delete set null,
  created_at timestamptz not null default now()
);

create or replace function public.has_active_role(p_user uuid, p_role text)
returns boolean language sql stable security definer set search_path = public as $$
  select exists (
    select 1 from profiles where id = p_user and role_id = p_role and status = 'active'
  );
$$;

alter table public.finance_reminders enable row level security;
revoke all on public.finance_reminders from anon;
grant select, insert, update, delete on public.finance_reminders to authenticated;

drop policy if exists "finance_select_md_gm" on public.finance_reminders;
create policy "finance_select_md_gm"
  on public.finance_reminders for select to authenticated
  using (public.has_active_role(auth.uid(), 'md') or public.has_active_role(auth.uid(), 'gm'));

-- Only the GM creates them, and only for the MD
drop policy if exists "finance_insert_gm" on public.finance_reminders;
create policy "finance_insert_gm"
  on public.finance_reminders for insert to authenticated
  with check (
    public.has_active_role(auth.uid(), 'gm')
    and created_by = auth.uid()
    and public.has_active_role(assigned_to, 'md')
    and status = 'pending' and done_at is null
  );

-- The GM can correct or remove an entry until the MD marks it done
drop policy if exists "finance_update_gm" on public.finance_reminders;
create policy "finance_update_gm"
  on public.finance_reminders for update to authenticated
  using (public.has_active_role(auth.uid(), 'gm') and status = 'pending')
  with check (status = 'pending' and done_at is null and public.has_active_role(assigned_to, 'md'));

drop policy if exists "finance_delete_gm" on public.finance_reminders;
create policy "finance_delete_gm"
  on public.finance_reminders for delete to authenticated
  using (public.has_active_role(auth.uid(), 'gm') and status = 'pending');

-- The MD only marks entries done (or undoes that), without editing them
create or replace function public.set_finance_reminder_done(p_id uuid, p_done boolean)
returns void language plpgsql security definer set search_path = public as $$
begin
  if not public.has_active_role(auth.uid(), 'md') then
    raise exception 'Only the MD can mark a finance reminder as done';
  end if;

  update finance_reminders
  set status = case when p_done then 'done' else 'pending' end,
      done_at = case when p_done then now() end
  where id = p_id;

  if not found then
    raise exception 'Finance reminder not found';
  end if;
end;
$$;

revoke execute on function public.set_finance_reminder_done(uuid, boolean) from public, anon;
grant execute on function public.set_finance_reminder_done(uuid, boolean) to authenticated;

notify pgrst, 'reload schema';
