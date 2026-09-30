# Lint baseline — 2026-09-30 (RESOLVED same day)

Task 2.1 enabled `flutter_lints`, strict casts, strict raw types, and
`depend_on_referenced_packages` for the workspace packages. The first
`melos run analyze` recorded 10 findings; all 10 are fixed below —
the gate is green, this file is the ledger (not a debt pile).

## Resolved findings

| Package | File:line | Rule | Fix |
|---|---|---|---|
| `adawy_l10n` | `packages/adawy_l10n/lib/adawy_l10n.dart:5` | `unnecessary_library_name` | named directive → unnamed `library;` (keeps the doc comment attached, no `dangling_library_doc_comments`) |
| `adawy_core` | `packages/adawy_core/lib/adawy_core.dart:6` | `unnecessary_library_name` | named directive → unnamed `library;` |
| `adawy_core` | `packages/adawy_core/lib/src/net/retry_interceptor.dart:25` | `prefer_initializing_formals` | `ignore_for_file` — public `sleeper` param feeds private `_sleeper`; `this._sleeper` would force callers to pass `_sleeper:` |
| `adawy_core` | `packages/adawy_core/lib/src/sync/outbox_service.dart:32-33` | `prefer_initializing_formals` | `ignore_for_file` — public `db`/`company` params feed private fields (tenant isolation by construction) |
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
