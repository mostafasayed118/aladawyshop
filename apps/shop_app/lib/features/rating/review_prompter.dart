import 'package:in_app_review/in_app_review.dart';

/// TIPS-2: the OS native in-app review seam  the ONLY plugin-backed code in
/// the rating feature. The abstract seam keeps `in_app_review` imports out
/// of every consumer; the ONE construction site of the real impl is
/// `injection.dart` (get_it). Tests NEVER construct [InAppReviewPrompter]
/// (plugin-backed code behind an injectable seam is the house pattern):
/// they fake [ReviewPrompter] outright.
abstract class ReviewPrompter {
  /// Rides the OS native in-app review prompt (Play caps it ~2/quarter,
  /// iOS 2/year  the client-side pre-screen decides BEFORE this is spent).
  Future<void> requestReview();
}

class InAppReviewPrompter implements ReviewPrompter {
  const InAppReviewPrompter();

  @override
  Future<void> requestReview() => InAppReview.instance.requestReview();
}
