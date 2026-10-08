import 'package:adawy_auth/adawy_auth.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'passkeys_state.dart';

export 'passkeys_state.dart';

/// ACCOUNT-FULL (2026-10-07): page-scoped passkey management cubit — the
/// spec keeps this OUT of the global AuthCubit (page-local state, house
/// §4.9 state-file rule). Every call rides the AuthRepository account
/// wrappers (stable-token failures only, nothing thrown out of the Either).
///
/// A successful mutation re-reads the list BEFORE emitting
/// [PasskeysStatus.done] so the visible list is always the server's truth,
/// and the page's snackbar fires off the refreshed state.
class PasskeysCubit extends Cubit<PasskeysState> {
  final AuthRepository repo;

  PasskeysCubit({required this.repo})
    : super(const PasskeysState());

  /// Initial fetch (route-entry load() + post-action refreshes).
  Future<void> load() async {
    emit(const PasskeysState());
    // REVIEW-FIX (F4): the Either contract says nothing throws out of the
    // repo, but a surprise (storage/Dio surface change) must collapse to
    // the error state — never a stuck spinner.
    PasskeysState next;
    try {
      next = (await repo.listPasskeys()).fold(
        (_) => const PasskeysState.error(),
        (list) => PasskeysState.ready(list),
      );
    } catch (_) {
      next = const PasskeysState.error();
    }
    // REVIEW-FIX (F2): the page can close across the await boundary —
    // a closed cubit must never emit (house guard, notifications_cubit).
    if (isClosed) return;
    emit(next);
  }

  Future<void> rename(String id, String friendlyName) => _run(
    id,
    PasskeyFeedback.renamed,
    () async => (await repo.renamePasskey(id, friendlyName)).fold(
      (f) => f,
      (_) => null,
    ),
  );

  Future<void> delete(String id) => _run(
    id,
    PasskeyFeedback.deleted,
    () async => (await repo.deletePasskey(id)).fold((f) => f, (_) => null),
  );

  Future<void> _run(
    String id,
    PasskeyFeedback feedback,
    Future<AuthFailure?> Function() action,
  ) async {
    // REVIEW-FIX (F2): house isClosed guard before every emit past an await
    // boundary (and at entry — a queued call on a closing page is a no-op).
    if (isClosed) return;
    // The list stays visible while the tile's menu is disabled (the page
    // keys off inFlightId); a prior actionFailed flag resets here so a
    // repeated failure re-fires the page's snackbar listener.
    emit(
      PasskeysState.actionInFlight(state.passkeys).copyWith(
        inFlightId: id,
        actionFailed: false,
      ),
    );
    final failure = await action();
    if (isClosed) return;
    if (failure != null) {
      emit(PasskeysState.withFailure(state.passkeys));
      return;
    }
    final refreshed = await repo.listPasskeys();
    if (isClosed) return;
    refreshed.fold(
      // The mutation landed but the re-read failed — still report the
      // success; the stale list is better than a fake error.
      (_) => emit(
        PasskeysState.done(state.passkeys).copyWith(feedback: feedback),
      ),
      (list) => emit(PasskeysState.done(list).copyWith(feedback: feedback)),
    );
  }
}
