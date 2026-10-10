-- PERF-QUICKWINS (2026-10-10): push_outbox notification_id index. The
-- batch sender joins/resolves rows per notification; the table only carried
-- push_outbox_pending_idx (sent_at, created_at WHERE sent_at IS NULL) and
-- the pkey — every lookup by notification_id was a sequential scan.
--
-- Additive only: IF NOT EXISTS, no reads/writes touched, live-verified
-- missing first (pg_indexes showed only push_outbox_pending_idx + pkey).
--
-- APPLIED/PENDING tombstone: APPLIED 2026-10-10 via linked `db push`.

CREATE INDEX IF NOT EXISTS push_outbox_notification_idx ON public.push_outbox (notification_id);
