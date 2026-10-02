# TASK DEPS-REFRESH — Full dependency refresh (2026-10-02)

Goal: newest resolvable everything. One tracked task, 6 commits, **NO PUSH** (PM window pending).
Foreign interleaved commit on master during the session: `3887e18` (supabase RLS revoke, parallel session) — not part of this task, untouched.

## Phase 0 — Baseline

```
Flutter 3.47.5 • channel stable
Framework • revision 6a19cca564 (2026-09-17)
Tools • Dart 3.13.4 • DevTools 2.60.0
```

Baseline `flutter pub outdated`: 23 packages had newer versions incompatible with constraints;
4 constrained below a resolvable version (the 4 majors); `jni_flutter 1.0.4 (retracted)` flagged.
Raw captures: `phase0_flutter_version.txt`, `phase0_pub_outdated_baseline.txt` (session temp).

**Known landmines — verified NOT regressed:**
- `workmanager`: **absent from lock** (banned forever — Windows Kotlin-cache crash).
- `excel`: **absent from lock** (xlsx stays archived — xml<7 vs pdf xml^7 unresolvable).
- SDK Flutter 3.47.5 / Dart 3.13.4; `adawy_auth` member constraint `flutter: ">=3.44.0"` untouched.
- §4.2 proven pins (go_router 18.0.2, pdf 3.13.1, printing 5.15.1) untouched — all are still pub-latest.

## Phase 1 — minors/patch (commit `441a4ad`)

`flutter pub upgrade` — 14 deps moved (3 of them transitive MAJORS that were constraint-unblocked):

| Package | old → new | Note |
|---|---|---|
| device_info_plus | 13.2.0 → 13.3.0 | direct (adawy_core, caret) |
| share_plus | 13.3.0 → 13.3.1 | direct |
| analyzer | 13.3.0 → **14.4.0** | transitive major |
| _fe_analyzer_shared | 103.0.0 → 108.0.0 | analyzer chain |
| source_gen | 4.2.4 → 4.3.0 | analyzer chain |
| dart_style | 3.1.9 → 3.1.13 | analyzer chain |
| package_config | 2.2.0 → **3.0.0** | transitive major |
| code_assets | 1.2.1 → **2.1.0** | transitive major |
| cupertino_ui | 1.0.2 → 1.1.1 | |
| native_toolchain_c | 0.19.2 → 0.19.5 | |
| objective_c | 9.5.0 → 9.6.2 | |
| petitparser | 7.0.2 → 7.1.0 | |
| clock | 1.1.2 → 1.1.3 | |
| stack_trace | 1.12.1 → 1.12.2 | |

Gates: `melos run analyze` 0 issues ×5 packages; `melos run test` SUCCESS (all suites).

## Phase 2 — majors, one at a time

| Package | old → new | Commit | Fallout |
|---|---|---|---|
| pinput | 6.0.2 → **7.0.0** | `8871937` | ZERO — analyze 0 + auth 24/24 + full gates; no API migration needed |
| melos | 7.8.2 → **8.9.0** | `d6d843c` | NONE — scripts (analyze/test/codegen) verified unchanged on 8; global activation bump-locked to 8.9.0 (§4.2 rule). Side effect: melos 8.9.0's own `platform` constraint excludes 3.2.0 → lock holds platform 3.1.6 (documented in §4.2) |
| pin comments | — | `6d6f0cf` | AGENTS.md §4.2 + §5 (melos 8.9.0), adawy_auth yaml (pinput bump note) |

**Already pub-latest — zero action needed** (absent from `pub outdated` entirely):
go_router 18.0.2, pdf 3.13.1, printing 5.15.1, dio 5.11.1, drift/drift_dev 2.35.1, build_runner 2.16.1,
flutter_bloc 9.1.1, equatable 3.0.0, flutter_animate 4.5.2, google_fonts 9.0.0, device_preview 3.0.0,
local_auth 3.0.2, dartz 0.10.1, get_it, path_provider, sqlite3 3.7.0, flutter_secure_storage.

**KEEP list (SDK/upstream-blocked, each with proof):**

| Package | held at | Latest | Reason (holder) |
|---|---|---|---|
| qr | 3.0.2 | 4.0.0 | SOLVER-PROVEN: `pdf >=3.8.3 → barcode ^2.2.3 → qr ^3.0.0; version solving failed` (exit 65, attempt `pub add qr:^4.0.0` in shop_app, nothing written). pdf 3.13.1 is §4.2 proven pin AND pub-latest → unblocks only when upstream pdf majors |
| xml | 7.0.1 | 7.1.0 | held by pdf 3.13.1 + vector_graphics_compiler 1.3.0 (both latest) |
| cross_file | 0.3.5+5 | 0.4.0 | held by share_plus 13.3.1 + share_plus_platform_interface 7.2.0 (both latest) |
| platform | 3.1.6 | 3.2.0 | melos 8.9.0's constraint excludes 3.2.0 (tooling chain) |
| material_color_utilities | 0.13.0 | 0.13.1 | pinned by the Flutter SDK itself — needs SDK upgrade (separate PM decision) |
| test_api | 0.7.12 | 0.7.14 | pinned by the Flutter SDK itself — needs SDK upgrade |

## Phase 3 — retracted eviction (commit `e11ed66`)

- Parent identified: **path_provider_android 2.3.1** (pub-latest) depends on jni_flutter and demands
  `>=1.0.4`; 1.0.4 is RETRACTED, 1.0.3 is the newest good release → the solver alone cannot leave 1.0.4
  (`flutter pub upgrade jni_flutter` = "No dependencies changed").
- Fix: root `dependency_overrides: jni_flutter: 1.0.3` with removal condition in the comment.
- **Proof:** lock entry = `jni_flutter … version: "1.0.3"` (`direct overridden`); grep `1.0.4` over the
  final lock → single survivor `pdf_widget_wrapper 1.0.4` (healthy, unrelated package); the
  `jni_flutter` retraction row is GONE from `pub outdated`.

## Addendum (commit `7734ffa`)

melos 8.9.0 unblocked its own tooling chain: `cli_util 0.5.2 → 0.6.0`, `pub_updater 0.5.0 → 0.6.0`.

## DoD verification

1. **Final `flutter pub outdated`:** direct deps all up-to-date; dev deps all up-to-date;
   **ZERO upgradable within constraints** — every remaining row is constraint-held (Upgradable == Current),
   all listed in the KEEP table above with reasons.
2. **Analyze:** `melos run analyze` — "No issues found!" ×7 packages (adawy_core, adawy_l10n, adawy_auth,
   adawy_ui, group_app, pack_app, shop_app), re-run green after every phase.
3. **Tests:** `melos run test` SUCCESS after every phase — final per-suite:
   adawy_core 55, adawy_auth 24, adawy_ui 25, group_app 166, pack_app 150, shop_app 128 (total 548).
4. **Codegen byte-identity:** `melos run codegen` after the analyzer-14 chain — 104 outputs rewritten,
   **zero .g.dart diff** (byte-identical). jni_flutter override cannot affect codegen (Android plugin transitive).
5. **Landmines:** workmanager absent, excel absent, member `flutter: ">=3.44.0"` intact, §4.2 pins intact.
6. **NO PUSH** — 6 task commits ahead of origin/master, PM review + push window pending:
   `441a4ad` → `8871937` → `d6d843c` → `6d6f0cf` → `e11ed66` → `7734ffa`.

## Follow-ups (not this task)

- `dependency_overrides: jni_flutter` — remove when path_provider_android drops/loosens the constraint.
- qr 4 / xml 7.1 / cross_file 0.4 — revisit when pdf / share_plus ship constraint-loosening releases.
- material_color_utilities / test_api — ride the next SDK upgrade (PM decision).
- platform 3.2.0 — rides the next melos release that loosens its constraint.
