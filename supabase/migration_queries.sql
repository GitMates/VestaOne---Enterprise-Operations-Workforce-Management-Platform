-- ============================================================
-- VestaOne: Queries / Dependency Tracking Table
-- Run this in Supabase SQL Editor AFTER migration_tasks.sql
-- ============================================================

-- Queries table: tracks dependency/clarification requests on tasks
CREATE TABLE IF NOT EXISTS queries (
  id            UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  query_code    TEXT NOT NULL UNIQUE,
  task_id       UUID NOT NULL REFERENCES tasks(id) ON DELETE CASCADE,
  raised_by     UUID NOT NULL REFERENCES profiles(id),
  assigned_to_user       UUID REFERENCES profiles(id),
  assigned_to_department TEXT,
  reason        TEXT NOT NULL,
  status        TEXT NOT NULL DEFAULT 'open'
                CHECK (status IN ('open', 'resolved', 'escalated')),
  resolution    TEXT,
  created_at    TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at    TIMESTAMPTZ NOT NULL DEFAULT now(),
  resolved_at   TIMESTAMPTZ
);

-- Index for fast lookups by task
CREATE INDEX IF NOT EXISTS idx_queries_task_id ON queries(task_id);
CREATE INDEX IF NOT EXISTS idx_queries_raised_by ON queries(raised_by);
CREATE INDEX IF NOT EXISTS idx_queries_assigned_to_user ON queries(assigned_to_user);
CREATE INDEX IF NOT EXISTS idx_queries_status ON queries(status);

-- Auto-generate query codes: QRY-001, QRY-002, ...
CREATE OR REPLACE FUNCTION generate_query_code()
RETURNS TEXT AS $$
DECLARE
  next_num INTEGER;
  new_code TEXT;
BEGIN
  SELECT COALESCE(MAX(
    CAST(SUBSTRING(query_code FROM 5) AS INTEGER)
  ), 0) + 1
  INTO next_num
  FROM queries;

  new_code := 'QRY-' || LPAD(next_num::TEXT, 3, '0');
  RETURN new_code;
END;
$$ LANGUAGE plpgsql;

-- Auto-update updated_at on row change
CREATE OR REPLACE FUNCTION update_queries_updated_at()
RETURNS TRIGGER AS $$
BEGIN
  NEW.updated_at = now();
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trigger_queries_updated_at
  BEFORE UPDATE ON queries
  FOR EACH ROW
  EXECUTE FUNCTION update_queries_updated_at();

-- Auto-set resolved_at when status changes to 'resolved'
CREATE OR REPLACE FUNCTION set_query_resolved_at()
RETURNS TRIGGER AS $$
BEGIN
  IF NEW.status = 'resolved' AND OLD.status != 'resolved' THEN
    NEW.resolved_at = now();
  END IF;
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trigger_query_resolved_at
  BEFORE UPDATE ON queries
  FOR EACH ROW
  EXECUTE FUNCTION set_query_resolved_at();

-- ── RLS ─────────────────────────────────────────────────────
ALTER TABLE queries ENABLE ROW LEVEL SECURITY;

-- All authenticated users can read queries
CREATE POLICY "Authenticated users can read queries"
  ON queries FOR SELECT
  TO authenticated
  USING (true);

-- Task assignee or creator can raise a query on their task
CREATE POLICY "Task holders can insert queries"
  ON queries FOR INSERT
  TO authenticated
  WITH CHECK (
    raised_by = auth.uid()
    AND EXISTS (
      SELECT 1 FROM tasks
      WHERE tasks.id = task_id
        AND (tasks.assigned_to = auth.uid() OR tasks.assigned_by = auth.uid())
    )
  );

-- Query raiser or MD can update (resolve) queries
CREATE POLICY "Query raiser or MD can update queries"
  ON queries FOR UPDATE
  TO authenticated
  USING (
    raised_by = auth.uid()
    OR assigned_to_user = auth.uid()
    OR EXISTS (
      SELECT 1 FROM profiles
      WHERE profiles.id = auth.uid()
        AND profiles.role_id = 'md'
    )
  );

-- Only MD can delete queries
CREATE POLICY "Only MD can delete queries"
  ON queries FOR DELETE
  TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM profiles
      WHERE profiles.id = auth.uid()
        AND profiles.role_id = 'md'
    )
  );
