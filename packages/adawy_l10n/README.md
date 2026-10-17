# adawy_l10n

Localization for every Adawy app: `AppStrings` (AR/EN) plus the
`context.str` extension. No third-party dependencies.

## Usage

```dart
import 'package:adawy_l10n/l10n_x.dart';

Text(context.str.homeTitle)
```

## Structure

- `lib/adawy_l10n.dart`  `AppStrings`, locale model, `context.str`.
- `lib/l10n_x.dart`  the `context.str` extension + re-exports.
- `lib/app_strings_shop.dart`  shop strings (split out for the 500-line cap;
  re-exported by `AppStrings`).
- `lib/app_strings_group.dart` / `pack` / `print` siblings follow the same
  pattern.

## Rules

- Every user-visible string is a getter on `AppStrings` with BOTH Arabic and
  English implementations.
- Never hardcode user-visible text in apps (HARD RULE 1, `AGENTS.md` §3).
- The parity test pins the key set and the AR/EN switch coverage; adding a
  string means updating both sides and the pinned counts in one change.

## Tests

```powershell
cd packages/adawy_l10n
flutter test
```
