# adawy_ui

Shared presentation kit for the Adawy apps (theme, shell, surfaces,
responsive helpers). Serves all four apps, so it must stay app-agnostic.

## Exports (barrel: `lib/adawy_ui.dart`)

- `AppTheme` / identity themes, spacing/radius tokens.
- `GlassCard` (solid in light, blur-glass in dark only).
- `AdawyAppBar` (auto-back via `context.canPop()`), `AdawyAppShell`,
  `AdawyScaffold`, `SectionHeader`, `AdawyProductImage`, `AdawyMarquee`,
  `AdawyCountUpGrid`, `AdawyCoachMark`, `AdawyStatusView`.
- Responsive helpers: `AppBreakpoints`, `AdawyContentWidth`, `adawyGridDelegate`.
- `adawyPreview` (DevicePreview behind `--dart-define=DEVICE_PREVIEW=true`).

## Rules

- No app imports: this package must not depend on `adawy_core`, `dio`, or
  `drift` (see `docs/ARCHITECTURE.md` §1).
- No hardcoded `Colors.*` for surfaces/text; use the injected theme.
- Every user-visible string comes from the caller (`context.str`); widgets
  accept copy, they do not own l10n.
- `go_router` and `shared_preferences` are pinned house dependencies here
  (shell routing, coach-mark persistence)  do not add new ones casually.

## Tests

```powershell
cd packages/adawy_ui
flutter test
```
