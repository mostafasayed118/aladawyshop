import 'package:adawy_core/adawy_core.dart';
import 'package:equatable/equatable.dart';

/// ACCOUNT-FULL (2026-10-07): the passkeys page's state shape (house §4.9 —
/// the state class lives in a sibling file, re-exported from the cubit).
///
/// Statuses map 1:1 to the page's render branches:
/// - [loading]   initial fetch (and every refresh that clears the list).
/// - [ready]     the enrolled list rendered.
/// - [error]     the initial fetch failed (localized accountLoadFailed).
/// - [actionInFlight]  a rename/delete is running for [inFlightId]; the
///   list stays visible and THAT tile's menu is disabled.
/// - [done]      an action succeeded ([feedback] = which one); the list
///   already carries the refreshed read-back. The page consumes [feedback]
///   as its success snackbar.
enum PasskeysStatus { loading, ready, error, actionInFlight, done }

/// Which mutation a [PasskeysStatus.done] state refers to.
enum PasskeyFeedback { renamed, deleted }

class PasskeysState extends Equatable {
  final PasskeysStatus status;
  final List<PasskeyInfo> passkeys;

  /// The passkey whose rename/delete is running ([PasskeysStatus.actionInFlight]).
  final String? inFlightId;

  /// The successful mutation to confirm ([PasskeysStatus.done]).
  final PasskeyFeedback? feedback;

  /// The last action failed  the page speaks the shared localized
  /// accountUpdateFailed (no per-action copy).
  final bool actionFailed;

  const PasskeysState({
    this.status = PasskeysStatus.loading,
    this.passkeys = const [],
    this.inFlightId,
    this.feedback,
    this.actionFailed = false,
  });

  const PasskeysState.ready(List<PasskeyInfo> passkeys)
    : this(status: PasskeysStatus.ready, passkeys: passkeys);

  const PasskeysState.withFailure(List<PasskeyInfo> passkeys)
    : this(
        status: PasskeysStatus.ready,
        passkeys: passkeys,
        actionFailed: true,
      );

  const PasskeysState.error() : this(status: PasskeysStatus.error);

  const PasskeysState.actionInFlight(List<PasskeyInfo> passkeys)
    : this(status: PasskeysStatus.actionInFlight, passkeys: passkeys);

  const PasskeysState.done(List<PasskeyInfo> passkeys)
    : this(status: PasskeysStatus.done, passkeys: passkeys);

  @override
  List<Object?> get props => [
    status,
    passkeys,
    inFlightId,
    feedback,
    actionFailed,
  ];

  PasskeysState copyWith({
    PasskeysStatus? status,
    List<PasskeyInfo>? passkeys,
    String? inFlightId,
    PasskeyFeedback? feedback,
    bool? actionFailed,
  }) => PasskeysState(
    status: status ?? this.status,
    passkeys: passkeys ?? this.passkeys,
    inFlightId: inFlightId ?? this.inFlightId,
    feedback: feedback ?? this.feedback,
    actionFailed: actionFailed ?? this.actionFailed,
  );
}
