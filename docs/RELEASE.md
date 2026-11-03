# RELEASE  Versioning, APK Matrix, PM-Gated Push Window, Hotfix Ban

Purpose: Version, build, and ship releases through the PM-gated push window with proof, and no hotfixes.

Audience: A senior Flutter engineer onboarding in week 1, and the PM auditing compliance.

## 1. Versioning (per-app versions)

1. Read the version from each member pubspec before cutting a build:
   - `shop_app`: `1.0.0+1` (first production line; prior demo-era apps carried `0.1.0+1`).
   - `pack_app`, `group_app`, `print_app`: `0.1.0+1`.
   - `adawy_core`, `adawy_ui`, `adawy_auth`, `adawy_l10n`: `0.1.0`.
2. Bump the app version only in its own pubspec in the release task; never bump packages to cut an app release.
3. Keep exact pins unchanged at release (`go_router 18.0.2`, `pdf 3.13.1`, `printing 5.15.1`, `melos 8.9.0`) unless the release task explicitly owns a re-pin.

## 2. Release APK matrix (universal vs split-per-abi)

1. Build the universal bundle for smoke:
   ```powershell
   flutter build apk --release --obfuscate --split-debug-info=build/symbols-<app>
   ```
2. Build the shippable per-ABI set:
   ```powershell
   flutter build apk --release --split-per-abi --obfuscate --split-debug-info=build/symbols-<app>
   ```
3. Reference sizes (pack_app phase-6 gate, `AGENTS.md`): universal 53 MB; split-per-ABI 16.2 / 18.6 / 20 MB. Split is the deliverable (universal carries 3 engine copies).
4. Rebuild with the required dart-defines for the shippable artifact. Precedent: the animation build lacked `--dart-define=PACK_USE_REMOTE_API=true` and would have shipped the mock quote repo; the deliverable was rebuilt with the flag (split arm64 18.6 MB, verified by timestamp). Identity builds needing the new theme require `--dart-define=SHOP_IDENTITY=true`; default builds stay flag-off.
5. Delete seed/demo rows that must not ship (precedent: `PK-2026-SEED1` deleted so the admin list starts clean).
6. Obfuscation + symbols (standard on every release build above: `--obfuscate` raises the reverse-engineering cost of the shipped binary; it is not a substitute for backend secrets discipline). `--split-debug-info=build/symbols-<app>` (inside the gitignored `build/` tree, `<app>` = `shop`/`pack`/`group`/`print`) keeps the de-obfuscation symbols out of the APK; the `sentry_dart_plugin` auto-uploads them on release builds via the `SENTRY_AUTH_TOKEN` env var (never in git). WITHOUT the token env set, crash reports arrive obfuscated — a release cut without the token must be labeled symbol-blind. Proof/release builds must never define `SHOP_DEMO_*` (see `README.md:43-48`; not duplicated here).

## 3. PM-gated push window (pre-flight, gates, push, proof, CI list)

1. Pre-flight verbatim from `E:\adawy_work\adawy_monorepo`; compare literally, abort on any mismatch:
   ```powershell
   git rev-parse HEAD
   git status --porcelain
   git log --oneline -10
   ```
2. Run fresh gates in-window (order matters):
   ```powershell
   melos run analyze
   melos run test
   melos run check:sql
   ```
   Required: analyze zero issues; test ledger exact (`docs/TESTING.md` section 2); `check:sql` exit 0 for protected-RPC migrations.
3. Push only on an explicit owner GO in the current task (standing order). Push the approved range only; never push without the go-ahead.
4. Prove the push immediately:
   ```powershell
   git ls-remote origin master
   git status --porcelain
   ```
   Required: `ls-remote` SHA equals local `HEAD`; status empty; unpushed count empty.
5. List CI runs for the pushed SHA in GitHub Actions (workflow `.github/workflows/ci.yml`); never watch unasked. Reference precedent: BIG PUSH window (`E:\adawy_work\docs\remediation-plan.md`, 2026-10-08) with 10 commits, gates `No issues found x8`, ledger 1223, `ls-remote a005d91 == HEAD`.

## 4. Hotfix ban (migrations + prompts only)

1. Live DB/DDL changes land ONLY via repo migrations plus a PM-approved prompt; dashboard/SQL-editor hotfixes are banned (single-writer rule).
2. Server-first deploy order holds: functions keep request shapes so old clients keep working across the deploy.
3. Live-apply pattern for repo migrations: run the SQL via the approved live window, then insert the row into `supabase_migrations.schema_migrations (version, name, statements=null)`; verify live state via `schema_migrations`/`pg_indexes`, never file header comments.
4. Migrations touching a protected RPC under `supabase/functions/_sql/canonical/` must pass `melos run check:sql` as part of Definition of Done.
5. Commit only when explicitly asked, with an explicit pathspec; never `git add -A`, never stash/reset to force a window.

## 5. Passkey config guard (after ANY `supabase config push`)

CLI 2.109.1 silently ignores `[auth.passkey]` / `[auth.webauthn]` on `config push` and has reported `auth=updated` while live answered `passkey_disabled` (`supabase/config.toml` apply tombstone, 2026-10-07), so a push can reset passkeys.

1. After ANY `supabase config push`, before the build is called shippable:
   ```powershell
   powershell -NoProfile -File scripts/probe_passkey_config.ps1
   ```
2. Required: exit `0` (HTTP 2xx and no `passkey_disabled`). The probe needs the anon key only (`SUPABASE_ANON_KEY` or `-AnonKey`); never feed it `service_role`.
3. A `passkey_disabled` answer means re-PATCH the auth config (`/v1/projects/{ref}/config/auth`: enablement + `rp_id` + both `rp_origins`) before shipping, and note the re-PATCH in the release close-out.

## Source index

| Fact | Source |
|---|---|
| App/package versions | `apps/shop_app/pubspec.yaml:6`, `apps/pack_app/pubspec.yaml:4`, `apps/group_app/pubspec.yaml:4`, `apps/print_app/pubspec.yaml:4`, `packages/adawy_core/pubspec.yaml:4` |
| APK matrix + split deliverable | `AGENTS.md:131-135` |
| PACK_USE_REMOTE_API rebuild incident | `AGENTS.md:140-145` |
| Push-window precedent + ledger | `E:\adawy_work\docs\remediation-plan.md` (2026-10-08 BIG PUSH close-out) |
| CI gates | `.github/workflows/ci.yml:1-3,43-53` |
| Single-writer + check:sql DoD | `AGENTS.md:581-584`, `pubspec.yaml:34-36`, `scripts/check_function_drift.ps1:1-13` |
| Live-apply + header-lies rule | `AGENTS.md:493-501,565-571` |
| Commit/push discipline | `AGENTS.md:579-580` |
| Passkey probe guard | `supabase/config.toml:61-76`, `scripts/probe_passkey_config.ps1` |

## Do NOT

- Do NOT push without an explicit owner GO in the current task.
- Do NOT hotfix live DB from the dashboard or SQL editor.
- Do NOT trust migration header comments for applied state; verify live.
- Do NOT ship a release APK built without its required dart-defines.
- Do NOT use `git add -A`, watch CI unasked, or commit without an explicit pathspec.
- Do NOT ship after a `supabase config push` without a green `scripts/probe_passkey_config.ps1` (exit 0); see §5.
