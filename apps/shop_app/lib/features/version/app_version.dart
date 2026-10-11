// TIPS-4 force-update: the LOCAL app version as a code constant — mirrors
// the pubspec `version: 1.0.0+1` (major.minor.patch only; the `+1` build
// number is not part of the server comparison).
//
// KNOWN TRADEOFF (disclosed in the TIPS-4 report): the constant is
// hand-maintained next to the pubspec version — the release ritual must
// bump BOTH. A `package_info_plus` grant can replace it later; NOT in this
// task (no new pub dependencies).
const String kShopAppVersion = '1.0.0';
