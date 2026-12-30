-- VestaOne: Personal Tasks, Clients and Follow Ups lists (dashboard cards)
-- Run this in Supabase SQL Editor AFTER migration_finance_reminders.sql.
-- Safe to run more than once.
--
-- The MD's reminder lists, kept by the MD and GM. Nobody else can read them.

create table if not exists public.personal_reminders (
  id uuid primary key default gen_random_uuid(),
  category text not null check (category in ('personal_tasks', 'clients', 'follow_ups')),
  particulars text not null check (trim(particulars) <> ''),
  remarks text not null check (trim(remarks) <> ''),
  status text not null default 'pending' check (status in ('pending', 'done')),
  done_at timestamptz,
  created_by uuid references public.profiles(id) on delete set null,
  created_at timestamptz not null default now()
);

alter table public.personal_reminders enable row level security;
revoke all on public.personal_reminders from anon;
grant select, insert, update, delete on public.personal_reminders to authenticated;

drop policy if exists "personal_select_md_gm" on public.personal_reminders;
create policy "personal_select_md_gm"
  on public.personal_reminders for select to authenticated
  using (public.is_md_or_gm(auth.uid()));

drop policy if exists "personal_insert_md_gm" on public.personal_reminders;
create policy "personal_insert_md_gm"
  on public.personal_reminders for insert to authenticated
  with check (
    public.is_md_or_gm(auth.uid())
    and created_by = auth.uid()
    and status = 'pending' and done_at is null
  );

-- Entries can be corrected or removed until they are marked done
drop policy if exists "personal_update_md_gm" on public.personal_reminders;
create policy "personal_update_md_gm"
  on public.personal_reminders for update to authenticated
  using (public.is_md_or_gm(auth.uid()) and status = 'pending')
  with check (status = 'pending' and done_at is null);

drop policy if exists "personal_delete_md_gm" on public.personal_reminders;
create policy "personal_delete_md_gm"
  on public.personal_reminders for delete to authenticated
  using (public.is_md_or_gm(auth.uid()) and status = 'pending');

create or replace function public.set_personal_reminder_done(p_id uuid, p_done boolean)
returns void language plpgsql security definer set search_path = public as $$
begin
  if not public.has_active_role(auth.uid(), 'md') then
    raise exception 'Only the MD can mark an entry as done';
  end if;

  update personal_reminders
  set status = case when p_done then 'done' else 'pending' end,
      done_at = case when p_done then now() end
  where id = p_id;

  if not found then
    raise exception 'Entry not found';
  end if;
end;
$$;

revoke execute on function public.set_personal_reminder_done(uuid, boolean) from public, anon;
grant execute on function public.set_personal_reminder_done(uuid, boolean) to authenticated;

notify pgrst, 'reload schema';
