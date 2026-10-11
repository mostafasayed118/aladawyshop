import 'package:shared_preferences/shared_preferences.dart';

import 'package:shop_app/features/rating/domain/rating_gate.dart';

/// TIPS-2: the rating pre-screen's persisted state  three app-owned keys
/// over SharedPreferences (house shop-prefs pattern: thin const store,
/// fail-closed try/catch so a plugin-less environment reads defaults; a
/// lost count only delays the ask, it can never corrupt one).
///
/// Key/type identity is a cross-release contract (shop_prefs_identity
/// precedent): keys are pinned verbatim + the native SharedPreferences type
/// is pinned by the store tests  a type change silently orphans the value.
///
/// The coordinator consumes these reads/writes as INJECTABLE FUNCTION SEAMS
/// (house pattern: functions, not the storage object  QuoteService.resolveUid
/// precedent), so tests fake the seams with zero platform channels; the
/// store's own tests ride `SharedPreferences.setMockInitialValues`.
class RatingPrefs {
  const RatingPrefs();

  static const String kSuccessCountKey = 'rating.success_count';
  static const String kNeverAskKey = 'rating.never_ask';
  static const String kLastAskedMsKey = 'rating.last_asked_ms';

  /// Successful-submit counter (0 on a fresh install / plugin-less env).
  Future<int> readSuccessCount() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getInt(kSuccessCountKey) ?? 0;
    } on Exception {
      return 0;
    }
  }

  Future<void> writeSuccessCount(int count) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(kSuccessCountKey, count);
    } on Exception {
      // Fail-closed: the next success re-reads the last persisted count.
    }
  }

  /// neverAsk flag + cooldown anchor in one read (defaults = askable).
  Future<RatingGateState> readGateState() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final int? ms = prefs.getInt(kLastAskedMsKey);
      return RatingGateState(
        neverAsk: prefs.getBool(kNeverAskKey) ?? false,
        // House rule: epoch-ms ints; reconstructed on read.
        lastAskedAt: ms == null
            ? null
            : DateTime.fromMillisecondsSinceEpoch(ms),
      );
    } on Exception {
      return const RatingGateState();
    }
  }

  /// Cooldown anchor for the asked paths (rate-now AND later).
  Future<void> writeLastAskedAt(DateTime askedAt) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(kLastAskedMsKey, askedAt.millisecondsSinceEpoch);
    } on Exception {
      // Fail-closed: an unrecorded ask re-asks on the next success.
    }
  }

  /// The permanent opt-out  silences every future ask.
  Future<void> writeNeverAsk() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(kNeverAskKey, true);
    } on Exception {
      // Fail-closed: the opt-out is re-offered next time.
    }
  }
}
