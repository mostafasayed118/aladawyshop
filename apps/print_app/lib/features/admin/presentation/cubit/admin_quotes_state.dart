import 'package:equatable/equatable.dart';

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
