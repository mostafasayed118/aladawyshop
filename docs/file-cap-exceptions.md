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

| File | Lines (newline counts, 2026-11-03) | Library total (parent + parts) | Reason |
|---|---|---|---|
| `apps/shop_app/lib/features/quote/presentation/pages/quote_page.dart` | 850 | 1856 (4 part files) | irreducible `_QuotePageState`  build decomposition banned by zero-behavior; 4 part files currently extracted (re-derived from `part of` headers, 2026-11-03) |
| `apps/shop_app/lib/features/catalog/presentation/widgets/product_card.dart` | 809 | 809 | one cohesive catalog card contract (grid cell, image fallback, wholesale badge)  splitting scatters it |
| `apps/shop_app/lib/features/catalog/presentation/pages/home_page.dart` | 945 | 1291 (1 part) | home shelf slivers composition  a split scatters the catalog flow; +40 desktop two-pane hero (2026-11-06) |
| `apps/shop_app/lib/features/account/presentation/pages/account_page.dart` | 693 | 968 (1 part) | account surface (profile + settings + session/danger zone) in one screen |
| `packages/adawy_l10n/lib/app_strings_shop.dart` | 767 | 767 | append-only per-app extension (SHOP-R1, PM ownership contract); siblings: pack 388 / group 204 / print 204 |
| `apps/shop_app/lib/features/quote/presentation/pages/quotes_history_page.dart` | 618 | 1534 (2 parts) | irreducible `_QuotesHistoryPageState`; 2 part files extracted, build decomposition banned by zero-behavior |
| `apps/shop_app/lib/features/quote/presentation/pages/quote_receipt_page.dart` | 505 | 1204 (1 part) | over-cap after the 2026-11-03 format wave (was 501 at the cap; growth stays banned); 1 part file extracted |
| `apps/shop_app/lib/features/catalog/presentation/pages/product_detail_page.dart` | 534 | 1541 (2 parts) | E-4 per-line tier stamp wiring (2026-10-12); ResponsiveTwoPane shell (2026-11-06) |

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

Re-measured 2026-10-14 (IMP-4 hygiene wave, worktree base ee5f5f0, newline
counts via `[IO.File]::ReadAllLines().Count`  newline-terminated files,
equivalent to wc -l; parts of a library counted separately for the totals
column, exactly the guard's exclusions applied): EVERY row + the l10n
sibling figures in the table above refreshed to these measurements. Drift
since 2026-10-12 came from landed waves that never refreshed the rows
(quote_page 1117→1122, product_card 814→810, home_page 837→864,
account_page 621→612, quotes_history 604→601, receipt 469→488 (still under
cap), product_detail 500→517 (stays listed), strings siblings
344/168/166 → 387/204/207). Guard-parse contract kept: every row still
starts `| \`path\`` so `ci.yml` extracts it unchanged.

Re-measured 2026-10-14 (FIX-3 small-wins wave, worktree base 33c26d4,
newline counts via `[IO.File]::ReadAllLines().Count`): home_page 864→867,
quotes_history 601→612, receipt 488→497 (still under cap watch); all other
rows verified unchanged live (quote_page 1122, product_card 810,
account_page 612, app_strings_shop 795, product_detail 517; l10n siblings
387/204/207). Guard-parse contract kept: every row still starts
`| \`path\`` so `ci.yml` extracts it unchanged.

Re-measured 2026-10-14 (ORG-1 mechanical splits, worktree base cc1ec53,
newline counts via `.Count`): quote_page parent 1122→812 after the
identity-line family moved verbatim to quote_identity_line.dart (5th part,
319 lines, extension on `_QuotePageState`  zero behavior delta, shop suite
611 exact); library total 1838→1847. All other rows verified unchanged
live (product_card 810, home_page 867, account_page 688, app_strings_shop
773, quotes_history 612, product_detail 517; receipt watch 497). Guard-
parse contract kept: every row still starts `| \`path\`` so `ci.yml`
extracts it unchanged.

Re-measured 2026-10-16 (AUD6-3 hygiene pass, HEAD e4fb634, wc -l
replication): every row AND the library totals above refreshed. Library
totals recomputed from `part of` headers (parent + its parts): quote_page
1857 (4 part files), home_page 1219, account_page 957, quotes_history
1528, receipt 1202, product_detail 1526; l10n siblings pack 388 / group
204 / print 204. Drift since the 2026-10-14/15 rows: quote_page +5,
product_card +1, home_page +1 (home_widgets shrank via landed waves),
receipt +1 (KIT-P1 W9 ShopPriceText import, sanctioned wave - the SAFE-2
ban stands: next structural touch returns it to <=500 or seeks an
exception row), product_detail +2; pack +1, print -3. Guard-parse
contract kept: every row still carries its backticked path in the first
column so `ci.yml` extracts it unchanged.

Re-measured 2026-11-03 (repo-wide `dart format` wave, HEAD 418276e base,
newline counts via `[IO.File]::ReadAllLines().Count`): every row AND the
library totals above refreshed. Library totals recomputed from `part of`
headers: quote_page 1856, home_page 1251, account_page 963,
quotes_history 1534, receipt 1204, product_detail 1526. Formatter reflow
moved the parent counts (quote_page 852->850, product_card 811->809,
home_page 868->905, account_page 696->688, app_strings_shop 773->767,
quotes_history 612->618, receipt 501->505); `quote_receipt_page` is now
over the cap and stays listed/raised with the growth ban unchanged. No
new unlisted file crossed 500 (part files excluded by the guard).
Guard-parse contract kept: every row still carries its backticked path
in the first column so `ci.yml` extracts it unchanged.
