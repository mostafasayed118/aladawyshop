import 'package:adawy_core/adawy_core.dart';

/// ONBOARDING-S2c (2026-10-11): versioned seen-flag for the shop's
/// cold-entry onboarding — app-owned key over core's [SharedPrefsStore]
/// (the catalog stores' thin-adapter pattern; key/type identity is app
/// property, core never namespaces). `read()` fails closed (null on a
/// fresh install OR a plugin-less environment); the boot decision treats
/// null as version 0.
class SharedPrefsOnboardingVersionStore {
  const SharedPrefsOnboardingVersionStore();

  static const _key = 'shop_onboarding_version';
  static final _prefs = SharedPrefsStore.ofInt(_key);

  /// The stored seen-version, or null (never shown / no store).
  Future<int?> read() => _prefs.read();

  /// Persists [version] (skip OR last-slide CTA).
  Future<void> write(int version) => _prefs.write(version);
}

/// Bump to re-show the onboarding once per install: a stored version below
/// this arms the cold-entry gate once, then skip/CTA write this value.
const kOnboardingVersion = 1;
