-- VestaOne: Seed MD Account
-- Run this in Supabase SQL Editor AFTER setup.sql
-- Uses the existing auth user for mdsalim@gmail.com
--
-- MD Credentials:
--   Email:  mdsalim@gmail.com
--   Password: vesta123
--   Org Secret Code: VESTA-2026

-- Step 1: Ensure email is confirmed and password is correct
UPDATE auth.users
SET
  encrypted_password = crypt('vesta123', gen_salt('bf')),
  email_confirmed_at = COALESCE(email_confirmed_at, now()),
  raw_app_meta_data = '{"provider":"email","providers":["email"]}'::jsonb,
  updated_at = now()
WHERE email = 'mdsalim@gmail.com';

-- Step 2: Ensure identity record exists (required for email/password login)
INSERT INTO auth.identities (
  id,
  user_id,
  identity_data,
  provider,
  provider_id,
  created_at,
  updated_at,
  last_sign_in_at
) VALUES (
  (SELECT id FROM auth.users WHERE email = 'mdsalim@gmail.com'),
  (SELECT id FROM auth.users WHERE email = 'mdsalim@gmail.com'),
  jsonb_build_object('sub', (SELECT id::text FROM auth.users WHERE email = 'mdsalim@gmail.com'), 'email', 'mdsalim@gmail.com'),
  'email',
  (SELECT id::text FROM auth.users WHERE email = 'mdsalim@gmail.com'),
  now(),
  now(),
  now()
)
ON CONFLICT (provider, provider_id) DO NOTHING;

-- Step 3: Create the MD profile
INSERT INTO public.profiles (
  id,
  employee_code,
  full_name,
  email,
  role_id,
  status
) VALUES (
  (SELECT id FROM auth.users WHERE email = 'mdsalim@gmail.com'),
  'VST-001',
  'MD Salim',
  'mdsalim@gmail.com',
  'md',
  'active'
)
ON CONFLICT (id) DO UPDATE SET
  role_id = 'md',
  status = 'active',
  employee_code = 'VST-001';

-- Step 4: Create org_settings with the secret code
INSERT INTO public.org_settings (
  org_name,
  org_secret_code,
  updated_by
) VALUES (
  'Vesta',
  'VESTA-2026',
  (SELECT id FROM auth.users WHERE email = 'mdsalim@gmail.com')
)
ON CONFLICT (id) DO UPDATE SET
  org_secret_code = 'VESTA-2026';
