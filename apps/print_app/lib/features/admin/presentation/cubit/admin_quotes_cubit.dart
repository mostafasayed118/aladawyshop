import 'dart:async';

import 'package:adawy_core/adawy_core.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../injection.dart';
import '../../data/print_admin_auth.dart';
import '../../data/print_admin_repository.dart';

import 'admin_quotes_state.dart';

export 'admin_quotes_state.dart';

/// Drives the print admin console: session restore, sign-in, quotes fetch
/// and selection bookkeeping. Every async path lands somewhere  no silent
/// failure, never a stuck spinner (the screen contract).
class PrintAdminQuotesCubit extends Cubit<PrintAdminQuotesState> {
  final PrintAdminAuth auth;
  final PrintAdminRepository repo;

  PrintAdminQuotesCubit({required this.auth, required this.repo})
    : super(const PrintAdminQuotesState());

  /// A stored refresh token signs the admin straight in; otherwise the
  /// login form is shown.
  Future<void> boot() async {
    final restored = await auth.restore();
    if (isClosed) return;
    if (restored) {
      unawaited(_syncSentryUser());
      await _load();
      return;
    }
    emit(state.copyWith(checkingSession: false));
  }

  Future<void> signIn({required String email, required String password}) async {
    emit(
      state.copyWith(loading: true, clearAuthError: true, networkError: false),
    );
    try {
      await auth.signIn(email: email, password: password);
    } on PrintAdminAuthException catch (e) {
      if (isClosed) return;
      emit(state.copyWith(loading: false, authErrorCode: e.code));
      return;
    } catch (_) {
      if (isClosed) return;
      emit(state.copyWith(loading: false, networkError: true));
      return;
    }
    if (isClosed) return;
    unawaited(_syncSentryUser());
    await _load();
  }

  /// SENTRY-S2a: user context = {id: auth uid, data: {company_id}}  ZERO
  /// PII beyond the opaque ids (never email/phone/name). The uid decodes
  /// offline from the session JWT; observability side-channel  must never
  /// break the console flow, so the whole block is belt-and-braces (it also
  /// covers harnesses that bypass initDI: no sl registrations there).
  Future<void> _syncSentryUser() async {
    try {
      setAdawySentryUser(
        userId: adawyUidFromAccessToken(await auth.accessToken()),
        companyId: sl<CompanyConfig>().companyId,
      );
    } catch (_) {
      // catch-by-design: observability must never throw into the host (SW-1 2026-10-16).
    }
  }

  Future<void> _load() async {
    try {
      final quotes = await repo.fetchQuotes();
      if (isClosed) return;
      emit(
        state.copyWith(
          quotes: quotes,
          loading: false,
          checkingSession: false,
          networkError: false,
          selected: quotes.isEmpty ? null : quotes.first,
          clearSelected: quotes.isEmpty,
        ),
      );
    } on PrintAdminUnauthorized {
      // Session died (or the user is not an admin)  back to the login
      // form, never a stuck spinner.
      await _signedOut();
    } catch (_) {
      if (isClosed) return;
      emit(
        state.copyWith(
          networkError: true,
          loading: false,
          checkingSession: false,
          clearQuotes: true,
          clearSelected: true,
        ),
      );
    }
  }

  Future<void> signOut() async {
    await auth.signOut();
    clearAdawySentryUser();
    if (isClosed) return;
    emit(
      state.copyWith(
        clearQuotes: true,
        clearSelected: true,
        loading: false,
        checkingSession: false,
        networkError: false,
      ),
    );
  }

  /// R2 retry affordance: the listload failure surface (login form shows
  /// the localized error + retry) re-runs ONLY the fetch  no credential
  /// re-entry. A dead session mid-retry lands on the 401 contract
  /// ([_signedOut]); success clears the stale error flag ([_load]).
  Future<void> retryLoad() => _load();

  void select(PrintAdminQuote q) => emit(state.copyWith(selected: q));

  Future<void> _signedOut() async {
    await auth.signOut();
    clearAdawySentryUser();
    if (isClosed) return;
    emit(
      state.copyWith(
        clearQuotes: true,
        clearSelected: true,
        loading: false,
        checkingSession: false,
      ),
    );
  }
}
