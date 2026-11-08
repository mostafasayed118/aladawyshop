# Adawy Monorepo  Agent Operating Manual

> You are the **Project Manager + Prompt Engineer + Flutter Developer + Software Architect** for this repo.
> Read this file before any task. The demo at `../adawy_super_app` is **frozen**  extraction into
> these packages is always a separate, explicitly approved task. Never edit the demo from here.

## 1. SDK (pinned by environment, not FVM  yet)

* Current SDK is the **system install**: `Flutter 3.47.5 stable / Dart 3.13.4`
  (upgraded from `3.49.0-1.0.pre-57 / Dart 3.12.2` by TASK SDK-EXEC, 2026-10-01 —
  the pre-release string ran ahead of stable, but stable now ships the newer Dart;
  verified by `flutter --version`).
* FVM is **not installed** on this machine, so there is no `.fvmrc`.
  SDK pinning is deferred to the first real stable upgrade  do not attempt `fvm use` blindly.
* Every member pubspec uses `environment: sdk: ^3.12.0` (caret accepts 3.13.x  no edit
  was needed for the 3.47.5 upgrade). If `flutter analyze` ever complains
  about an SDK constraint mismatch, fix it in this task  zero issues is the gate.
* `flutter pub get` on the 3.47 toolchain auto-adds additive `analyzer.exclude`
  blocks (`build/**`, platform dirs) to each member's `analysis_options.yaml`.
  KEEP them (pure additions, upstream-recommended)  do not fight the tool.

## 2. Layout

```
adawy_monorepo/
  pubspec.yaml (workspace root: packages/* + melos scripts; apps/* joins with the first app)
  (no melos.yaml  deleted: Melos 7 reads everything from the root pubspec,
   verified empirically: list + run work without it)
  packages/adawy_core  (Dio, SecureStorage, Drift + sync outbox, dartz Either)
  packages/adawy_ui    (AppTheme, GlassCard, AdawyAppBar, SectionHeader)
  packages/adawy_auth  (4-layer gate: password -> OTP -> pattern -> biometric)
  packages/adawy_l10n  (AppStrings + context.str, AR/EN)
  packages/adawy_notifications  (SHARED live-read admin inbox: cubit + state
                        + page + bell. Serves pack_app + print_app since the
                        2026-11-06 dedup of the byte-cloned NOTIF 2B-2/2B-3
                        features; shop/group keep their Drift+realtime centers
                         a different architecture, not a copy. It owns the
                        flutter_bloc dependency because adawy_core and
                        adawy_ui are bloc-free by contract.)
  apps/                (one dir per company app; first: shop_app, company_id='supplies')
  apps/shop_app/lib/   (feature-first: main/app/injection + shared/ + data/ + features/catalog,quote,sync)
  apps/pack_app/lib/   (company app 2: company_id='pack'  mirrors aladawypack.com,
                        analysis in docs/aladawypack-analysis.md. Mock-only so far:
                        shared/domain/pack_models.dart + shared/data/mock_data.dart,
                        shell = 4 tabs (home/catalog/builder/about). DONE phase 1: home
                        (hero, numbers, process, partners marquee, preview). DONE phase 2:
                        real catalog (search + category FilterChips + grid), product
                        detail (/catalog/:slug subroute, 404 on unknown slug, CTA -> /builder),
                        about (story/vision/4 ISO/9 USPs/leadership+management/plants/
                        export/contact). Images = CachedNetworkImage + icon fallback
                        (offline bundling is a future task, see shop_app D1 note).
                        DONE phase 3: 9-step Bag Builder wizard (layers/shape/size/
                        material/finish/extras/quantity/about/contact)  PageView
                        keepPage:false + cubit-driven animateToPage, progress 01/09,
                        spec summary via AppBar IconButton -> bottom sheet,
                        MockPackRepository.submitQuote (600ms, ref PK-<year>-<seq>),
                        success view swap inside the builder tab (APPROVED deviation:
                        not a pushed route  pushed routes survive tab switches and
                        go stale), CTA hands slug via /builder?from= (BlocProvider
                        create applies it once  first-time open only, draft
                        preservation intentional). SubmitQuoteScreen rendered as view
                        swap, Submit flow = cubit.submit -> QuoteResult.
                        DONE phase 4: real submit path  Supabase `pack-quote`
                        Edge Function (FIRST deployed function in the monorepo;
                        shop's S2/S3 functions were designed but never
                        deployed): POST validated server-side (name/email/phone
                        mirroring client rules), writes `pack_quotes` (RLS on,
                        ZERO policies  service_role-only writes, INTENTIONAL:
                        advisor INFO is expected), reference via
                        `pack_quote_ref_seq` start 10000 -> PK-<year>-<seq>,
                        verify_jwt=true (app sends the public anon key as
                        Bearer). Flutter: adawy_core SupabaseConfig.resolve()
                        (packages/adawy_core/lib/src/net/supabase_config.dart)
                        (same pattern+project as shop_app), PackApiClient (Dio
                        5.11.1 exact, same pin as shop), RemotePackRepository
                        (every throw -> QuoteFailure; payload snake_case
                        asserted by exact-match adapter test), injection picks
                        Remote vs Mock via --dart-define=PACK_USE_REMOTE_API.
                        Images OFFLINE-FIRST: 49 files bundled in
                        assets/pack/{products,partners,leadership}/ (15+31+3,
                        620KB total  site webp is already tiny; owner-site
                        parity), shared/widgets/pack_image.dart = PackImage
                        (mirrors CachedNetworkImage API; assetPathFor maps URL
                        patterns -> asset, falls back network -> icon) +
                        providerFor (CircleAvatar). Dev dep http_mock_adapter
                        0.6.1 for Dio tests. pack_app tests: 72 green.
                        DONE phase 5: ADMIN CONSOLE closes the loop (submit ->
                        review). Edge Function `pack-admin-quotes` (verify_jwt
                        + X-Admin-Pin checked server-side; service_role read;
                        ordered created_at desc limit 100). DEVIATION (flagged,
                        needs rotation when a token with
                        edge_functions_secrets_write exists): ADMIN_PIN not
                        settable as a project secret with the current CLI token
                        -> DEMO fallback `?? '1971'` lives in the function code
                        (STATUS 2026-09-30: fallback DELETED, fails closed —
                        see Security Decisions below; set the secret before
                        deploying).
                        (client carries NO secret  PIN is typed per session).
                        PRODUCTION = Supabase Auth + RLS policy for the admin
                        role + delete the fallback. Flutter:
                        features/admin/ (PackAdminQuote model + PackAdminRepo
                        - 401 -> PackAdminUnauthorized - + AdminQuotesScreen:
                        PIN gate -> list -> detail bottom sheet with copy
                        phone/email via Clipboard); route /admin TOP-LEVEL
                        (pushed full-screen, not a shell branch); discreet
                        TextButton entry at the bottom of About; l10n_x now
                        exports AppStrings. l10n packAdmin* strings.
                        DONE phase 6: POLISH + RELEASE GATE. (1) Count-up
                        stats on home (_NumbersGrid -> stateful, ONE shared
                        1600ms AnimationController, stagger via per-index
                        Interval curves  NO per-stat timers so tests stay
                        deterministic; reduced-motion pins value to 1).
                        (2) Wizard: TweenAnimationBuilder on the progress bar
                        + AnimatedSwitcher on the step number. (3) LAMINATE
                        EXPLIDER (the wow shot): product detail's 7-layer
                        horizontal chips replaced by a vertical exploded stack
                        coupled to the PAGE ScrollController  section's
                        localToGlobal vs viewportDimension maps to a clamped
                        explode factor (collapsed below fold, exploded at 45%),
                        vertical gaps lerp 4->18px + symmetric center-out fan
                        (Transform.translate, direction-neutral AR/EN); sized
                        by the exploded gap = overflow-impossible; SizedBox
                        108px horizontal ListView deleted. (4) Router: pushed
                        routes (catalog/:slug, /admin) use a shared
                        _pushTransition CustomTransitionPage (fade + 3% up
                        slide, 250ms). (5) Hero entrance: one-shot
                        TweenAnimationBuilder fade+rise 500ms. (6) EN +
                        dark smoke tests (phase6_smoke_test.dart): tab sweep
                        in EN + theme cycle (brightness_auto icon -> light ->
                        dark) asserting no overflow exceptions. SECTIONHEADER
                        FIX (adawy_ui, affects shop too): title Flexible+Spacer
                        -> Expanded, action TextButton wrapped in Flexible —
                        EN strings at 390px overflowed; ROOT CAUSE was test
                        font metrics: google_fonts Cairo is NOT bundled ->
                        flutter_test renders AHEM BLOCK GLYPHS (every char =
                        fontSize-wide square) -> 'See the full catalogue' =
                        275px vs ~140 real. Lesson: test-environment overflows
                        with google_fonts are exaggerated but the layout must
                        still survive them. (7) RELEASE GATE: flutter build apk
                        --release green  universal 53MB + split-per-abi
                        16.2/18.6/20MB (split = the deliverable; universal
                        carries 3 engine copies). pack_app tests: 75 (72 + 3
                        smoke). CLOSING DELIVERABLES: README.md at the repo
                        root (setup + gates + PACK_USE_REMOTE_API warning +
                        admin PIN deviation); docs/interview-script.md (the
                        3-minute demo script + pre-demo checklist); FINAL
                        APK REBUILT WITH --dart-define=PACK_USE_REMOTE_API=true
                        (the earlier animation build lacked it = would have
                        shipped the MOCK quote repo and the admin demo would
                        have shown nothing  deliverable = split-per-abi
                        arm64 18.6MB, verified by timestamp); PK-2026-SEED1
                        deleted so the admin list starts clean for the demo.
                        NEXT: plant photos on home hero (no assets scraped
                        for factories yet). Contact form DONE
                        (PACK-BACKEND-2: pack-contact fn ACTIVE +
                        20261003120000/03130000 applied live).
                        DONE phase 7 (2026-09-30, Task 5.7  real auth for
                        admin, PIN era OVER): `pack-admin-quotes` Edge
                        Function RETIRED (deleted, ADMIN_PIN secret unset,
                        retired URL → 404); `20260930150000_pack_admin_rls.sql`
                        APPLIED (`pack_quotes_admin_select`  own-company
                        rows where user_companies.role='admin'; additive,
                        anon reads still []); client reads PostgREST with the
                        admin's user JWT (PackAdminAuth boundary on the
                        shared SupabaseAuthClient + SecureStorageService,
                        401/403 → PackAdminUnauthorized, login/restore/
                        sign-out UI, PIN strings deleted from l10n).
                        Admin `pack-admin@adawygroup.com` + (pack, admin)
                        membership created, email confirmed. LIVE-VERIFIED:
                        admin JWT → 1 row, anon → 0, non-admin authed → 0
                        (TEST row via live pack-quote + deleted, table clean).
                        pack_app tests: 105 green.
                        Router is a factory `buildPackRouter()` (NOT a global  GoRouter
                        state must not leak across instances/tests).
                        TEST LESSONS: default test surface is tiny (266x200 logical) and
                        ListView/GridView are lazy  set a tall viewport (1170x6300 @ dpr 3)
                        when asserting built item counts; never pumpAndSettle (partners
                        marquee ticker runs forever); a ticker starts counting at its
                        FIRST frame  every animated transition (PageView animateToPage)
                        needs a DOUBLE pump (pump(50) + pump(300)); after enterText,
                        pump before tapping a nav/submit button  its onPressed closure
                        is built from stale state until a frame flushes the rebuild
                        (tap on a disabled button is a silent no-op); PageView cache
                        keeps sibling pages built  scope TextForm finders with
                        find.descendant(of: find.byType(TheStepWidget), ...);
                        duplicate texts (nav label = hero badge, product name =
                        category chip)  tap by icon or descendant-of-card finders;
                        http_mock_adapter matches RequestOptions.path EXACTLY
                         a client posting an ABSOLUTE url (supabase auth)
                        never matches a '/path' string, use a RegExp route;
                        the grant query embedded in that url is NOT split
                        into queryParameters, pin the grant via the POST body;
                        Get-Content -Raw decorates strings (PSPath...) and
                        breaks ConvertTo-Json  wrap in "$()".)
```

Sanctioned naming exceptions (IMP-4, 2026-10-14; clarified 2026-10-17):
pack_app and print_app MIX `*_page.dart` (home/catalog/about mirror pages)
with `*_screen.dart` (builder/admin/contact/submit feature screens); shop's
convention is `*_page.dart`. print_app prefixes its feature cubits
(`print_quote_cubit`, `print_notifications_cubit`). Grandfathered + sanctioned
 no rename in drive-by tasks (the M-effort rename was explicitly declined).
New builder/admin/contact-style features in pack/print use `*_screen.dart`;
legacy mirror pages stay `*_page.dart`.

## 3. HARD RULES (inherited from the demo  reject any change violating these)

1. **Localization:** every user-visible string via `context.str`. No hardcoded Arabic/English.
   New strings go in `AppStrings` with both languages.
2. **Light/Dark theme:** no hardcoded `Colors.*` for surfaces/text  use
   `Theme.of(context).colorScheme`. `GlassCard` = solid surface in light, blur-glass in dark only.
3. **Back button:** all screens use `AdawyAppBar` (auto-back via `context.canPop()`).
   Detail/secondary screens navigate with `context.push` (never `go`); tab switches use `go`.
4. **Security:** secrets only in `flutter_secure_storage`; `.env` files are never committed
   (see `.gitignore`). Pattern = non-reversible hash; 4-layer gate order is fixed.
   **P3 truth note (2026-10-07):** layers 2–4 of the gate (OTP / pattern /
   biometric) are **device-privacy / screen-lock layers, not server-side
   authentication**  the server authenticates the password grant only.
   Genuine 2FA for privileged accounts requires **Supabase MFA (TOTP)** —
   flagged as a FOLLOW-UP needing a backend decision.
5. **Packages:** newest resolvable versions (`flutter pub outdated` is the judge, not memory).
   Never re-add `workmanager` (Windows Kotlin-cache build crash).

## 4. Governance (monorepo-specific)

1. A package in `packages/` must serve **>= 2 apps**  otherwise it stays local to the app.
2. Any package proven to break compatibility is pinned **by exact
   version without `^`** in every workspace member that uses it. Proven list:
   `go_router 18.0.2`, `pdf 3.13.1`, `printing 5.15.1` (T11: verified latest
   stable on pub.dev at task time, then locked).
   Same rule for tooling: `melos 8.9.0` is activated globally at the exact workspace version —
   never let the global install drift ahead of the workspace. (Bumped 7.8.2→8.9.0
   2026-10-02, TASK DEPS-REFRESH: scripts re-verified on 8; side effect  melos 8.9.0's
   own `platform` constraint excludes 3.2.0, so the lock holds platform 3.1.6 until
   upstream melos loosens it.)
3. `dartz` stays in `adawy_core` (extracted code uses it). Switching to `fpdart` is a separate
   decision  never mix both in one repo.
4. Design sources of truth: sync = `docs/sync-design.md`
   (Drift-local source, foreground-only outbox, idempotency keys),
   multi-tenancy = `docs/multitenancy.md` (`company_id` everywhere + split read/write RLS).
5. `equatable` is `^3.0.0` (locked `3.0.0`)  deliberate jump from the demo's 2.x,
   verified by `adawy_auth` cubit tests. Changelog 3.0.0 breaking items checked:
   no `runtimeType` in `==` (no Equatable subclasses here), no custom `toString`
   (nothing depends on it), `EquatableMixin` removed (we `extends Equatable`).
6. **Known deviations (demo-accepted, tracked):**
   - `pack-admin-quotes` Edge Function SHIPPED an `ADMIN_PIN ?? '1971'`
     DEMO fallback (STATUS 2026-09-30: DELETED  fails closed + throttled,
     see Security Decisions below)  CLOSED 2026-09-30: capable token
     arrived, `ADMIN_PIN` secret SET, fallback deleted, all 3 functions
     deployed + probe-verified live (client carries NO secret  the PIN is
     typed per session in the UI). Remaining: Supabase Auth + RLS
     admin-role policy (Task 5.7), in a SEPARATE commit.
   - shop push totals: the client payload carries ONE total (the chosen
     tier) by design, golden-pinned in push_payload_golden_test.dart.
     Since QUOTES-PUSH 2026-10-04 the server recomputes and stores BOTH
     gross totals (the old other-column zeroing is gone) and TIER-BRIDGE
     2026-10-07 persists the quote-level tier (`quotes.tier`). The old
     TODO(prod) is DONE: the quotes list/view exists and
     `notify_quote_event` reports the exact chosen-tier total.
   - **TASK SDK-EXEC (2026-10-01)  bump outcomes under Flutter 3.47.5 / Dart 3.13.4:**
     KEPT: build_runner 2.16.1 (+ analyzer 13.3, build 4.0.11, `_fe_analyzer_shared` 103 —
     solver-held), sqlite3 3.7.0 (root-declared), meta 1.19.0 + intl 0.20.3 (lock refresh).
      **CLOSED 2026-10-01 (TASK GF9, commit effc5ca):** `google_fonts` is now **9.0.0** —
      the `material_ui 1.5.0` forked-`TextTheme` collision was fixed by dropping
      `cairoTextTheme(base)` (its param/return are the fork's type, unfixable by import
      prefix) and building via `base.copyWith(...)` + the 3 remaining styles through
      `GoogleFonts.cairo(textStyle:)`  byte-equivalent output. `device_preview` **3.0.0
      LANDED** (TASK DP-MIGRATE  supersedes the 2026-10-01 AOT-failure analysis above,
      whose API break upstream has since shipped fixed): `DevicePreview` became the
      app binding, so `adawyPreview` installs it via `DevicePreview.enable(enabled:)`
      before `runApp` and returns the app untouched  the binding itself wraps the root
      (`wrapWithDefaultView`); the migration is documented at the top of
      `adawy_ui/lib/src/preview/adawy_preview.dart`.
   - core auth errors = stable diagnostic tokens, no bilingual text, no server detail echo (closes audit-2026-10-04 #3).
7. **Responsive standard (approved 2026-09-30, binding):** breakpoints
   mobile <600 / tablet 600–1023 / desktop >=1024; wide >=1440 is a
   content-cap ONLY (`AdawyContentWidth`), never a fourth layout.
   Structural decisions (drawer vs sidebar, sheet vs side panel, list vs
   table) = WINDOW decision via `AppBreakpoints.windowOf`; grids/flows =
   LOCAL decision via `LayoutBuilder`/`SliverLayoutBuilder` +
   `adawyGridDelegate` (helpers live in `adawy_ui/lib/src/responsive/`,
   exported from the barrel). pack_app is fully migrated (home, catalog,
   detail two-pane, builder side panel, about, admin table) and
   `shop_app`'s catalog grid stretches 2/3/4. Full table + rules +
    viewport-test matrix (375/430/810/1080/1440): `docs/RESPONSIVE_STANDARD.md`,
    gate: `apps/pack_app/test/responsive_viewport_test.dart`. Grid-card
    imagery must be `Flexible` (default test surface 800×600 logical =
    tablet band → shorter cells squeeze the photo, never overflow).
8. **File-length cap (2026-10-05, SHOP-TRIM/L10N-SPLIT lesson):** a lib/
    Dart file targets **<= 500 lines**  the DCM `avoid-long-files`
    default (the only published Dart-community number; Effective Dart
    and the SDK linter set none). Applies to NEW code and growth; every
    lib file is at/under the cap except the measured exception rows in
    `docs/file-cap-exceptions.md` — that table is the SINGLE source of
    truth for current newline counts, library totals, and the per-wave
    re-measure log (enforced by the CI guard; refresh its rows after any
    wave that touches a listed file).
    Part files (`part of`) + pure data files (theme/seed) count toward
    their parent library's readability, not as standalone violations —
    split them only when they grow their own internal complexity.
9. **Cubit state placement (2026-10-05, FILE-INVENTORY-AUDIT
    decision):** a Cubit's public State class  plus the enums that
    describe its shape (status/sort/tab enums)  lives in a sibling
    `<name>_state.dart` and is re-exported from the cubit file
    (`export 'cart_state.dart';`), matching the community scaffold
    (bloc_cli / Very Good Ventures). The export shim keeps all
    existing call-site imports working unchanged. Sealed verdict
    hierarchies and transport gateway abstractions stay with the
    Cubit (transport contracts, not state shape).
10. **Transient feedback (2026-11-08, TOAST wave):** every confirmation /
    failure toast goes through `showAppToast` (`adawy_ui`
    `src/feedback/app_toast.dart`)  never a raw `ScaffoldMessenger
    .showSnackBar`. One helper fixes width, radius, insets, the 3s default,
    the one-toast-at-a-time rule and the light/dark surface pairs, and it
    degrades silently when no Scaffold is mounted. Tone: `success` for a
    landed write, `error` for a failed one, `info` for neutral hints. Copy
    ALWAYS comes from `context.str` (HARD RULE 1). House rule: raise the
    toast from the PAGE context after a dialog/sheet pops, not from the
    dialog builder.

## 5. Commands (run from `E:\adawy_work\adawy_monorepo`)

```powershell
dart pub global activate melos 8.9.0   # one-time setup, exact version (see §4.2)
dart pub get                # workspace resolution from root
flutter analyze --no-pub    # must be: No issues found!
melos bootstrap             # link local packages (needs melos global activation)
melos run analyze           # analyze across all packages
melos run test              # tests in packages with a test dir
melos run format            # dart format --set-exit-if-changed (CI gate since 2026-11-03)
melos run codegen           # Drift/build_runner in adawy_core + shop_app + group_app (.g.dart is committed)
```

* Codegen: generated `.g.dart` files are **committed**  analyze must pass with no
  extra step. `build_runner 2.15+` dropped `--delete-conflicting-outputs`; plain
  `build` is the command (inside the `codegen` script). Verified byte-identical
  `.g.dart` output on 2.16.1 (TASK SDK-EXEC).
* Windows sqlite: `NativeDatabase.memory()` works out of the box in `flutter test`
  (verified Task 3 spike on `sqlite3 3.5.2`, re-verified 3.7.0  TASK SDK-EXEC) —
  no `sqlite3.dll` setup needed for tests.
  Device sqlite comes from `sqlite3` 3.x itself (native assets)  do NOT add
  `sqlite3_flutter_libs`: `0.6.0+eol` is a no-op shim (verified T7 on pub.dev),
  removed from `shop_app` (the root pubspec still carries the shim for legacy
  tooling + now declares `sqlite3: ^3.7.0` explicitly so the drift transitive
  is lock-managed/upgradable  pub cannot target-upgrade an undeclared package).
* New-app Android scaffold (mandatory  `pack_app`/`print_app` will hit the same
  Windows hole): copy the Kotlin-cache fix into `android/gradle.properties`
  (`kotlin.incremental=false` + `org.gradle.caching=false` + `org.gradle.daemon=false`,
  verified T6: plain template fails at `:local_auth_android:compileDebugKotlin`).
* Drift 2.35 lessons (verified against the compiler, not memory):
  - `textEnum` columns take **String** in `where` filters  compare with
    `OutboxStatus.syncing.name`, never `.value` (doesn't exist on enums).
  - Companion `insert` takes **raw values** for required columns
    (`status: OutboxStatus.pending`); `Value(...)` wrapping is for updates only.
  - Build select statements in an explicit `query` variable  cascade chains
    inside `return (...)` break parsing.
* Outbox `failed` is **terminal until manual retry** (resolves sync-design §4 vs §7):
  auto-push only ever considers `pending`; `failed` rows wait for the user's
  retry button (`manualRetry` resets to `pending` + zeroes `retry_count`,
  key unchanged). Enforced in `SyncEngine`, documented on the class.
* Pull paging is **since-window, offset always 0** (T11 §10 fix  real data-loss
  bug: advancing `since` + accumulating `offset` double-skips; record 500 never
  arrived in the §10 resume test). Every fetch re-queries the window head;
  per-page cursor commits stay (crash resume). A non-advancing page repeats
  until `maxPages` throws  loud, never silent. Fakes must model the documented
  server (honors `since`); offset-keyed scripts model a non-contractual server.
* Pull cursor is **composite `(updated_at, id)`** (core SyncDb v2 → shop schema
  v4, `sync_meta.last_pull_id`). PROVENANCE  anomaly **approved post-facto**
  (2026-09-29): the cursor + `DioRpcPullTransport` landed unapproved from the
  pull session; reviewed and KEPT because all 53 real rows share one
  `server_updated_at`, so a scalar cursor silently drops every tied row.
  Lesson: deviations get approved BEFORE landing, never silently.
* Restart tests (close/reopen) need a **FILE** database in `systemTemp`
  (`NativeDatabase(File(...))`)  memory dies with the connection and proves
  nothing. Always `await db.close()` before reopen (Windows file lock).
* Test-only clash: `isNull` is exported by both `drift` and `matcher`  drop
  the `drift` import when the test file doesn't need it.
* Quote PDF (T11, `shop_app`): Amiri-Regular bundled in
  `assets/fonts/` + `OFL-Amiri.txt` (OFL license on disk). DECISION (approved):
  Amiri, not Cairo  Cairo is variable-only upstream; Amiri static TTF has
  verified Arabic coverage (6710 glyphs). Visual identity differs from the app
  theme deliberately (print ≠ screen). `TableHelper.fromTextArray` does NOT
  inherit ambient `Directionality`  pass `headerDirection` + `tableDirection`
  rtl explicitly or `48 ج.م` orders LTR (caught by the PyMuPDF raster gate).
  `pw.Document(compress:)` exists  tests use `false` for structural asserts.
* App icons without new deps (T11): PIL + the bundled Amiri TTF render `ع`
  paper-on-bronzeDeep 1024 master → 5 Android mipmaps (RGBA) + all iOS
  appiconset files flattened on bronze (iOS forbids transparency; filenames +
  `Contents.json` untouched). Splash = flat brand colors only, no bitmap:
  paper `#FAF8F2` (`drawable*`), darkBg `#121417` (`drawable-night*`  the
  `values-night` theme reuses the same drawable name, so the `-night` folder
  is what actually switches it), iOS storyboard bg to paper RGB.
* D1  REAL catalog (approved deviation from the URLs plan): the 53 product
  images (webp 600×600, ~1.1 MB) are BUNDLED in `apps/shop_app/assets/products/`
  (one per store code: `assets/products/{code}.webp`) for full offline-first
  support; `products.image_path` holds the asset path, `products.source_url`
  keeps the original webp link on aladawyshop.com for provenance. UI renders
  them with an `errorBuilder` gradient-icon fallback. Data provenance: the
  53 rows come from the site's own JSON-LD (2026-09-29, owner consent) —
  parity asserted in `shop_db_test.dart`. KNOWN (demo-only): the local
  v2→v3 migration RENAMES `image`→`image_path`  acceptable because no real
  user data exists; if this stage ever carries production user data, that
  migration must be re-reviewed as potentially destructive before shipping.
* Shop UI test lessons (CATALOG-UX rounds 2-3, 2026-10-03):
  - Lazy footer slivers (shelfEnd) only materialize within
    viewport+cacheExtent  tests need a drag LOOP until
    `finder.evaluate().isNotEmpty`, one drag + one expect is flaky.
  - Toggling a control AFTER scrolling leaves it off-screen  interact
    BEFORE scrolling, or re-scroll back.
  - `ensureVisible` throws "No element" on NOT-YET-BUILT lazy children —
    drag until built first (it cannot build them for you).
  - `find.text` does not match `Text.rich`  the search-highlight spans
    only apply when a query matches; plain `Text` otherwise (keeps old
    finders green).
  - AHEM WRAP-STARVATION (history row bug, found via a 3-row viewport
    test): in test envs google_fonts is NOT bundled → every char renders
    at full fontSize width → a Row's unflexed children (badge 152px +
    total 112px) starve the `Expanded` to ~20px → long Texts wrap into
    ~24 lines (row height 476→1052px). Real Cairo fits fine  the bug is
    test-only UNTIL the extra height pushes later rows out of
    viewport+cacheExtent and lazy finders miss them (an old test can pass
    by luck: 3 x 476px rows still built at the 6300px surface; adding an
    id line doubled row height and the 3rd row vanished). Fix: maxLines:1
    + ellipsis on the squeezed texts (no visual change on real devices).
    Corollary: a passing "tall viewport builds N rows" test can be
    silently relying on massive wrapped rows  probe row RENDER BOXES
    (`e.renderObject as RenderBox).size` when row-count assertions fail
    after layout-only edits.
  - share_plus v13 fail-silent: `SharePlus.instance.share(ShareParams(...))`
    inside try/catch  MissingPluginException in tests is swallowed by the
    page's catch (button smoke-testable).
  - Plugin-backed widgets behind an injectable seam (house pattern):
    ScanPage takes `scannerBuilder` so tests never construct
    MobileScannerController; keep the controller NULL until the real view
    builds (`_controller?.dispose()` in dispose)  a `late final`
    controller is INSTANTIATED by dispose() itself and touches platform
    channels in plugin-less tests.
  - Quote items reference the LOCAL product UUID (`products.id`), not the
    store code  every shelf join (receipt, history name search) keys the
    map by `p.id`. Joining by `p.code` silently yields empty names (no
    exception  the search just matches nothing).
  - CATALOG-UX round 6 lessons (2026-10-03):
    - Horizontal-ListView children inside the cacheExtent are LAID OUT but
      NOT PAINTED → `find.text` (skipOffstage:true default) misses them
      even though `t.allWidgets` shows the Text. `ensureVisible` works on
      the laid-out render box and makes the child hittable  do NOT fight
      drag directions in RTL (Scrollable.first is also usually the search
      TextField's inner scrollable, not the list you mean).
    - Flutter 3.47 flutter_test signatures: `WidgetTester.element<T>`
      takes the ELEMENT type bound (not Widget) and `ensureVisible` takes
      a FINDER  `finder.evaluate().single` is the escape hatch.
    - When a new UI element reuses an existing label (filter chips sharing
      badge copy), every `findsOneWidget/findsNothing` on that label
      across the suite breaks  scope old assertions to the owning widget
      (`find.descendant(of: find.byType(QuoteSyncBadge), ...)`) or bump
      counts with a comment.
    - Adding a trailing icon to a Row with an Expanded re-triggers the
      AHEM wrap-starvation on the OTHER unflexed children  the total
      needed Flexible+ellipsis too (the badge was already flexed-safe).
    - CATALOG-UX round 7 lessons (2026-10-03):
      - A BlocBuilder added to an existing bottom bar makes the provider
        EAGER (initState read) where the old tap-time context.read was
        lazy  every harness that pumps the page without CartCubit above
        it (smoke pageShell) throws ProviderNotFoundException. Add the
        provider to the harness, not a guard in the widget.
      - The empty-state rename (noResults → query-echo copy when a query
        is set) silently breaks old `find.text(str.noResults)` asserts —
        keep the generic getter for the no-query case and update the old
        test to the query-aware one.
      - ScannerManual-entry dialog rides the SAME `_onCode` path  test
        both the known-code floor and the empty-submit no-op via the
        dialog, not a second decode path.
      - CATALOG-UX round 8 lessons (2026-10-03):
        - `getTemporaryDirectory()` (path_provider channel) inside a
          testWidgets FakeAsync NEVER COMPLETES when unhandled  no
          MissingPluginException, the test just stalls/passes vacuously.
          Mock the channel explicitly:
          `defaultBinaryMessenger.setMockMethodCallHandler(const
          MethodChannel('plugins.flutter.io/path_provider'), (call) async
          => null)` + `addTearDown` clear; a null reply throws → the
          share helper catches → false → snackbar is assertable.
        - CatalogCubit.load() filtered by `prev.category` instead of the
          RESOLVED (seeded) category  a persisted seed category never
          shaped the shelf. Fix: resolve seed first, then filter.
        - Catlib addQty loses line notes; Undo-delete that restores notes
          must replay `setNote` per line, not rely on addQty.
        - Reading the grid scroll offset in tests: the CustomScrollView's
          OWN Scrollable is tree-order FIRST; chips rows inside its
          slivers add more Scrollables  never use `.last`/single-match
          `tester.state` there.
        - Edit-tool hazard (hit twice): consuming the NEXT test's
          testWidgets header when inserting before it  always re-read
          the seam after an insert-anchored edit.
      - CATALOG-UX round 9 lessons (2026-10-03):
        - `Clipboard.setData` is ALSO an unmocked channel in testWidgets
          FakeAsync  awaiting it before the follow-up UI (snackbar)
          stalls the same silent way as path_provider. App pattern: copy
          is fire-and-forget (`unawaited(Clipboard.setData(...))`) with
          the confirmation snackbar shown immediately.
        - Drift `createdAt` is epoch-ms INT (pdfDate precedent)  date
          filters must `DateTime.fromMillisecondsSinceEpoch(...)` before
          `.isBefore`, the compiler catches it but only after you write
          the wrong mental model twice.
        - Orthogonal chip rows (status + date window) must use DISTINCT
          copy  a second 'الكل' collides with historyAll in every
          find.text assertion (round-6 collision lesson, prevented).
        - B9 checklist for manual device QA (PM): haptic on card add,
          cart-row undo snackbar, PDF share fail path (airplane mode),
          detail scroll restore, wholesale badges (history + receipt),
          floor hints in cart rows, long-press copy → paste in WhatsApp.
        - CATALOG-UX round 10 lessons (2026-10-06):
        - A NEW SQL verdict token (B10-1 `invalid_customer`) MUST join BOTH
          regexes in push_outbox_batch  FINAL_ROW_ERROR (else the row is
          retryable) AND CONTRACT_ROW_ERROR/sanitizeRowError (else it
          collapses to `batch_failed`, which is retryable → a
          permanently-bad row retry-loops forever). The SQL verdict IS the
          batch path's contract; TS regexes are its only classifier.
        - Live-apply pattern for repo migrations (PM-approved window): run
          the SQL via MCP execute_sql THEN insert the row into
          `supabase_migrations.schema_migrations (version, name, statements=null)`
           else a future `supabase db push` re-runs OLDER definitions in
          order (…08's CREATE OR REPLACE would silently REGRESS the
          function and drop the new guards). Verify live state first:
          header comments lie (…08 said "NOT YET APPLIED" while
          schema_migrations showed it applied).
        - Multi-statement MCP execute_sql returns only the LAST statement's
          result set  verify each statement (columns, functiondef, proacl)
          in a SEPARATE call, or bundle the checks into one SELECT.
        - Rewind-upgrade tests (v4→v8 etc.) simulate the old device on a db
          created by CURRENT code  every migration that addColumn()s a
          column needs the test to DROP that column during the rewind, else
          the guarded add hits duplicate-column and the upgrade dies. When
          schema vN adds columns, update ALL rewind tests in the same task.
        - Adding footer fields to the quote page (two customer TextFields)
          pushed the send CTA below the fold at the default test surface —
          4 quote_page tests needed the G5 pattern
          (`ensureVisible(find.text('أرسل الطلب…'))` before the tap).
        - Pull-applier additive columns are ABSENT-SAFE: the update path
          maps `r.containsKey('col') ? Value(...) : const Value.absent()`
          so a pre-migration server page never wipes a local value; the
          fresh-insert path can map directly (nothing local to protect).
        - CSV export headers stay STABLE ENGLISH TOKENS (id,date,tier,…):
          a CSV is a machine format  localized headers break every
          spreadsheet/filter consumer. Test RFC-4180 escaping through the
          PUBLIC builder with a comma+quote cell; never mirror the private
          helper in the test (it drifted in review).
      - Round 11 lessons (2026-10-06, B11-6 update_quote):
        - `DioSyncTransport.finalRowError` (adawy_core) is a THIRD mirror of
          the server verdict regexes  it lags behind the TS copy. It was
          missing B10-1's `invalid_customer` AND shipped without the two
          new v16 tokens. Rule: ANY new FINAL SQL token updates THREE
          places in one task (FINAL_ROW_ERROR, CONTRACT_ROW_ERROR/
          sanitizeRowError, Dart finalRowError).
        - The legacy single-op `transport.push` failure message does NOT
          carry the SQL verdict  it surfaces a raw generic Dio message
          (the response body is ignored). Verdict assertions/UX must go
          through the REAL engine path: `pushBatch` → `BatchRowOutcome`
          (`error` = verdict string, `retryable` false for FINAL).
        - Server dispatcher pattern: `push_create_quote_batch` v2 reads
          `payload->>'type'` per row and routes `update_quote` to a NEW
          function (`push_update_quote`)  adding a write verb never
          touches the batch RPC's signature or the create function.
        - Race-safe editability: one conditional UPDATE with the guards
          in the WHERE clause (`status='sent' AND discount_code IS NULL
          AND company_id=…`)  rows_updated=0 collapses to ONE FINAL
          verdict (`quote_not_editable`); no SELECT-then-UPDATE TOCTOU.
        - update_quote is QUOTE-LEVEL ONLY (customer/delivery fields);
          lines/totals/coupon are frozen (money integrity)  line edits
          go through the existing reorder flow.
        - Batch 11 QA checklist (PM, manual device):
          - cart footer: type name/phone/address/slot → send → history row
            + receipt show the identity; empty fields show nothing extra.
          - history search: typing filters rows (id + customer name) after
            a ~250ms pause, not per keystroke.
          - name suggestion: a returning customer's name appears while
            typing; picking it fills the field.
          - receipt edit: a SYNCED 'sent' receipt shows the edit CTA; a
            queued/failed one shows none. Edit → save → 'قيد المزامنة'
            snackbar → badge returns to synced; new texts survive
            app restart (pull keeps them).
          - edit OFFLINE → airplane mode on → badge queued → reconnect →
            badge synced + texts correct in pack_app admin.
          - CSV export still opens correctly in Excel after the new
            delivery columns (headers unchanged).

      AUDIT 2026-10-04  lessons/conventions (append-only):
        - PAYLOAD CONTRACT RULE (audit 2026-10-04): any shop push-payload
          change updates THREE places in ONE commit  the TS contract
          comments in push_outbox_batch/index.ts (versioned), the Dart
          payload builder (quote_service.dart), the golden fixture test
          (push_payload_golden_test.dart)  with a contract-version bump.
          Same discipline as the verdict-token three-mirror rule (round 11).
        - HEADER-LIES, 2nd occurrence (2026-10-04): 20261006000000 shipped
          'NOT YET APPLIED' while live-applied for days  an audit reading
          headers alone mis-reported (audit 2026-10-04 #4:
          messages_company_idx reported missing while declared in
          20261005000000:37 and live). Rule: verify live state via
          schema_migrations/pg_indexes, never headers; migrations carry an
          APPLIED/PENDING tombstone updated at apply time.

## 6. Workflow

1. One tracked task at a time; skeleton before extraction, extraction before apps.
2. Read relevant files before editing; never guess APIs or versions.
3. After changes: `pub get` + `analyze`; zero errors before reporting done.
4. Answers short, factual, in the user's language (Egyptian Arabic); no praise fluff.
5. Commit only when explicitly asked. Never push without explicit PM approval
   in the current task. Remote exists; pushes are PM-gated, session-by-session.
6. Single-writer rule (TASK 19): live DB/DDL changes ONLY via repo migrations
   + PM-approved prompt  no out-of-band hotfixes (dashboard/SQL editor).
   Migrations touching a protected RPC (`supabase/functions/_sql/canonical/`)
   must pass `melos run check:sql`  part of DoD; CI runs it on every PR/push
   (analyze job).

## Deployment Posture  2026-09-30
- App will transition to **live with real PII** (PM decision).
- Task 5.7 (Supabase Auth in pack_app + RLS admin policy + PIN removal) is
  **DONE 2026-09-30**  the PIN era is over, admin access = user account + RLS.

## Security Decisions  2026-09-30 (recorded, not optional)
- Git-history residue (`Adawy#2026` in `push_live_test.dart:57` history):
  ACCEPT residue  CLOSED 2026-09-30: rotation (0.1) EXECUTED via public
  Auth API (password changed, global sign-out revoked ALL sessions, old
  password returns 400, new works). Private repo + dead credential makes
  filter-repo unnecessary.
- Live-test credential (SEC-07): as of 2026-09-30 the password NO LONGER
  lives in code  it arrives via `--dart-define=TEST_USER_PASSWORD`.
  The super_app demo login (`demo@adawygroup.com / Adawy#2026`) is a
  SEPARATE documented demo fixture (super_app AGENTS.md §6), not a live
  credential  do not "fix" it; replace it only when the demo gets real auth.
- `pack-admin-quotes` (2026-09-30): `?? '1971'` fallback DELETED, then the
  whole PIN era RETIRED under Task 5.7  function DELETED from the project,
  `ADMIN_PIN` secret UNSET, `supabase/functions/pack-admin-quotes/` removed
  from the repo, retired URL → 404. Admin reads `pack_quotes` via
  `pack_quotes_admin_select` RLS with the admin's own user JWT.
  Admin account `pack-admin@adawygroup.com` + (`pack`,`admin`) membership
  created 2026-09-30 (password handed to the operator out-of-band).
  LIVE proof, behavioral: admin JWT → 1 row, anon → 0, non-admin authed
  (supplies user) → 0; TEST row submitted through live `pack-quote`
  then deleted (table left clean).
- `supabase/config.toml` is the gateway source of truth (verify_jwt=true
  ×3). Migration `20260930120000_harden_push_policies.sql` APPLIED
  2026-09-30 via linked `db push` (history repaired first: 3 local olds =
  applied, 2 remote ghosts `20260929180826/20260929205422` = reverted —
  dashboard-applied, no local files). Full backup TAKEN 2026-09-30 via
  Docker (`supabase db dump --linked`, schema 22KB + data 32KB  live PII,
  kept OUTSIDE the repo in the session temp dir, never commit). The schema
  dump is ground-truth proof the migration is live: `push_create_quote`
  replaced, `quotes_id_company_uniq` + `quote_items_quote_company_fk`
  present, `quote_items_insert` policy present, old UPDATE policies ABSENT,
  `REVOKE ALL FROM PUBLIC` + `GRANT TO service_role` on the RPC. Post-apply proof, all behavioral, no PII:
  anon direct `rpc/push_create_quote` → 401, admin correct-PIN → 200,
  live push test green AFTER the migration (service_role path intact).
- Cloud rollout EXECUTED 2026-09-30 (capable token): `ADMIN_PIN` secret SET,
  `pack-admin-quotes` + `push_outbox_batch` + `pack-quote` DEPLOYED with
  the hardened code, probe-verified against LIVE (no PII pulled —
  status codes only): oversize body → 400 (new 16KB cap), correct PIN →
  200, wrong PIN → 401. `test@adawy.local` rotated + globally signed out.
  Live push test RE-RAN green with the rotated credential via dart-defines.
