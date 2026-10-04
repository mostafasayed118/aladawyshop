import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../data/print_admin_auth.dart';
import '../../data/print_admin_repository.dart';

/// Admin console state — the LEAN Task-5.7-shape console (pack's later
/// contact/export/filter layers are out of scope: print has no contact
/// form yet). One flat state: session probe, login form inputs/outcomes,
/// the quotes list and the selected quote.
class PrintAdminQuotesState extends Equatable {
  /// True until the stored refresh token has been probed ([boot]).
  final bool checkingSession;

  /// A sign-in or a quotes fetch is in flight (login form spinner).
  final bool loading;

  /// Typed sign-in failure — localized by the form (no backend text).
  final PrintAdminAuthErrorCode? authErrorCode;

  /// Network/server trouble on sign-in or load (generic localized text).
  final bool networkError;

  /// Quotes once signed in; null = signed out. An empty list is still a
  /// signed-in session (empty state).
  final List<PrintAdminQuote>? quotes;

  /// Quote loaded into the tablet/desktop side panel.
  final PrintAdminQuote? selected;

  const PrintAdminQuotesState({
    this.checkingSession = true,
    this.loading = false,
    this.authErrorCode,
    this.networkError = false,
    this.quotes,
    this.selected,
  });

  bool get signedIn => quotes != null;

  PrintAdminQuotesState copyWith({
    bool? checkingSession,
    bool? loading,
    PrintAdminAuthErrorCode? authErrorCode,
    bool clearAuthError = false,
    bool? networkError,
    List<PrintAdminQuote>? quotes,
    bool clearQuotes = false,
    PrintAdminQuote? selected,
    bool clearSelected = false,
  }) {
    return PrintAdminQuotesState(
      checkingSession: checkingSession ?? this.checkingSession,
      loading: loading ?? this.loading,
      authErrorCode: clearAuthError
          ? null
          : (authErrorCode ?? this.authErrorCode),
      networkError: networkError ?? this.networkError,
      quotes: clearQuotes ? null : (quotes ?? this.quotes),
      selected: clearSelected ? null : (selected ?? this.selected),
    );
  }

  @override
  List<Object?> get props => [
    checkingSession,
    loading,
    authErrorCode,
    networkError,
    quotes,
    selected,
  ];
}

/// Drives the print admin console: session restore, sign-in, quotes fetch
/// and selection bookkeeping. Every async path lands somewhere — no silent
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
    await _load();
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
      // Session died (or the user is not an admin) — back to the login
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
  /// the localized error + retry) re-runs ONLY the fetch — no credential
  /// re-entry. A dead session mid-retry lands on the 401 contract
  /// ([_signedOut]); success clears the stale error flag ([_load]).
  Future<void> retryLoad() => _load();

  void select(PrintAdminQuote q) => emit(state.copyWith(selected: q));

  Future<void> _signedOut() async {
    await auth.signOut();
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
