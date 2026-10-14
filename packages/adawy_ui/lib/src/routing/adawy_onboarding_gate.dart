/// IMP-5b: the shared cold-entry onboarding gate (ONBOARDING-S2c parity).
///
/// All four apps evaluate the same BOOT decision before their router exists:
/// show /onboarding when the platform booted at the ROOT route (a deep link
/// bypasses and never marks the onboarding seen) AND the stored seen-version
/// is below the app's current version (null = 0, so fresh installs see it
/// once). Each app owns its seen-version key, its version VALUE and its
/// /onboarding page; the decision lives here once.
///
/// Shop's splash names the cold-entry half `splashForColdEntry` (its splash
/// host shares the symbol); it is the same predicate as [adawyColdEntry].
bool adawyColdEntry(String defaultRouteName) =>
    defaultRouteName.isEmpty || defaultRouteName == '/';

/// The composed boot decision: cold entry AND a stale seen-version.
///
/// [seenVersion] is the app store's `read()` result (null on a fresh install
/// or a plugin-less environment, both fail closed); null reads as 0.
/// [currentVersion] is the app-owned const (`kOnboardingVersion` per app;
/// bump it to re-show the onboarding once per install).
bool adawyOnboardingPending({
  required bool coldEntry,
  required int? seenVersion,
  required int currentVersion,
}) => coldEntry && (seenVersion ?? 0) < currentVersion;
