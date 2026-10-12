# File-cap exceptions  lib Dart files on the 500-line cap (AGENTS.md §4.8)

CI guard (`.github/workflows/ci.yml`): every `lib/*.dart` file  excluding
`*.g.dart`, `*.freezed.dart`, and `part of` files (they count toward their
parent library)  must stay at/below **500 lines** or appear in the table
below, else the build fails. The guard greps the `| ` path column of this
table; sub-cap rows are PM-directed watch-list context, not guard-required.

Line counts are **newline counts (`wc -l`)**  the same counter the CI guard
uses. Measured 2026-10-10 (GOVERNANCE, HEAD bf89ad6); the earlier 2026-10-09
figures (1007/791/718/695/653/498/401) came from a blank-line-skipping
counter and are superseded here. Re-measured 2026-10-12 (audit WAVE 4,
HEAD 563672e)  the parent column is what the guard enforces; the library
column (parent + its `part of` files) is PM-directed context showing the
true library size the guard does not sum.

| File | Lines (wc -l, 2026-10-12) | Library total (parent + parts) | Reason |
|---|---|---|---|
| `apps/shop_app/lib/features/quote/presentation/pages/quote_page.dart` | 1117 | 1833 (4 parts) | irreducible `_QuotePageState`  build decomposition banned by zero-behavior; 4 part files already extracted |
| `apps/shop_app/lib/features/catalog/presentation/widgets/product_card.dart` | 814 | 814 | one cohesive catalog card contract (grid cell, image fallback, wholesale badge)  splitting scatters it |
| `apps/shop_app/lib/features/catalog/presentation/pages/home_page.dart` | 837 | 1280 (1 part) | home shelf slivers composition  a split scatters the catalog flow |
| `apps/shop_app/lib/features/account/presentation/pages/account_page.dart` | 621 | 882 (1 part) | account surface (profile + settings + session/danger zone) in one screen |
| `packages/adawy_l10n/lib/app_strings_shop.dart` | 795 | 795 | append-only per-app extension (SHOP-R1, PM ownership contract); siblings: pack 344 / group 168 / print 166 |
| `apps/shop_app/lib/features/quote/presentation/pages/quotes_history_page.dart` | 604 | 1526 (2 parts) | irreducible `_QuotesHistoryPageState`; 2 part files extracted, build decomposition banned by zero-behavior |
| `apps/shop_app/lib/features/quote/presentation/pages/quote_receipt_page.dart` | 469 | 1176 (1 part) | under-cap watch: quote-family ledger entry (PM-directed); 1 part file extracted |
| `apps/shop_app/lib/features/catalog/presentation/pages/product_detail_page.dart` | 500 | 1500 (2 parts) | E-4 per-line tier stamp wiring (2026-10-12) |

A listed file may drop below the cap  remove its row only after
re-measuring. A new file crossing 500 without a row here = red CI build.

Re-measured 2026-10-11 (fix wave catalog-fix, wc -l): `product_card.dart`
814 → 818 (B-2 heart labels) and `home_page.dart` 760 → 827 (P-4 theme
cache + B-3 local column decision); the other rows keep the 2026-10-10
figures above.

Re-measured 2026-10-12 (audit WAVE 4, HEAD 563672e, wc -l): parent figures
in the table above are current; the pre-wave drift came from landed waves
that never refreshed the rows (E-4 mixed pills, tier stamp wiring, account
surface work, l10n grants). Guard-parse contract kept: every row still
starts `| \`path\`` so `ci.yml` extracts it unchanged.
