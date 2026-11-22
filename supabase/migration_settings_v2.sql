-- VestaOne: Add R&R Schedule and Attendance columns to org_settings
-- Run this in Supabase SQL Editor

ALTER TABLE public.org_settings
  ADD COLUMN IF NOT EXISTS rr_daily_cutoff text NOT NULL DEFAULT '06:00 PM',
  ADD COLUMN IF NOT EXISTS rr_require_hod_review boolean NOT NULL DEFAULT false,
  ADD COLUMN IF NOT EXISTS work_start_time text NOT NULL DEFAULT '09:00 AM',
  ADD COLUMN IF NOT EXISTS work_end_time text NOT NULL DEFAULT '06:00 PM',
  ADD COLUMN IF NOT EXISTS weekly_off text NOT NULL DEFAULT 'Sunday';

-- Update existing row with defaults
UPDATE public.org_settings SET
  rr_daily_cutoff = '06:00 PM',
  rr_require_hod_review = false,
  work_start_time = '09:00 AM',
  work_end_time = '06:00 PM',
  weekly_off = 'Sunday'
WHERE id = 1;
