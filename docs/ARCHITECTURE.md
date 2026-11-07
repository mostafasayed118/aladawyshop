# ARCHITECTURE  Adawy Flutter Monorepo Workspace Map

Purpose: Define the workspace layout, app anatomy, DI/routing/shell conventions, and governance pointers in one page.

Audience: A senior Flutter engineer onboarding in week 1, and the PM auditing compliance.

## 1. Workspace map (packages x apps)

1. Inspect the workspace roots:
   - `pubspec.yaml` declares `workspace: packages/* + apps/*` and `melos.scripts` (`analyze`, `test`, `format`, `codegen`, `check:sql`).
   - `packages/`: `adawy_core`, `adawy_ui`, `adawy_auth`, `adawy_l10n`, `adawy_notifications` (each `version: 0.1.0`; `adawy_notifications` is the 2026-11-06 dedup of the pack/print admin notifications clone and the only member that owns `flutter_bloc`).
   - `apps/`: `shop_app` (`version: 1.0.0+1`, `company_id='supplies'`), `pack_app` / `group_app` / `print_app` (each `version: 0.1.0+1`; `pack` / `group` / `print`).
2. Confirm dependency arrows point inward only:
   - Apps depend on packages (`adawy_core`, `adawy_ui`, `adawy_auth`, `adawy_l10n` as listed in each app pubspec). Packages never depend on apps.
   - `adawy_auth` depends on `adawy_core + adawy_l10n + adawy_ui`. `adawy_ui` depends on `adawy_l10n`. `adawy_core` and `adawy_l10n` depend on no workspace member.
3. Run the structural gates from `E:\adawy_work\adawy_monorepo`:
   ```powershell
   flutter analyze --no-pub
   melos run analyze
   melos run test
   ```

## 2. App anatomy (shop_app reference)

1. Read the composition root first: `apps/shop_app/lib/main.dart` (window setup, `await initDI()`, `runApp(adawyPreview(app: const ShopApp()))`).
2. Read `apps/shop_app/lib/app.dart` (providers: `AuthCubit..restore()`, `NotificationsCubit..load()`, `LocaleCubit..seed()`; `MaterialApp.router` with `shopIdentity` conditional theme).
3. Read `apps/shop_app/lib/injection.dart` (`CompanyConfig('supplies')`, `SupabaseConfig` resolve, `Dio` via `DioFactory.create`, `AppDatabase` + `SyncSchemaDb` dual registration, feature cubits/repositories).
4. Map feature-first layout under `apps/shop_app/lib/`: `main.dart`, `app.dart`, `injection.dart`, `shared/` (config, routing, theme, locale, auth, data), `data/` (database, repositories), `features/` (`catalog`, `quote`, `sync`, `account`, `notifications`). Shop sanctions app-level `data/` for shared repositories/DAOs; `group_app` / `pack_app` / `print_app` keep `data/` inside each feature. Follow the app you are editing.

## 3. DI + routing + shell conventions

1. DI is GetIt-only: `injection.dart:initDI()` owns every registration (the sole composition root). Page-level `BlocProvider.create` may resolve a REGISTERED cubit from the locator (`GetIt.instance<X>()..load()`, house pattern in group/pack/print); tests inject `dbOverride` / `supabaseOverride`; never touch `path_provider` under `flutter test`.
2. Routing is `go_router 18.0.2` exact. Router is a factory (`buildShopRouter`, `buildPackRouter`), never a global. Detail/secondary screens use `context.push`; tab switches use `context.go`. Unknown routes land on the localized error page.
3. Shell is `StatefulShellRoute.indexedStack` over a bottom nav (`ShopShell`, pack `_PackShell` precedent). Shared cubits (`CatalogCubit`, `CartCubit`) are provided above the shell so every branch shares one instance. All screens use `AdawyAppBar` (auto-back via `context.canPop()`).
4. Every user-visible string goes through `context.str` (`adawy_l10n` `AppStrings`, AR/EN). No hardcoded surfaces/text colors; use `Theme.of(context).colorScheme`. `GlassCard` is solid in light, blur-glass in dark only.
5. Error contract follows the layer, not one global style: `adawy_core` / `adawy_auth` fallible seams use `Either`; app feature repositories throw typed failures (`QuoteFailure`, `*Failure`) caught at presentation; pack/group gateways/usecases use `Either`. Do not introduce the other style inside the same package. Core/auth errors use `*Exception`; app feature errors use `*Failure`.

## 4. Sync/outbox + multitenancy (10 lines each, pointers only)

Sync (source of truth: `docs/sync-design.md`):
Drift is the local source; Supabase is sync-only; foreground-only, no workmanager. Each local write enqueues one `pending` outbox row with a stable `idempotency_key`. Push selects oldest `pending` only (`failed` waits for manual retry). Pull pages on the composite `(updated_at, id)` cursor with `since`-window, offset always 0. Crash recovery resets `syncing` to `pending`. `last_pull_at` lives in Drift `sync_meta`, never `shared_preferences`. Full rules in `docs/sync-design.md`; engine behavior in `packages/adawy_core/lib/src/sync/sync_engine.dart`, wire contract in `sync_transport.dart`.

Multitenancy (source of truth: `docs/multitenancy.md`):
Every business table carries `company_id TEXT NOT NULL` plus an index; the binary IS the tenant (`CompanyConfig`). The app sends `X-Company-ID`; the server ignores payload `company_id` and enforces `user_companies` RLS as the final gate. Read/write RLS policies are split per table. `service_role` never ships in the app. Full templates in `docs/multitenancy.md`; tenant wiring in `apps/shop_app/lib/injection.dart`.

## 5. Governance digest (AGENTS.md section 4)

1. A `packages/` member must serve >= 2 apps; otherwise it stays app-local.
2. Proven-incompatible packages are pinned exact without `^`: `go_router 18.0.2`, `pdf 3.13.1`, `printing 5.15.1`; tooling `melos 8.9.0` activated globally at the workspace version.
3. `dartz` stays in `adawy_core`; never mix `fpdart` in one repo. `equatable` is `3.0.0` (exact in shop/pack/print; `^3.0.0` in group/auth).
4. Design sources of truth: sync = `docs/sync-design.md`; multitenancy = `docs/multitenancy.md`; responsive = `docs/RESPONSIVE_STANDARD.md`.
5. Lib Dart files target <= 500 lines; documented exceptions live in `docs/file-cap-exceptions.md` (re-measured 2026-11-03: `quote_page.dart` 850, `home_page.dart` 905, `product_card.dart` 809, `account_page.dart` 688, `quotes_history_page.dart` 618; library totals larger, see the doc). Cubit State classes (+ status/sort/tab enums) live in sibling `<name>_state.dart` re-exported from the cubit file.
6. Live DB/DDL changes only via repo migrations + PM-approved prompt; migrations touching `supabase/functions/_sql/canonical/` must pass `melos run check:sql`.

## Source index

| Fact | Source |
|---|---|
| Workspace members + melos scripts | `pubspec.yaml` (`workspace:`, `melos:`) |
| Melos exact + global activation | `pubspec.yaml` (`dev_dependencies:`), `AGENTS.md` §4.2, `.github/workflows/ci.yml` (Activate melos step) |
| SDK constraint + Flutter floor | root `pubspec.yaml` (`environment:`), `apps/shop_app/pubspec.yaml` |
| Package versions 0.1.0 | each `packages/*/pubspec.yaml` |
| App versions + tenants | each `apps/*/pubspec.yaml` |
| Exact pins go_router/dio/pdf/printing | app `pubspec.yaml` files |
| Composition root + tenant | `apps/shop_app/lib/injection.dart`, `main.dart` |
| Identity flag + providers | `apps/shop_app/lib/shared/shop_identity.dart`, `app.dart` |
| Shell + router factory | `apps/shop_app/lib/shared/routing/shop_shell.dart`, `router.dart` |
| Sync design | `docs/sync-design.md`, `packages/adawy_core/lib/src/sync/sync_engine.dart` |
| Multitenancy | `docs/multitenancy.md` |
| Responsive standard | `docs/RESPONSIVE_STANDARD.md` |
| Governance + file cap + cubit placement | `AGENTS.md` §4.8-4.9 |
| CI gates | `.github/workflows/ci.yml` (step names: analyze / check:sql / test) |

## Do NOT

- Do NOT add a package that serves only one app; keep it app-local.
- Do NOT re-add `workmanager`, `sqlite3_flutter_libs`, or `fpdart`.
- Do NOT navigate detail screens with `go`; use `push`. Do NOT hardcode strings or surface colors.
- Do NOT change sync cursor, outbox terminal-`failed`, or RLS posture without a PM-approved migration task.
