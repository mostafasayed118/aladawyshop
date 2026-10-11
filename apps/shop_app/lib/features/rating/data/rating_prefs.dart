import 'dart:async';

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
    } catch (_) {
      return 0;
    }
  }

  Future<void> writeSuccessCount(int count) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(kSuccessCountKey, count);
    } catch (_) {
      // Fail-closed: the next success re-reads the last persisted count.
    }
  }

  /// R-FIX-2: the ATOMIC bump the production call site passes the
  /// coordinator  the read-modify-write runs inside ONE serialized
  /// section, so two concurrent thank-you landings can never lose an
  /// increment (the legacy read+1+write across two awaits could). The
  /// section reuses the fail-closed reads/writes above: a plugin-less
  /// environment reads defaults and still returns the next count.
  ///
  /// The serialization is a WAITER-QUEUE mutex, not a `prev.then(...)`
  /// chain, on purpose: an already-completed future dispatches a late
  /// listener in the zone that CREATED the future, so a chained static
  /// lock starves any waiter registered from a different zone (proven:
  /// it hung forever inside widget-test FakeAsync). Here every waiter
  /// awaits only its OWN completer  registered before any completion,
  /// so the listener carries the waiter's zone  and the previous
  /// section's finally hands the lock to the next waiter.
  static final List<Completer<void>> _bumpQueue = <Completer<void>>[];
  static bool _bumpBusy = false;

  Future<int> bumpSuccessCount() {
    final Completer<void> turn = Completer<void>();
    _bumpQueue.add(turn);
    if (!_bumpBusy) {
      _bumpBusy = true;
      _grantNextBump();
    }
    return turn.future.then<int>((_) => _runBumpSection());
  }

  void _grantNextBump() {
    if (_bumpQueue.isEmpty) {
      _bumpBusy = false;
      return;
    }
    _bumpQueue.removeAt(0).complete();
  }

  Future<int> _runBumpSection() async {
    try {
      final int next = await readSuccessCount() + 1;
      await writeSuccessCount(next);
      return next;
    } finally {
      _grantNextBump();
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
    } catch (_) {
      return const RatingGateState();
    }
  }

  /// Cooldown anchor for the asked paths (rate-now AND later).
  Future<void> writeLastAskedAt(DateTime askedAt) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(kLastAskedMsKey, askedAt.millisecondsSinceEpoch);
    } catch (_) {
      // Fail-closed: an unrecorded ask re-asks on the next success.
    }
  }

  /// The permanent opt-out  silences every future ask.
  Future<void> writeNeverAsk() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(kNeverAskKey, true);
    } catch (_) {
      // Fail-closed: the opt-out is re-offered next time.
    }
  }
}
