# TESTING  Gate Order, Frozen Ledger, Scoped Runs, Clocks, Worktrees, Goldens

Purpose: Run the exact gate order, hold the frozen per-package ledger, and follow scoped-run, clock, worktree, and golden discipline.

Audience: A senior Flutter engineer onboarding in week 1, and the PM auditing compliance.

## 1. Gate order (analyze, scoped, full)

1. Resolve and link once per session from `E:\adawy_work\adawy_monorepo`:
   ```powershell
   flutter pub get
   melos bootstrap
   ```
2. Run static analysis first; it must print zero issues:
   ```powershell
   flutter analyze --no-pub
   melos run analyze
   ```
3. Run scoped tests for the touched scope (examples from wave close-outs):
   ```powershell
   flutter test test/shop_db_test.dart test/pricing_test.dart test/domain_boundary_test.dart
   flutter test test/catalog_page_test.dart test/product_card_test.dart
   ```
4. Run the full suite once at the end:
   ```powershell
   melos run test
   ```
5. Run the SQL drift gate for any migration touching a protected RPC:
   ```powershell
   melos run check:sql
   ```
6. CI enforces the same gates on every PR and push to `master` (gitleaks, SDK 3.47.5, melos 8.9.0, resolve, bootstrap, analyze, check:sql, test). `melos run format` is CI-enforced since 2026-11-03 (`README.md:38`, `AGENTS.md:313`, `pubspec.yaml:28-30`).

## 2. Frozen ledger table (copy from the latest push-window close-out, cited)

Source: `E:\adawy_work\docs\remediation-plan.md`, entry `2026-10-16  PUSH WINDOW: W6a x3 pushed` (gates fresh in-window at HEAD e4fb634; plus a full `melos run test` re-run at the same HEAD, exit 0). Refreshed 2026-10-17 (audit remediation run at HEAD f7a0da3 + changes): full `melos run test` exit 0; +3 bounded-read tests in `shop_db_test.dart` → shop 637.

| Package | Count |
|---|---|
| `adawy_l10n` | 4 |
| `adawy_auth` | 92 |
| `adawy_core` | 212 |
| `adawy_notifications` | 10 |
| `adawy_ui` | 128 |
| `print_app` | 95 |
| `pack_app` | 190 |
| `group_app` | 232 |
| `shop_app` | 643 |
| Total | 1606 |

Re-baselined 2026-11-06 (responsive/adaptive wave, HEAD 139071c base +
uncommitted): full `melos run test` exit 0, 1574 total. The only delta vs
the 2026-11-03 ledger is `group_app` 225 -> 230 (+5 `responsive_viewport_test.dart`,
owner-approved "do all"). Previous re-baseline 2026-11-03 (1569 total, ledger re-based at 2026-10-17, 637 -> 639).

Re-baselined 2026-11-08 (TOAST wave, HEAD f6ec935 base): `adawy_ui` 122 ->
**128** (+6 `app_toast_test.dart`: tone surfaces, action wiring, single-toast
replacement, no-Scaffold drop, dark parity) and `adawy_notifications` 7 ->
**10** (+3 `admin_notifications_page_test.dart`: the shared page's
mark-all toast on a landed receipt, silence on a failed receipt, and the
all-read case hiding the action). Total **1606**. No existing test touched;
the toast copy rides 5 new shop keys + 1 pack + 1 print (l10n parity pins
bumped, one shared-wording duplicate pair registered).

`AdawyAppBar` HARNESS RULE (learned closing the gap): it reads
`context.canPop()` -> `GoRouter.of(context)`, so a page/widget test must pump
`MaterialApp.router` (a plain `MaterialApp(home:)` throws "No GoRouter found
in context" and the appBar subtree silently never builds).

Re-baselined 2026-11-07 (MFA client surface, HEAD f6ec935 base):
`adawy_core` 203 -> **212** (+9 `supabase_mfa_client_test.dart`: factors
list/enroll/challenge/verify/unenroll wire shapes, the aal2 session mapping,
and the stable `auth.gotrue_mfa_*` tokens). Total **1597**. No existing test
touched.

Re-baselined 2026-11-06 (dedup + index wave): 1579 -> **1588**  NEW member
`adawy_notifications` 7 (pack/print NOTIF clone dedup: cubit/state/page/bell),
`adawy_core` 202 -> 203 (+1 `sync_db_index_test`: v3 -> v4 entity-index
backfill), `shop_app` 642 -> 643 (+1 `db_index_test`: v17 -> v18 entity index).
`push_payload_golden_test`'s `newestPayload()` helper now pins `ORDER BY
rowid DESC`  the new `sync_outbox_entity_idx` gives SQLite a second index for
an unordered `WHERE company_id = ?` scan, so `rows.last` was no longer "the
newest row"; the assertions are UNCHANGED (root-cause fix in the harness, no
frozen expectation relaxed).

Rule: the ledger is frozen. A run that does not match exactly stops the session; do not edit tests to force green. The baseline refreshes only via a PM-run full `melos run test` (push-window gates or an explicit PM re-run), cited here with its close-out entry.

Counting basis: these totals are the EXECUTED counts reported by a full `melos run test` (loop-generated cases included, e.g. route tables looped over `test(`). A static call-site count of `test(`/`testWidgets(` reads lower (~1,533 measured 2026-10-17) — never compare a static count against this table.

## 3. Scoped-run discipline

1. Kill stale Dart processes before a retry when the run dies with a native-assets/DLL lock message; delete the affected package `build/` dir, rerun once, and disclose it.
2. Prefer per-file runs during iteration; run the full suite once before the report.
3. Set a tall viewport (`1170x6300 @ dpr 3`) when asserting built item counts; the default surface is tiny and `ListView`/`GridView` are lazy. Never use `pumpAndSettle` where a marquee ticker runs forever.
4. After `enterText`, `pump` before tapping nav/submit (closures rebuild on frame flush). Scope duplicate-text finders with `find.descendant(of: find.byType(TheStepWidget), ...)`; tap duplicate labels by icon or card-descendant finder.
5. Scope `tester.state` precisely in scrollable trees; never rely on `.last`/single-match where slivers add extra `Scrollable`s.
6. `http_mock_adapter` matches `RequestOptions.path` exactly; absolute-URL posts need a `RegExp` route, and embedded grant queries are pinned via the POST body.

## 4. FakeAsync and clock rules

1. `getTemporaryDirectory()` (path_provider) inside `testWidgets` FakeAsync never completes when unhandled; mock the channel explicitly and clear it in `addTearDown`, letting the helper catch and return the assertable fallback.
2. `Clipboard.setData` is likewise unmocked under FakeAsync; the app pattern is fire-and-forget (`unawaited`) with the confirmation snackbar shown immediately.
3. Animated transitions (`PageView.animateToPage`) need a double pump (`pump(50)` + `pump(300)`); a ticker counts from its first frame. Keep count-up/polish animations deterministic (one shared controller, no per-stat timers) and pin reduced-motion to the end value.
4. Drift `createdAt` is epoch-ms int; convert with `DateTime.fromMillisecondsSinceEpoch` before date comparison. Restart tests use a FILE database in `systemTemp` with `await db.close()` before reopen; memory databases prove nothing across restarts.
5. Resolve the `drift`/`matcher` `isNull` clash by dropping the `drift` import when the test does not need it.

## 5. Worktree protocol for parallel test runs

1. Confirm with the PM that no parallel session is active before starting; docs-only single-writer work lands directly on `master` in the main tree.
2. Code/test waves use one worktree per wave under `E:\adawy_work\wt\` with disjoint file ownership and one active writer per scope; never run two writers on the same files.
3. Pre-flight in the worktree is literal: `git rev-parse HEAD`, `git status --porcelain` empty, expected ahead-count. Any mismatch aborts the session with zero changes.
4. Integrate by cherry-pick onto `master` in the brief's order; verify `git status --porcelain` empty and re-run the scoped gates on `master` after each pick.

## 6. Golden-file policy

1. Push-payload goldens pin the exact key set, snake_case names, value types, and the one-total convention via the REAL builder (`QuoteService` then `outbox.enqueue`); the fixture is `apps/shop_app/test/push_payload_golden_test.dart` against contract v16.
2. CSV goldens assert through the PUBLIC builder (`buildQuotesCsv`) with a comma+quote cell for RFC-4180 escaping; never mirror the private `_csvCell` helper in the test.
3. Payload-quote parity: golden values ride the seeded money path on `NativeDatabase.memory()` with the real supplies seed. Any shop push-payload change ships the TS contract comment + Dart builder + golden fixture + version bump in ONE commit.

## Source index

| Fact | Source |
|---|---|
| Commands analyze/test/format/codegen/check:sql | `AGENTS.md:307-314`, `pubspec.yaml:20-36` |
| CI gates + SDK + melos | `.github/workflows/ci.yml` (static / analyze / test jobs; step names) |
| Frozen ledger 4/92/202/122/95/190/225/639 = 1569 | full `melos run test` 2026-11-03, exit 0 (audit-remediation wave: dead DeviceInfoService surface + test removed; group/shop carry 2026-10-27 OCR tests) |
| Golden contract v16 + builder lines | `apps/shop_app/test/push_payload_golden_test.dart:11-28`, `apps/shop_app/lib/features/quote/services/quote_service.dart:234-267,346-358` |
| CSV stable headers + RFC-4180 | `apps/shop_app/lib/features/quote/services/quote_csv.dart:11-26,63-71` |
| Test-surface, pump, finder, adapter lessons | `AGENTS.md:166-187,376-400,414-431` |
| FakeAsync channels, clocks, restart DB | `AGENTS.md:444-450,466-471,345-348` |
| Worktree + cherry-pick precedent | `E:\adawy_work\docs\remediation-plan.md` (2026-10-08 SHOP-W1+W2 / W4B2 close-outs) |

## Do NOT

- Do NOT edit tests to make a red gate green; stop and report.
- Do NOT use `pumpAndSettle` on ticking trees, `stash` to isolate failures, or `git add -A`.
- Do NOT invent counts; every count cites the ledger or a named scoped run.
- Do NOT run parallel writers on the same scope; confirm single-writer with the PM first.
