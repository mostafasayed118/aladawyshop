// TIPS-2 RATING GATE  the pure pre-screen decision (NO IO, NO Flutter).
//
// The in-app ask happens ONLY on proven value: enough thank-you landings
// (the drained ONLINE submits  the coordinator is invoked at that one
// success point; queued/offline submits never reach the counter and never
// count), never opted out, and outside the re-ask cooldown. The OS caps
// the native prompt anyway (Play ~2/quarter, iOS 2/year)  that cap is
// exactly why the client-side pre-screen exists: the app decides first and
// only rides the native prompt when it is worth spending one.
//
// `now` arrives as an injected `DateTime Function()` clock seam  the
// coordinator owns the clock (tests pin it), so the decision itself stays
// deterministic: threshold boundary (2 vs 3), cooldown 13d/14d, neverAsk.

/// The persisted ask-state the decision reads: the never-ask flag plus the
/// cooldown anchor (the last time the user answered the pre-screen).
class RatingGateState {
  final bool neverAsk;
  final DateTime? lastAskedAt;

  const RatingGateState({this.neverAsk = false, this.lastAskedAt});
}

/// Decision of the pre-screen  [show] raises the in-app prompt card,
/// [silent] does nothing. A closed two-value set (exhaustively switchable).
enum RatingDecision { show, silent }

/// Re-ask cooldown between in-app prompts (answered yes OR later  both
/// anchor the cooldown; only never-ask silences it forever).
const Duration ratingAskCooldown = Duration(days: 14);

/// Proven-value threshold on thank-you landings (R-AUD-5: the wire counts
/// the drained ONLINE submit's thank-you landing  queued submits never
/// count; this is the incremented count the coordinator persists BEFORE
/// deciding).
const int ratingAskThreshold = 3;

/// PURE decision. Show iff `successCount >= 3` AND `!neverAsk` AND
/// (`lastAskedAt == null` OR `now() - lastAskedAt >= 14 days`).
RatingDecision decideRating({
  required int successCount,
  required RatingGateState state,
  required DateTime Function() now,
}) {
  if (successCount < ratingAskThreshold) return RatingDecision.silent;
  if (state.neverAsk) return RatingDecision.silent;
  final DateTime? last = state.lastAskedAt;
  if (last != null && now().difference(last) < ratingAskCooldown) {
    return RatingDecision.silent;
  }
  return RatingDecision.show;
}
