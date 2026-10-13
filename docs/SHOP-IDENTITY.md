# SHOP-IDENTITY  Website Identity Program (Flag-Gated)

Purpose: Define the website-identity rollout (source, flag contract, wave log, future-edit ledger, dark decision, label backlog) without re-specifying the handoff.

Audience: A senior Flutter engineer onboarding in week 1, and the PM auditing compliance.

## 1. Source handoff path (pointer only, do not rewrite)

1. Read the website handoff at `E:\adawy_work\aladawy-shop-flutter-handoff` (archive `E:\adawy_work\aladawy-shop-flutter-handoff.zip`); the Flutter theme port lives under its `flutter/lib/theme/` tree.
2. Read the port headers only: `apps/shop_app/lib/shared/theme/shop_identity_tokens.dart:1-2`, `apps/shop_app/lib/shared/theme/shop_identity_type.dart:1-2`, `apps/shop_app/lib/shared/theme/shop_identity_theme.dart:2`.
3. Treat the handoff as read-only input; this document records rollout state, never design values.

## 2. SHOP_IDENTITY flag contract (off = byte-identical)

1. Read the flag at its definition site:
   ```dart
   const bool shopIdentity = bool.fromEnvironment('SHOP_IDENTITY', defaultValue: false);
   ```
   (`apps/shop_app/lib/app.dart:23-26`).
2. Mirror it per-file with the same default (part files cannot import the app graph):
   ```dart
   const bool _shopIdentity = bool.fromEnvironment('SHOP_IDENTITY', defaultValue: false);
   ```
   (pattern in `apps/shop_app/lib/shared/routing/shop_shell.dart:14-17` and each adopted page/widget).
3. Flag OFF (default): stock path byte-identical (today's `AppTheme`, no `ShopSurface` builder, old branches untouched). Every identity commit is additive or conditionalized; deletions under an off-branch are relocations only.
4. Flag ON: `ShopTheme.build(isArabic: locale.languageCode == 'ar')` wrapped in `ShopSurface.paper` (`apps/shop_app/lib/app.dart:121-132`). Build or run with:
   ```powershell
   flutter run --dart-define=SHOP_IDENTITY=true
   flutter build apk --release --dart-define=SHOP_IDENTITY=true --obfuscate --split-debug-info=build/symbols-shop
   ```

## 3. Wave log (W1..F2 with commit SHAs from `git log --oneline`)

| Wave | Commits | Scope |
|---|---|---|
| W1 assets | `3271fc0` | Bundle website identity assets (fonts, icons, brand); theme still runtime Cairo |
| W2 rules | `a0c965d` | Unify pricing/money/quantity rules with website contract (purely additive in `shared/data/pricing.dart`) |
| W3 data | `6ba7005`, `b554064` | Website-parity seed+loader (10 retail-only nulls, options, mappings) + schema v15 `options_json` additive |
| W4A foundation | `15ebe1a` | Identity theme foundation (flag read + 3 new `Shop*` files; flag-off byte-identical) |
| W4B1 card | `48a4601`, `ebc05ee` | Identity product card + catalog grid behind flag; flag-ON forces light theme |
| W4B2 detail | `21c5a7d`, `cd9426c` | Identity product builder + totals/specs behind flag |
| W4B3 quote | `e05c157`, `4dd037e` | Identity quote lines + total/CTA behind flag |
| W4B4 search | `fb05e0d`, `b81f447` | Identity search header + filter controls behind flag |
| W4B5 history | `ac6fac4`, `d39aaff` | Identity quotes history + receipt behind flag |
| W4B6 account | `32e954f`, `a005d91` | Identity account area + app shell behind flag |
| F1 checkout | `1c3a927`, `64c023a`, `2c1fb43` | Checkout l10n/governorates + identity checkout page (wires Egyptian-mobile rule) + route |
| F2 thank-you/about | `46d06d2`, `e533d0f`, `2a23ca2` | Thank-you/about l10n + identity pages + routes |

Verify with `git log --oneline` in `E:\adawy_work\adawy_monorepo`; per-wave acceptance lives in `E:\adawy_work\docs\remediation-plan.md` (2026-10-08 SHOP-W1+W2 through SHOP-F2 close-outs). Current HEAD at authoring time: `2a23ca2`.

## 4. Known-future-edit ledger (Latin pins, flip prerequisites)

1. Digits verdict (recorded, binding): website mandates Latin digits ALWAYS; the flip routes through W2 `formatMoney`. Flag-ON Arabic-Indic pins are EXPECTED failures, not regressions.
2. Catalog pins awaiting the owner-approved flip wave: `catalog_page_test` Arabic-Indic price pins (`:193`, `:208`, `:581`, `:593`, `:594` class) plus hero/tint-adjacent digit asserts. Update them in the flip session only, with owner approval in the brief.
3. Quote/receipt flag-ON classes (same ledger): `quote_page` old-copy/tier/ghost asserts (3), coupon `GlassCard` ancestor (1), receipt Arabic-Indic/counts/geometry asserts, lifecycle badge copy, seam Indic prices. All quoted in the W4B3/W4B5 close-outs; no action while the default stays flag-off.
4. Flip prerequisites: owner-approved Latin updates to every pin above, full `melos run analyze` + `melos run test` + per-viewport sweep, then one PM-gated push window. Do not flip per-screen without the ledger edit in the same session.
5. Carried file-cap notes: `product_card.dart` 814L (extraction needs a new file outside prior ownership), `account_page.dart` 728L (inline growth precedent-cited). Neither blocks the default flag-off gates.

## 5. Dark-mode decision

Flag ON sets `darkTheme: null` (identity is light-only; the handoff specifies no dark identity surface, so OS dark mode keeps the light identity theme). Flag OFF keeps `AppTheme.dark()`. Decided in W4B1, implemented at `apps/shop_app/lib/app.dart:129`. Do not invent a dark identity palette without an owner-approved wave.

## 6. MISSING-LABELS and backlog pointer

Skipped labels stay page-local English/Arabic fallbacks until a l10n wave owns them (verified absent, not skipped work): save tooltip, in-quote chip, one-price sentence, TOTAL note, tier description, chips heading, spec labels, items-row value-only, prices-note + unit sub-line, account empty-state sentence, no-results-list UI, active-filter chips, From/To, Sold-by/Highlights groups, results count, Clear-all. Contact page correctly NOT built (no endpoint/numbers); WhatsApp rides `share_plus` with `url_launcher` recorded as a dep need; photos reuse bundled assets. Full per-wave lists live in `E:\adawy_work\docs\remediation-plan.md` (SHOP-W4B1 through SHOP-F2 close-outs); the next wave after F2 is F3 home-optional (owner call) or the flip wave.

## Source index

| Fact | Source |
|---|---|
| Handoff path + port headers | `E:\adawy_work\aladawy-shop-flutter-handoff`, `apps/shop_app/lib/shared/theme/shop_identity_tokens.dart:1-2`, `apps/shop_app/lib/shared/theme/shop_identity_type.dart:1-2` |
| Flag definition + theme/builder | `apps/shop_app/lib/app.dart:23-26,121-132` |
| Per-file mirror pattern | `apps/shop_app/lib/shared/routing/shop_shell.dart:14-17` |
| Wave SHAs | `git log --oneline` (`3271fc0..2a23ca2`) |
| Wave acceptance + disclosures | `E:\adawy_work\docs\remediation-plan.md` (2026-10-08 SHOP-W1+W2, W3, W3-RETRY, W4A, W4B1-W4B6, F1, F2) |
| Digits verdict + Latin routing | `E:\adawy_work\docs\remediation-plan.md` (W1+W2 conflict, W4B1/W4B2 rulings), `apps/shop_app/lib/shared/theme/shop_identity_type.dart:99-107` |
| Dark decision | `apps/shop_app/lib/app.dart:129`, `E:\adawy_work\docs\remediation-plan.md` (W4B1 close-out) |
| Mobile-regex wiring (F1) | `E:\adawy_work\docs\remediation-plan.md` (SHOP-F1 close-out) |

## Do NOT

- Do NOT flip any screen or the global flag without the owner-approved Latin pin updates in the same session.
- Do NOT rewrite the handoff values here; this file tracks rollout state only.
- Do NOT add a dark identity surface without an owner-approved wave.
- Do NOT treat flag-ON Arabic-Indic pins as regressions; they are the recorded verdict consequence.
