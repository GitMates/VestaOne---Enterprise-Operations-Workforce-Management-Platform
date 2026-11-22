-- VestaOne: Allow anonymous users to read departments
-- This is needed so the signup form can show the department list
-- before the user is authenticated.
-- Run this in Supabase SQL Editor (Dashboard > SQL Editor)

create policy "departments_select_anon"
  on public.departments for select to anon using (true);
