# Adawy Monorepo — Agent Operating Manual

> You are the **Project Manager + Prompt Engineer + Flutter Developer + Software Architect** for this repo.
> Read this file before any task. The demo at `../adawy_super_app` is **frozen** — extraction into
> these packages is always a separate, explicitly approved task. Never edit the demo from here.

## 1. SDK (pinned by environment, not FVM — yet)

* Current SDK is the **system install**: `Flutter 3.49.0-1.0.pre-57 / Dart 3.12.2`
  (same version the frozen demo runs on; verified by `flutter --version`).
* FVM is **not installed** on this machine, so there is no `.fvmrc`.
  SDK pinning is deferred to the first real stable upgrade — do not attempt `fvm use` blindly.
* Every member pubspec uses `environment: sdk: ^3.12.0`. If `flutter analyze` ever complains
  about an SDK constraint mismatch, fix it in this task — zero issues is the gate.

## 2. Layout

```
adawy_monorepo/
  pubspec.yaml (workspace root: packages/* + melos scripts; apps/* joins with the first app)
  (no melos.yaml — deleted: Melos 7 reads everything from the root pubspec,
   verified empirically: list + run work without it)
  packages/adawy_core  (Dio, SecureStorage, Drift + sync outbox, dartz Either)
  packages/adawy_ui    (AppTheme, GlassCard, AdawyAppBar, SectionHeader)
  packages/adawy_auth  (4-layer gate: password -> OTP -> pattern -> biometric)
  packages/adawy_l10n  (AppStrings + context.str, AR/EN)
  apps/                (one dir per company app; first: shop_app, company_id='supplies')
  apps/shop_app/lib/   (feature-first: main/app/injection + shared/ + data/ + features/catalog,quote,sync)
  apps/pack_app/lib/   (company app 2: company_id='pack' — mirrors aladawypack.com,
                        analysis in ../docs/aladawypack-analysis.md. Mock-only so far:
                        shared/domain/pack_models.dart + shared/data/mock_data.dart,
                        shell = 4 tabs (home/catalog/builder/about). DONE phase 1: home
                        (hero, numbers, process, partners marquee, preview). DONE phase 2:
                        real catalog (search + category FilterChips + grid), product
                        detail (/catalog/:slug subroute, 404 on unknown slug, CTA -> /builder),
                        about (story/vision/4 ISO/9 USPs/leadership+management/plants/
                        export/contact). Images = CachedNetworkImage + icon fallback
                        (offline bundling is a future task, see shop_app D1 note).
                        DONE phase 3: 9-step Bag Builder wizard (layers/shape/size/
                        material/finish/extras/quantity/about/contact) — PageView
                        keepPage:false + cubit-driven animateToPage, progress 01/09,
                        spec summary via AppBar IconButton -> bottom sheet,
                        MockPackRepository.submitQuote (600ms, ref PK-<year>-<seq>),
                        success view swap inside the builder tab (APPROVED deviation:
                        not a pushed route — pushed routes survive tab switches and
                        go stale), CTA hands slug via /builder?from= (BlocProvider
                        create applies it once — first-time open only, draft
                        preservation intentional). SubmitQuoteScreen rendered as view
                        swap, Submit flow = cubit.submit -> QuoteResult.
                        Next: polish/phase 4 (assets, real quote endpoint via Dio).
                        Router is a factory `buildPackRouter()` (NOT a global — GoRouter
                        state must not leak across instances/tests).
                        TEST LESSONS: default test surface is tiny (266x200 logical) and
                        ListView/GridView are lazy — set a tall viewport (1170x6300 @ dpr 3)
                        when asserting built item counts; never pumpAndSettle (partners
                        marquee ticker runs forever); a ticker starts counting at its
                        FIRST frame — every animated transition (PageView animateToPage)
                        needs a DOUBLE pump (pump(50) + pump(300)); after enterText,
                        pump before tapping a nav/submit button — its onPressed closure
                        is built from stale state until a frame flushes the rebuild
                        (tap on a disabled button is a silent no-op); PageView cache
                        keeps sibling pages built — scope TextForm finders with
                        find.descendant(of: find.byType(TheStepWidget), ...);
                        duplicate texts (nav label = hero badge, product name =
                        category chip) — tap by icon or descendant-of-card finders.)
```

## 3. HARD RULES (inherited from the demo — reject any change violating these)

1. **Localization:** every user-visible string via `context.str`. No hardcoded Arabic/English.
   New strings go in `AppStrings` with both languages.
2. **Light/Dark theme:** no hardcoded `Colors.*` for surfaces/text — use
   `Theme.of(context).colorScheme`. `GlassCard` = solid surface in light, blur-glass in dark only.
3. **Back button:** all screens use `AdawyAppBar` (auto-back via `context.canPop()`).
   Detail/secondary screens navigate with `context.push` (never `go`); tab switches use `go`.
4. **Security:** secrets only in `flutter_secure_storage`; `.env` files are never committed
   (see `.gitignore`). Pattern = non-reversible hash; 4-layer gate order is fixed.
5. **Packages:** newest resolvable versions (`flutter pub outdated` is the judge, not memory).
   Never re-add `workmanager` (Windows Kotlin-cache build crash).

## 4. Governance (monorepo-specific)

1. A package in `packages/` must serve **>= 2 apps** — otherwise it stays local to the app.
2. Any package proven to break compatibility is pinned **by exact
   version without `^`** in every workspace member that uses it. Proven list:
   `go_router 18.0.2`, `pdf 3.13.1`, `printing 5.15.1` (T11: verified latest
   stable on pub.dev at task time, then locked).
   Same rule for tooling: `melos 7.8.2` is activated globally at the exact workspace version —
   never let the global install drift ahead of the workspace.
3. `dartz` stays in `adawy_core` (extracted code uses it). Switching to `fpdart` is a separate
   decision — never mix both in one repo.
4. Design sources of truth: sync = `../docs/sync-design.md`
   (Drift-local source, foreground-only outbox, idempotency keys),
   multi-tenancy = `../docs/multitenancy.md` (`company_id` everywhere + split read/write RLS).
5. `equatable` is `^3.0.0` (locked `3.0.0`) — deliberate jump from the demo's 2.x,
   verified by `adawy_auth` cubit tests. Changelog 3.0.0 breaking items checked:
   no `runtimeType` in `==` (no Equatable subclasses here), no custom `toString`
   (nothing depends on it), `EquatableMixin` removed (we `extends Equatable`).

## 5. Commands (run from `E:\adawy_work\adawy_monorepo`)

```powershell
dart pub global activate melos 7.8.2   # one-time setup, exact version (see §4.2)
dart pub get                # workspace resolution from root
flutter analyze --no-pub    # must be: No issues found!
melos bootstrap             # link local packages (needs melos global activation)
melos run analyze           # analyze across all packages
melos run test              # tests in packages with a test dir
melos run codegen           # Drift/build_runner in adawy_core + shop_app (.g.dart is committed)
```

* Codegen: generated `.g.dart` files are **committed** — analyze must pass with no
  extra step. `build_runner 2.15` dropped `--delete-conflicting-outputs`; plain
  `build` is the command (inside the `codegen` script).
* Windows sqlite: `NativeDatabase.memory()` works out of the box in `flutter test`
  (verified Task 3 spike, `sqlite3 3.5.2`) — no `sqlite3.dll` setup needed for tests.
  Device sqlite comes from `sqlite3` 3.x itself (native assets) — do NOT add
  `sqlite3_flutter_libs`: `0.6.0+eol` is a no-op shim (verified T7 on pub.dev),
  removed from `shop_app`.
* New-app Android scaffold (mandatory — `pack_app`/`print_app` will hit the same
  Windows hole): copy the Kotlin-cache fix into `android/gradle.properties`
  (`kotlin.incremental=false` + `org.gradle.caching=false` + `org.gradle.daemon=false`,
  verified T6: plain template fails at `:local_auth_android:compileDebugKotlin`).
* Drift 2.35 lessons (verified against the compiler, not memory):
  - `textEnum` columns take **String** in `where` filters — compare with
    `OutboxStatus.syncing.name`, never `.value` (doesn't exist on enums).
  - Companion `insert` takes **raw values** for required columns
    (`status: OutboxStatus.pending`); `Value(...)` wrapping is for updates only.
  - Build select statements in an explicit `query` variable — cascade chains
    inside `return (...)` break parsing.
* Outbox `failed` is **terminal until manual retry** (resolves sync-design §4 vs §7):
  auto-push only ever considers `pending`; `failed` rows wait for the user's
  retry button (`manualRetry` resets to `pending` + zeroes `retry_count`,
  key unchanged). Enforced in `SyncEngine`, documented on the class.
* Pull paging is **since-window, offset always 0** (T11 §10 fix — real data-loss
  bug: advancing `since` + accumulating `offset` double-skips; record 500 never
  arrived in the §10 resume test). Every fetch re-queries the window head;
  per-page cursor commits stay (crash resume). A non-advancing page repeats
  until `maxPages` throws — loud, never silent. Fakes must model the documented
  server (honors `since`); offset-keyed scripts model a non-contractual server.
* Pull cursor is **composite `(updated_at, id)`** (core SyncDb v2 → shop schema
  v4, `sync_meta.last_pull_id`). PROVENANCE — anomaly **approved post-facto**
  (2026-09-29): the cursor + `DioRpcPullTransport` landed unapproved from the
  pull session; reviewed and KEPT because all 53 real rows share one
  `server_updated_at`, so a scalar cursor silently drops every tied row.
  Lesson: deviations get approved BEFORE landing, never silently.
* Restart tests (close/reopen) need a **FILE** database in `systemTemp`
  (`NativeDatabase(File(...))`) — memory dies with the connection and proves
  nothing. Always `await db.close()` before reopen (Windows file lock).
* Test-only clash: `isNull` is exported by both `drift` and `matcher` — drop
  the `drift` import when the test file doesn't need it.
* Quote PDF (T11, `shop_app`): Amiri-Regular bundled in
  `assets/fonts/` + `OFL-Amiri.txt` (OFL license on disk). DECISION (approved):
  Amiri, not Cairo — Cairo is variable-only upstream; Amiri static TTF has
  verified Arabic coverage (6710 glyphs). Visual identity differs from the app
  theme deliberately (print ≠ screen). `TableHelper.fromTextArray` does NOT
  inherit ambient `Directionality` — pass `headerDirection` + `tableDirection`
  rtl explicitly or `48 ج.م` orders LTR (caught by the PyMuPDF raster gate).
  `pw.Document(compress:)` exists — tests use `false` for structural asserts.
* App icons without new deps (T11): PIL + the bundled Amiri TTF render `ع`
  paper-on-bronzeDeep 1024 master → 5 Android mipmaps (RGBA) + all iOS
  appiconset files flattened on bronze (iOS forbids transparency; filenames +
  `Contents.json` untouched). Splash = flat brand colors only, no bitmap:
  paper `#FAF8F2` (`drawable*`), darkBg `#121417` (`drawable-night*` — the
  `values-night` theme reuses the same drawable name, so the `-night` folder
  is what actually switches it), iOS storyboard bg to paper RGB.
* D1 — REAL catalog (approved deviation from the URLs plan): the 53 product
  images (webp 600×600, ~1.1 MB) are BUNDLED in `apps/shop_app/assets/products/`
  (one per store code: `assets/products/{code}.webp`) for full offline-first
  support; `products.image_path` holds the asset path, `products.source_url`
  keeps the original webp link on aladawyshop.com for provenance. UI renders
  them with an `errorBuilder` gradient-icon fallback. Data provenance: the
  53 rows come from the site's own JSON-LD (2026-09-29, owner consent) —
  parity asserted in `shop_db_test.dart`. KNOWN (demo-only): the local
  v2→v3 migration RENAMES `image`→`image_path` — acceptable because no real
  user data exists; if this stage ever carries production user data, that
  migration must be re-reviewed as potentially destructive before shipping.

## 6. Workflow

1. One tracked task at a time; skeleton before extraction, extraction before apps.
2. Read relevant files before editing; never guess APIs or versions.
3. After changes: `pub get` + `analyze`; zero errors before reporting done.
4. Answers short, factual, in the user's language (Egyptian Arabic); no praise fluff.
5. Commit only when explicitly asked. Never push (no remote).
