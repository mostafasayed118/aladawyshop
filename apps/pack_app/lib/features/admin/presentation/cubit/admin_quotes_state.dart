import 'package:equatable/equatable.dart';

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

  /// TASK PACK-FILTERS: in-memory date range on the quotes list — the fetch
  /// stays unfiltered (no API change); filtering happens on the loaded
  /// list. Day-granularity (from 00:00 inclusive, to 23:59:59.999).
  final DateTime? filterFrom;
  final DateTime? filterTo;

  /// An export (quotes or contact messages) is generating in flight — the
  /// app-bar action shows a spinner instead of re-firing.
  final bool exporting;

  const AdminQuotesState({
    this.checkingSession = true,
    this.loading = false,
    this.authErrorCode,
    this.networkError = false,
    this.quotes,
    this.selected,
    this.tab = AdminTab.quotes,
    this.filterFrom,
    this.filterTo,
    this.exporting = false,
  });

  bool get signedIn => quotes != null;

  /// The quotes list AFTER the in-memory filter — the bodies render this.
  /// No filter set = the full list (identical instance).
  List<PackAdminQuote> get filteredQuotes {
    final all = quotes;
    if (all == null) return const [];
    if (filterFrom == null && filterTo == null) return all;
    final fromMs = filterFrom == null
        ? null
        : DateTime(
            filterFrom!.year,
            filterFrom!.month,
            filterFrom!.day,
          ).millisecondsSinceEpoch;
    final toMs = filterTo == null
        ? null
        : DateTime(
            filterTo!.year,
            filterTo!.month,
            filterTo!.day,
            23,
            59,
            59,
            999,
          ).millisecondsSinceEpoch;
    return [
      for (final q in all)
        if ((fromMs == null || q.createdAt >= fromMs) &&
            (toMs == null || q.createdAt <= toMs))
          q,
    ];
  }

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
    DateTime? filterFrom,
    DateTime? filterTo,
    bool clearFilter = false,
    bool? exporting,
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
      filterFrom: clearFilter ? null : (filterFrom ?? this.filterFrom),
      filterTo: clearFilter ? null : (filterTo ?? this.filterTo),
      exporting: exporting ?? this.exporting,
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
    filterFrom,
    filterTo,
    exporting,
  ];
}
