# Domain-model refactor — plan (not a drive-by)

> Status: **PLANNED, deliberately not half-landed.** Audit 2026-11-06 ranked
> this #2 (Clean architecture 6/10). A partial adoption would leave the app in
> a hybrid state (some cubits on domain objects, some on Drift rows) which is
> strictly worse than today: two vocabularies, double mapping, and tests pinned
> to neither.

## The two defects (verified at source)

1. **Drift rows ARE the domain.**
   `apps/shop_app/lib/data/repositories/repository_contracts.dart:5`
   > "Row types stay the Drift row classes (`Product`/`Quote`/`QuoteItem`) —
   > decoupling them is a later phase."
   Consequence: `cart_cubit.dart:95` takes a Drift `Product`, so presentation
   depends on infrastructure, and a schema change ripples into the UI.
2. **Presentation owns service location.**
   `quote_page.dart:75-76`, `quotes_history_page.dart:125-131`,
   `quote_receipt_page.dart:94-99`, `checkout_form.dart:44-49`,
   `home_page.dart:84`, `catalog_most_ordered_row.dart:30`,
   `account_page.dart:82,296`, `sign_up_page.dart:66`,
   `forgot_password_page.dart:61`, `sync_banner.dart:56` — each resolves
   `sl<X>()` behind an optional constructor seam. The seam exists, but the
   fallback makes DI a runtime global instead of a composition-root decision.

## Target shape

```
lib/features/<feature>/domain/<model>.dart     pure Dart (no drift/dio/flutter)
lib/data/mappers/<model>_mapper.dart           row <-> domain, the ONLY place
                                               that imports both
lib/features/<feature>/presentation/...        imports domain only
lib/shared/routing/*.dart (composition root)   builds cubits with their deps
```

Bloc/cubit fields type to the **contract** (`ProductRepositoryContract`), not
the concrete repository (`catalog_cubit.dart:24` today).

## Waves (each: one commit, disjoint files, full gates)

| Wave | Content | Files (approx) | Risk |
|---|---|---|---|
| **D1** | `CatalogProduct` + `QuoteHeader`/`QuoteLine` domain models + mappers + mapper tests (pure, add-only, no call-site change) | +6 new, 0 edited | none |
| **D2** | `catalog` feature adopts `CatalogProduct` (cubit, page, cards, detail) — mapper at the repository boundary; frozen tests updated where they construct Drift rows | ~12 | **medium** — 60+ tests build `Product` rows |
| **D3** | `quote` feature adopts `QuoteHeader`/`QuoteLine` (cart, quote, receipt, history, CSV, PDF) | ~18 | **high** — money path; golden payload test must stay byte-identical |
| **D4** | Remove the `?? sl<X>()` fallbacks: router/harness passes every dependency; pages take required constructor params | ~10 pages + router + ~15 harnesses | **medium** — every page test that relied on the fallback |
| **D5** | Type cubit/service fields to `*Contract`; delete the concrete imports from presentation | ~6 | low |

Order matters: D1-D3 shrink the vocabulary, D4 then has one obvious DI shape
to wire, D5 is a rename.

## Gates per wave

- `melos run analyze` 8/8 (9/9 once `adawy_notifications` landed).
- `melos run test` against the ledger — **expected deltas only** from the
  wave's own new mapper tests; any other count change = a frozen test was
  rewritten, which must be disclosed per file.
- `push_payload_golden_test` must stay byte-identical through D3 (the payload
  is a server contract; the three-places rule in AGENTS.md §5).
- `melos run check:sql` untouched (no SQL in these waves).

## Do NOT

- Do NOT start D2 before D1's mappers are pinned by tests.
- Do NOT "fix" the `sl<>` fallbacks before the domain models land — the
  fallback is what keeps the current harnesses green, and removing it first
  turns a data refactor into a 30-file test rewrite.
- Do NOT mix a format pass into these waves.
