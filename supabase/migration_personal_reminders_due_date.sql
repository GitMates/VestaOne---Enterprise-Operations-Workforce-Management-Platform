-- VestaOne: optional due date on Personal Tasks, Clients and Follow Ups
-- Run this in Supabase SQL Editor AFTER migration_personal_reminders.sql.
-- Safe to run more than once.

alter table public.personal_reminders
  add column if not exists due_date date;

notify pgrst, 'reload schema';
