-- VestaOne: Allow MD to update any user's email/password
-- Run this in Supabase SQL Editor (Dashboard > SQL Editor)

CREATE OR REPLACE FUNCTION admin_update_user(
  target_user_id uuid,
  new_email text DEFAULT NULL,
  new_password text DEFAULT NULL
)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM public.profiles
    WHERE id = auth.uid() AND role_id = 'md'
  ) THEN
    RAISE EXCEPTION 'Unauthorized: only MD can update user accounts';
  END IF;

  IF new_email IS NOT NULL THEN
    UPDATE auth.users
    SET email = new_email,
        email_confirmed_at = now(),
        raw_app_meta_data = raw_app_meta_data || jsonb_build_object('email', new_email),
        raw_user_meta_data = raw_user_meta_data || jsonb_build_object('email', new_email),
        email_change = '',
        email_change_token_new = '',
        email_change_confirm_status = 0
    WHERE id = target_user_id;
  END IF;

  IF new_password IS NOT NULL THEN
    UPDATE auth.users
    SET encrypted_password = extensions.crypt(new_password, extensions.gen_salt('bf'))
    WHERE id = target_user_id;
  END IF;
END;
$$;
