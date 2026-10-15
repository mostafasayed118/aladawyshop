-- BL-BACKEND F5 (2026-10-15): notifications user FK -> ON DELETE CASCADE
-- (audit BL finding F5 — live-proven user hard-delete blocker).
--
-- WHY: `auth.admin.deleteUser` for a user holding notification rows FAILS
-- on this FK. The constraint came from the inline column definition
-- (`user_id uuid not null references auth.users(id)`,
-- 20261006072437_notifications.sql:35) → Postgres auto-named it
-- notifications_user_id_fkey with confdeltype NO ACTION ('a'), while the
-- sibling fcm_tokens_user_id_fkey already cascades ('c') — notifications
-- for a deleted user can never be cleaned by any client (no delete policy
-- exists by design; rows are born server-side), so the orphan block is
-- permanent without this change.
--
-- CHANGE: confdeltype 'a' -> 'c' ONLY. Every other property is restated
-- exactly as the inline source resolves today (all defaults, unchanged):
--   same column (notifications.user_id uuid), same reference
--   (auth.users(id)), ON UPDATE NO ACTION, MATCH SIMPLE, NOT DEFERRABLE.
-- The constraint NAME is preserved (drop + recreate under the same
-- auto-generated name) so any future tooling/queries keep matching.
--
-- ADDITIVE discipline: no column/table/policy/index/trigger changes.
--
-- APPLIED/PENDING tombstone: APPLIED 2026-10-15 — PM-supervised live window
-- (single-writer rule, AGENTS §6); ledger stamped 20261015120001/notifications_user_cascade.

alter table public.notifications
  drop constraint notifications_user_id_fkey;

alter table public.notifications
  add constraint notifications_user_id_fkey
  foreign key (user_id)
  references auth.users(id)
  on delete cascade;
