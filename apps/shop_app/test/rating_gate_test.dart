import 'package:flutter_test/flutter_test.dart';
import 'package:shop_app/features/rating/domain/rating_gate.dart';

/// TIPS-2  the pure rating pre-screen decision, exhaustively tested on the
/// injected clock (NO widgets, NO IO): threshold boundary 2 vs 3, the
/// 13d/14d cooldown boundary, and the never-ask opt-out.
void main() {
  final DateTime t = DateTime(2026, 10, 11, 12);

  RatingDecision decide({
    required int successCount,
    RatingGateState state = const RatingGateState(),
  }) => decideRating(successCount: successCount, state: state, now: () => t);

  test('below threshold: 2 successes stay silent', () {
    expect(decide(successCount: 2), RatingDecision.silent);
  });

  test('at threshold: the 3rd success with no ask history shows', () {
    expect(decide(successCount: 3), RatingDecision.show);
  });

  test('neverAsk is silent at any count, even past an expired cooldown', () {
    expect(
      decide(
        successCount: 10,
        state: RatingGateState(
          neverAsk: true,
          lastAskedAt: t.subtract(const Duration(days: 30)),
        ),
      ),
      RatingDecision.silent,
    );
  });

  test('13d after the last ask is still inside the cooldown  silent', () {
    final last = t.subtract(const Duration(days: 13));
    expect(
      decide(successCount: 3, state: RatingGateState(lastAskedAt: last)),
      RatingDecision.silent,
    );
  });

  test('14d after the last ask clears the cooldown  show', () {
    final last = t.subtract(const Duration(days: 14));
    expect(
      decide(successCount: 3, state: RatingGateState(lastAskedAt: last)),
      RatingDecision.show,
    );
  });
}
