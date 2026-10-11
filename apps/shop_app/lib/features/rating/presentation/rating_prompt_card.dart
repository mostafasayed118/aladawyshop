import 'dart:async';

import 'package:adawy_l10n/l10n_x.dart';
import 'package:flutter/material.dart';

import 'package:shop_app/features/rating/data/rating_prefs.dart';
import 'package:shop_app/features/rating/domain/rating_gate.dart';
import 'package:shop_app/features/rating/review_prompter.dart';

/// TIPS-2: the in-app rating pre-screen  raised ONLY from the quote-submit
/// success point (checkout's thank-you landing), and only when the pure
/// gate ([decideRating]) says show. NO cubit: there is no streamable state
/// here  a small coordinator called from the success point suffices
/// (disclosed deviation-from-cubit-habit, brief 2.1).
///
/// Every persistence read/write rides an INJECTABLE FUNCTION SEAM (house
/// pattern: functions, not the storage object  QuoteService.resolveUid
/// precedent), so tests fake the seams with zero platform channels; the
/// production call site passes [RatingPrefs] method tear-offs, and the
/// store's own tests ride `SharedPreferences.setMockInitialValues`.
///
/// The [now] clock is injected the same way  the coordinator reads it ONCE
/// and anchors the decision AND the recorded ask to the same instant.
Future<void> maybePromptRating(
  BuildContext context, {
  required ReviewPrompter prompter,
  required Future<int> Function() readSuccessCount,
  required Future<void> Function(int count) writeSuccessCount,
  required Future<RatingGateState> Function() readGateState,
  required Future<void> Function(DateTime askedAt) writeLastAskedAt,
  required Future<void> Function() writeNeverAsk,

  /// R-FIX-2: the ATOMIC success-counter bump  one read-modify-write inside
  /// a serialized section ([RatingPrefs.bumpSuccessCount]). When null
  /// (every existing caller/test), the EXACT legacy path below runs:
  /// read + 1 + write across two awaits (a concurrent increment can be
  /// lost there  the documented limitation the atomic bump removes).
  Future<int> Function()? bumpSuccessCount,
  DateTime Function() clock = DateTime.now,
}) async {
  final DateTime now = clock();
  // Increment FIRST (persist), then decide, then show (brief 2.2): a crash
  // between the count and the ask only delays the ask  acceptable.
  final int successCount;
  if (bumpSuccessCount != null) {
    successCount = await bumpSuccessCount();
  } else {
    successCount = await readSuccessCount() + 1;
    await writeSuccessCount(successCount);
  }
  final RatingGateState state = await readGateState();
  switch (decideRating(
    successCount: successCount,
    state: state,
    now: () => now,
  )) {
    case RatingDecision.silent:
      return;
    case RatingDecision.show:
      break;
  }
  // context.mounted guarded across the awaits above  the success point's
  // page can leave the tree while the prefs IO is in flight.
  if (!context.mounted) return;
  await showRatingPromptDialog(
    context,
    prompter: prompter,
    recordAsked: () => writeLastAskedAt(now),
    recordNeverAsk: writeNeverAsk,
  );
}

/// Hosts the pre-screen card (house dialog idiom  account_dialogs.dart:
/// top-level showDialog + the widget owns no controllers, so nothing to
/// dispose). A barrier dismissal closes silently WITHOUT recording  the
/// next success simply asks again (same silent-dismiss semantics as the
/// sign-out confirm).
Future<void> showRatingPromptDialog(
  BuildContext context, {
  required ReviewPrompter prompter,
  required Future<void> Function() recordAsked,
  required Future<void> Function() recordNeverAsk,
}) => showDialog<void>(
  context: context,
  builder: (_) => RatingPromptCard(
    prompter: prompter,
    recordAsked: recordAsked,
    recordNeverAsk: recordNeverAsk,
  ),
);

/// The pre-screen card: title + body + the three actions. All three close
/// the dialog; only 'rate now' fires the native prompt (fire-and-forget
///  the OS prompt must not gate the bookkeeping), and both 'rate now' and
/// 'later' anchor the 14-day cooldown; 'never' silences forever.
/// colorScheme only  every surface here is theme-driven (no Colors.*).
class RatingPromptCard extends StatelessWidget {
  const RatingPromptCard({
    super.key,
    required this.prompter,
    required this.recordAsked,
    required this.recordNeverAsk,
  });

  final ReviewPrompter prompter;
  final Future<void> Function() recordAsked;
  final Future<void> Function() recordNeverAsk;

  /// Records, then closes  the pop waits on the record so the persisted
  /// state is consistent before the dialog leaves the tree.
  Future<void> _closeAfter(
    BuildContext context,
    Future<void> Function() record,
  ) async {
    await record();
    if (!context.mounted) return;
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    return AlertDialog(
      title: Text(str.ratingPromptTitle),
      content: Text(str.ratingPromptBody),
      actions: [
        TextButton(
          onPressed: () => _closeAfter(context, recordNeverAsk),
          child: Text(str.ratingPromptNever),
        ),
        TextButton(
          onPressed: () => _closeAfter(context, recordAsked),
          child: Text(str.ratingPromptLater),
        ),
        FilledButton(
          onPressed: () async {
            // Fire-and-forget: the OS prompt must not gate the bookkeeping,
            // and a device without Play services throws from the real impl
            //  swallowed exactly like the store launcher
            // (store_launcher.dart) so it never becomes an unhandled zone
            // error (R-FIX-1). The ask is still recorded (disclosed: a
            // failed native ask spends the 14-day cooldown).
            unawaited(prompter.requestReview().onError((_, _) {}));
            await _closeAfter(context, recordAsked);
          },
          child: Text(str.ratingPromptYes),
        ),
      ],
    );
  }
}
