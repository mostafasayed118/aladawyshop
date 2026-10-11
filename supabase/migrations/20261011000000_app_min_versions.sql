-- TIPS-4 force-update: server-declared minimum app version (PM grant 2026-10-11).
-- One row per app; anon+authenticated read-only; writes are service_role/manual only.
--
-- APPLIED/PENDING tombstone: APPLIED 2026-10-11 (PM live-apply window:
-- statement-by-statement via MCP execute_sql + manual schema_migrations
-- stamp; app side fails open until the owner bumps min_version live).

CREATE TABLE IF NOT EXISTS app_min_versions (
  app         text PRIMARY KEY,
  min_version text NOT NULL,
  hard        boolean NOT NULL DEFAULT false,
  updated_at  timestamptz NOT NULL DEFAULT now()
);
ALTER TABLE app_min_versions ENABLE ROW LEVEL SECURITY;
CREATE POLICY app_min_versions_read ON app_min_versions
  FOR SELECT TO anon, authenticated USING (true);
INSERT INTO app_min_versions (app, min_version, hard) VALUES ('shop', '1.0.0', false);
