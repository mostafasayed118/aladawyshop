# Adawy Monorepo  Responsive Standard

> APPROVED (2026-09-30)  this is the binding standard for every screen in
> every app in the workspace (pack_app fully migrated; shop_app starts with
> the catalog grid quick win). New screens MUST follow it; edits to existing
> screens must not regress it.

## 1. Breakpoints (logical px, width)

| Tier    | Range      | Notes                                                       |
|---------|-----------|-------------------------------------------------------------|
| mobile  | `< 600`   | phone portrait + small landscape; the default design        |
| tablet  | `600–1023`| portrait AND landscape (landscape 1080 is still tablet)     |
| desktop | `>= 1024` | includes ultra-wide  see the wide cap below                |
| wide    | `>= 1440` | NOT a new layout: a content-width cap only                  |

`wide` is deliberately NOT a fourth layout. The only thing it is allowed to
do is cap content width (`AdawyContentWidth`, default `maxWidth: 1440`) so
heroes, tables and forms never stretch across a 27" monitor.

## 2. The helpers (`package:adawy_ui`, `lib/src/responsive/`)

| Helper                  | Use for                                                        |
|-------------------------|----------------------------------------------------------------|
| `AppBreakpoints`        | the numbers above (`mobileBreak/tabletBreak/wideBreak`)        |
| `AppBreakpoints.windowOf(width)` | resolve `WindowSize` (mobile/tablet/desktop enum)     |
| `ResponsiveLayoutBuilder` | per-tier child swap; mobile-first fallback (tablet→mobile, desktop→tablet→mobile); or `builder:` receiving the `WindowSize` |
| `ResponsiveTwoPane`     | mobile = stacked Column, tablet+ = Row with int flexes         |
| `adawyGridColumns(width, …)` | resolve 2/3/4-style column counts from the LOCAL width    |
| `adawyGridDelegate(…)`  | a ready `SliverGridDelegate` (for `SliverGrid`/`GridView`)     |
| `AdawyGrid` / `AdawySliverGrid` | eager box grid / lazy sliver grid, columns stretch with local width (approved defaults 2/3/4) |
| `AdawyContentWidth`     | wide-tier cap: `Center + ConstrainedBox(maxWidth: 1440)`       |

### The ONE rule that prevents the classic bug

- **Structural decisions** (drawer vs sidebar, sheet vs side panel, list vs
  table) are **WINDOW decisions** → `AppBreakpoints.windowOf(MediaQuery.sizeOf(context).width)`.
- **Grids / flows / any local reflow** (how many columns fit *here*) are
  **LOCAL decisions** → `LayoutBuilder` (box) or `SliverLayoutBuilder`
  (sliver) + `adawyGridDelegate(constraints.maxWidth / crossAxisExtent, …)`.
  A grid inside a desktop sidebar lays out for the sidebar, not the window.

### Sizing in tests / verification

Logical-pixel viewports (widget tests, dpr 1): `375 / 430 / 810 / 1080 /
1440`. The approved gate is
`apps/pack_app/test/responsive_viewport_test.dart` (full tab + detail sweep
per viewport; any RenderFlex overflow fails automatically) plus the
structural asserts (sheet button on mobile vs live side panel on tablet+,
catalog grid 2/3/4 columns in shop's `catalog_page_test.dart`).

### Two hard-won lessons baked into the widgets

1. `SliverLayoutBuilder`, NOT `LayoutBuilder`, around a `SliverGrid`  a
   sliver must stay a sliver inside the viewport; `crossAxisExtent` is the
   local width.
2. Flutter 3.49's default widget-test surface is **800×600 logical**  that
   is the TABLET band. Screens with tablet layouts therefore get exercised
   by every plain home/sweep test; keep them overflow-proof (e.g. grid-card
   image blocks are `Flexible`, not fixed-aspect-only, so shorter cells
   squeeze the photo instead of overflowing the text  google_fonts is NOT
   bundled in tests, AHEM block glyphs are the worst case and the layout
   must survive them).

## 3. Per-screen migration map (pack_app DONE, shop_app partial)

| Screen            | mobile            | tablet                       | desktop / wide                                  |
|-------------------|-------------------|------------------------------|--------------------------------------------------|
| Home              | stacked hero      | hero band (content 3 : numbers 2), process 2-col grid | same, content capped at 1440 |
| Catalog           | search+chips inline, grid 2 | filters endDrawer + tune button, grid 3 | permanent sidebar 280px + grid 4 |
| Product detail    | image → chips → desc → specs → laminate, sticky CTA | `ResponsiveTwoPane` 5:7 (image | specs) | same, capped; sticky CTA kept on ALL tiers |
| Bag builder       | wizard + summary bottom-sheet button | wizard + LIVE spec side panel 320 | same, wizard column capped at 720 |
| About             | ISO certs grid 2  | ISO certs grid 3             | same, page capped at 1440                        |
| Admin quotes      | list + details bottom sheet | list (radio check) + details side panel 320 | quote TABLE + side panel 340 |
| shop catalog      | grid 2            | grid 3                       | grid 4 (SliverLayoutBuilder + adawyGridDelegate) |
| shop product detail | image → info → tiers → related, sticky bar | `ResponsiveTwoPane` 5:7 (image | purchase), sticky bar | same, capped at 1440 (2026-11-06) |
| shop home hero | full-bleed watermark + copy + marquee strip | same | editorial two-pane: copy 5 (640 reading measure) / brand mark 7, watermark OFF, marquee strip kept (2026-11-06) |
| shop cart / account / auth forms / passkeys / notifications / chat thread | single column, capped | same | same, capped at 1440 (2026-11-06) |
| group chat tab | single-column inbox; tap pushes the thread | inbox list 360 + live thread pane (radio-check highlight, no push) | same as tablet (2026-11-06) |

Shop's remaining screens (quote PDF flow, sync banner, splash) stay
single-column — they are document-shaped and gain nothing from multi-pane.
All four apps now carry an `AdawyContentWidth` cap on every full-screen
surface; the wide tier only ever caps width, never selects a layout.

### Gates per app (viewport sweep)

| App | Gate |
|---|---|
| `pack_app` | `test/responsive_viewport_test.dart` — 375/430/810/1080/1440/1680 + structural asserts |
| `print_app` | `test/responsive_viewport_test.dart` |
| `group_app` | `test/responsive_viewport_test.dart` — 375/430/810/1080/1440 + `chat_two_pane_test.dart` (select-vs-push, 2026-11-06) |
| `shop_app` | `test/quote_viewport_test.dart` — 375/390/430/810/1080/1440 + `home_responsive_test.dart` (hero two-pane, 2026-11-06) + `home_category_grid_columns_test.dart` |

## 4. Rules for new screens

1. Design mobile first, then declare the tablet/desktop variants with the
   helpers above  never `MediaQuery.of(context).size.width` inline ifs.
2. Every structural branch keyed on `WindowSize`; every column count keyed
   on local width.
3. Grid cells must be squeeze-proof: flexible imagery, ellipsized text —
   they WILL be rendered at 800×600 logical in tests.
4. New user-visible strings (e.g. `packFilters`, `packAdminCol*`) go in
   `AppStrings` AR+EN per HARD RULE 1.
5. Run the gates: `melos run analyze` = 0, `melos run test` green,
   `flutter build apk --release --split-per-abi` for pack_app releases.
