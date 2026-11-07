# adawy_notifications

Shared live-read admin notifications surface for the company apps.

## Responsibility

The dedup of the pack (`NOTIF 2B-2`) and print (`NOTIF 2B-3`) notification
centers, which shipped as byte-level clones (cubit 82L / state 42L / page
132L / bell 58L each, only string getters and the producer token differing):

| Export | Role |
|---|---|
| `AdminNotificationsCubit` | `load` / `refresh` / `markRead`; PESSIMISTIC receipt (RPC first, local flags after success); unauthorized → `signedOut`, never `failure` |
| `AdminNotificationsState` | `status` + `rows` (`List<AdawyNotification>`) + `signedOut`; `unreadCount` is DERIVED (`read_at == null`) |
| `AdminNotificationsSource` | the two-call transport contract the apps' repositories `implements` |
| `AdminNotificationsPage` | the day-grouped center (shared `AdawyNotificationsList`), app copy + producer token injected |
| `AdminNotificationsBell` | app-bar badge; renders nothing while signed out; rebuild-scoped |

## Why a package (governance §4.1)

It serves **two** apps (pack + print) — the extraction rule. Shop and group
keep their own centers: those are Drift-cached and realtime-backed, a
different architecture, not a copy.

It cannot live in `adawy_core` (UI/bloc-free by contract) or `adawy_ui`
(bloc-free by contract), so it is its own member. `flutter_bloc` and
`equatable` are its only third-party deps.

## App wiring (thin adapters, ~15 lines each)

```dart
// injection.dart
sl.registerLazySingleton<PackNotificationsCubit>(
  () => PackNotificationsCubit(repository: sl<PackNotificationsRepository>()),
);

// route
BlocProvider.value(
  value: sl<PackNotificationsCubit>(),
  child: const PackNotificationsPage(),
);
```

`PackNotificationsRepository implements AdminNotificationsSource`; the app
cubit subclass pins its own 401 type:

```dart
class PackNotificationsCubit extends AdminNotificationsCubit {
  PackNotificationsCubit({required PackNotificationsRepository repository})
    : super(repository: repository,
            isUnauthorized: (e) => e is PackAdminUnauthorized);
}
```

## Gates

`melos run test` → this package's suite (cubit lifecycle, signed-out
classification, cache-keeps-rows on failure, pessimistic mark-read, derived
unread count). No strings live here: every user-visible copy is injected by
the app (`context.str`), so `adawy_l10n` parity is untouched.

## Do NOT

- Do NOT add app-specific copy, routes or quote tokens here — inject them.
- Do NOT import an app's exception type: use `isUnauthorized`.
- Do NOT add a Drift cache: the live-read posture is a PM ruling.
