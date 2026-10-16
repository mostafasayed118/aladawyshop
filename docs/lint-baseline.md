# Lint baseline  2026-09-30 (RESOLVED same day)

Task 2.1 enabled `flutter_lints`, strict casts, strict raw types, and
`depend_on_referenced_packages` for the workspace packages. The first
`melos run analyze` recorded 10 findings; all 10 are fixed below —
the gate is green, this file is the ledger (not a debt pile).

## Resolved findings

| Package | File:line | Rule | Fix |
|---|---|---|---|
| `adawy_l10n` | `packages/adawy_l10n/lib/adawy_l10n.dart:5` | `unnecessary_library_name` | named directive → unnamed `library;` (keeps the doc comment attached, no `dangling_library_doc_comments`) |
| `adawy_core` | `packages/adawy_core/lib/adawy_core.dart:6` | `unnecessary_library_name` | named directive → unnamed `library;` |
| `adawy_core` | `packages/adawy_core/lib/src/net/retry_interceptor.dart:25` | `prefer_initializing_formals` | `ignore_for_file`  public `sleeper` param feeds private `_sleeper`; `this._sleeper` would force callers to pass `_sleeper:` |
| `adawy_core` | `packages/adawy_core/lib/src/sync/outbox_service.dart:32-33` | `prefer_initializing_formals` | `ignore_for_file`  public `db`/`company` params feed private fields (tenant isolation by construction) |
| `adawy_core` | `packages/adawy_core/lib/src/sync/sync_pull.dart:79` | `prefer_initializing_formals` | `required this.companyId` (DioRpcPullTransport), dropped the self-initializer |
| `adawy_core` | `packages/adawy_core/lib/src/sync/sync_pull.dart:133` | `prefer_initializing_formals` | `required this.companyId` (DioPullTransport), dropped the self-initializer |
| `adawy_core` | `packages/adawy_core/lib/src/sync/sync_transport.dart:55` | `invalid_assignment` (error, strict casts) | explicit `as Object` on the `jsonDecode` result |
| `adawy_ui` | `packages/adawy_ui/lib/adawy_ui.dart:5` | `unnecessary_library_name` | named directive → unnamed `library;` (same edit also fixed the 4.2 provenance comment) |
| `adawy_auth` | `packages/adawy_auth/lib/adawy_auth.dart:7` | `unnecessary_library_name` | named directive → unnamed `library;` (same edit also fixed the 4.2 provenance comment) |

`shop_app` and `pack_app` reported no issues in the same run.

## Scope rulings (unchanged)

- `packages/adawy_sync` does not exist in this workspace; no phantom package
  configuration was created.
- Melos 7 reads scripts from the root `pubspec.yaml` in this repository, so
  no `melos.yaml` was created. Existing `analyze` and `test` scripts were
  preserved; `format` was added there.

---

## ignore_for_file ledger  re-count 2026-10-16 (AUD6-3, HEAD e4fb634; supersedes the 2026-10-10 list)

All 11 current `ignore_for_file` sites in the repo (full-scan recount 2026-10-16, HEAD e4fb634;
verified by repo scan at HEAD bf89ad6). Deltas since 2026-10-10: the print/pack admin-repo rows retired (B2 moved both apps onto the shared base) and the core base's own row added. Listed exactly as found  the rule
named in each directive is what is silenced; reason inline where commented.
Hand-written `prefer_initializing_formals` sites follow the lint-baseline
pattern above (public params feed private fields); the bare ones carry no
reason comment. The three `*.g.dart` entries are drift build_runner output.

Hand-written (8):

| File:line | Directive |
|---|---|
| `packages/adawy_core/lib/src/sync/outbox_service.dart:4` | `prefer_initializing_formals`  public `db`/`company` params |
| `packages/adawy_core/lib/src/net/retry_interceptor.dart:3` | `prefer_initializing_formals`  the public `sleeper` param |
| `packages/adawy_core/lib/src/auth/admin_auth.dart:1` | `prefer_initializing_formals` (no reason comment) |
| `packages/adawy_core/lib/src/notifications/notifications_repository.dart:1` | `prefer_initializing_formals` (no reason comment) |
| `packages/adawy_core/lib/src/admin/admin_quotes_repository.dart:1` | `prefer_initializing_formals` (no reason comment) |
| `apps/pack_app/lib/features/admin/contact/contact_admin_repository.dart:1` | `prefer_initializing_formals` (no reason comment) |
| `apps/pack_app/lib/features/admin/export/domain/export_contact_messages_usecase.dart:1` | `prefer_initializing_formals` (no reason comment) |
| `apps/shop_app/test/push_batch_live_test.dart:35` | `avoid_print`  the gated live run reports cleanup ids via stdout |

Generated  drift build_runner (3):

| File:line | Directive |
|---|---|
| `apps/shop_app/lib/data/database/app_database.g.dart:5` | `type=lint` |
| `packages/adawy_core/lib/src/sync/sync_db.g.dart:5` | `type=lint` |
| `apps/group_app/lib/features/chat/data/chat_database.g.dart:5` | `type=lint` |

No code changes accompany this section  ledger only.
