# adawy_core

Shared core for Adawy apps: networking (`DioFactory` + interceptor chain,
`SupabaseConfig` fail-closed resolver, `SupabaseAuthClient`), tenant identity
(`CompanyConfig`), secure storage facade (`SecureStorageService`), Drift sync
outbox (`SyncEngine`), Either-based errors (dartz).

## `initCoreDI` — shared boot prologue (CORE-BOOTSTRAP B1)

The print/pack composition roots opened with an identical-verbatim prologue
(tenant identity + secure storage + Supabase config + the shared Dio).
`initCoreDI` is that prologue's single source of truth:

```dart
final core = await initCoreDI('print', supabaseOverride: supabaseOverride);
```

- `companyId` is the tenant slug (`CompanyConfig` validates: non-slug throws
  at startup — the binary IS the tenant).
- Backend config arrives ONLY via `--dart-define` (`SupabaseConfig.resolve()`
  — no defaults, fails closed at boot). Tests pass `supabaseOverride` — the
  seam is load-bearing, do not remove it.
- Returns a `CoreDI` (`company`, `secureStorage`, `supabase`, `dio` — the Dio
  carries the apikey/auth/company/retry chain, base URL
  `<url>/functions/v1`).

**Design choice — return value, not sl-registration:** adawy_core stays
get_it-free. The locator belongs to each app; the app registers the returned
set into its own `sl` in whatever style it already uses (singleton vs lazy).

## `PrefsStore<T>` — fail-closed key/value persistence (CORE-BOOTSTRAP B1)

The pattern the shop stores (category/tier/sort/recent-searches) each
hand-rolled: abstract port + SharedPreferences impl + fail-closed try/catch
(read → null, write → swallowed — session-only degradation, never a crash).
Core owns the PATTERN; callers own their KEYS:

```dart
final store = SharedPrefsStore.ofBool('adawy_catalog.wholesale');
final wholesale = await store.read();      // bool? — null = nothing saved
await store.write(true);                   // plugin failure -> silently skipped
```

Typed static constructors map to native SharedPreferences pairs:
`SharedPrefsStore.ofString / ofBool / ofInt / ofDouble / ofStringList`. No
per-company namespacing (single-tenant shells) and no core-side key registry —
the key string lives with the caller that owns the feature.
