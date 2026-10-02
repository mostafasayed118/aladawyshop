import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../contact/contact_admin_repository.dart';
import '../../data/pack_admin_auth.dart';
import '../../data/pack_admin_repository.dart';

/// Which console is active inside the admin screen. TASK CONTACT-ADMIN:
/// the contact messages console joins the quotes console under one
/// session — same login, same JWT, two RLS-backed reads.
enum AdminTab { quotes, messages }

/// Admin console state (TASK T1 — the setState+awaits screen became a cubit).
/// One flat state: session probe, login form inputs/outcomes, the quotes
/// list, the selected quote and the active tab.
class AdminQuotesState extends Equatable {
  /// True until the stored refresh token has been probed ([restore]).
  final bool checkingSession;

  /// A sign-in or a quotes fetch is in flight (login form spinner).
  final bool loading;

  /// Typed sign-in failure — localized by the form (TASK T3: no backend
  /// text in the UI).
  final PackAdminAuthErrorCode? authErrorCode;

  /// Network/server trouble on sign-in or load (generic localized text).
  final bool networkError;

  /// Quotes once signed in; null = signed out. An empty list is still a
  /// signed-in session (empty state).
  final List<PackAdminQuote>? quotes;

  /// Quote loaded into the tablet/desktop side panel.
  final PackAdminQuote? selected;

  final AdminTab tab;

  const AdminQuotesState({
    this.checkingSession = true,
    this.loading = false,
    this.authErrorCode,
    this.networkError = false,
    this.quotes,
    this.selected,
    this.tab = AdminTab.quotes,
  });

  bool get signedIn => quotes != null;

  AdminQuotesState copyWith({
    bool? checkingSession,
    bool? loading,
    PackAdminAuthErrorCode? authErrorCode,
    bool clearAuthError = false,
    bool? networkError,
    List<PackAdminQuote>? quotes,
    bool clearQuotes = false,
    PackAdminQuote? selected,
    bool clearSelected = false,
    AdminTab? tab,
  }) {
    return AdminQuotesState(
      checkingSession: checkingSession ?? this.checkingSession,
      loading: loading ?? this.loading,
      authErrorCode: clearAuthError
          ? null
          : (authErrorCode ?? this.authErrorCode),
      networkError: networkError ?? this.networkError,
      quotes: clearQuotes ? null : (quotes ?? this.quotes),
      selected: clearSelected ? null : (selected ?? this.selected),
      tab: tab ?? this.tab,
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
    tab,
  ];
}

/// Drives the admin console: session restore, sign-in, quotes fetch and the
/// tab/selection bookkeeping. Every async path lands somewhere — no silent
/// failure, never a stuck spinner (the screen contract, unchanged).
class AdminQuotesCubit extends Cubit<AdminQuotesState> {
  final PackAdminAuth auth;
  final PackAdminRepository repo;

  /// Contact messages read — the /admin route may inject a dio-backed fake;
  /// otherwise the console's own repo rides the SAME auth boundary (lazy,
  /// first contact-tab open — same as the old screen).
  final ContactAdminRepository? injectedContactRepo;
  ContactAdminRepository? _contactRepo;

  AdminQuotesCubit({
    required this.auth,
    required this.repo,
    ContactAdminRepository? contactRepo,
  }) : injectedContactRepo = contactRepo,
       super(const AdminQuotesState());

  /// The contact console rides the SAME session: its repo defaults to the
  /// screen's own auth boundary.
  ContactAdminRepository contactRepo() => _contactRepo ??=
      injectedContactRepo ??
      ContactAdminRepository(tokenProvider: () => auth.accessToken());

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
    } on PackAdminAuthException catch (e) {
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
          selected: quotes.isEmpty ? null : quotes.first,
          clearSelected: quotes.isEmpty,
        ),
      );
    } on PackAdminUnauthorized {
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
        tab: AdminTab.quotes,
        loading: false,
        checkingSession: false,
      ),
    );
  }

  /// Same contract as a quotes 401/403: dead or non-admin session → sign
  /// out, back to the login form, never a stuck spinner.
  Future<void> contactUnauthorized() => signOut();

  void select(PackAdminQuote q) => emit(state.copyWith(selected: q));

  void setTab(AdminTab tab) => emit(state.copyWith(tab: tab));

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
