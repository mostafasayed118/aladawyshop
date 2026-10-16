import 'dart:async';
import 'dart:typed_data';

import 'package:adawy_core/adawy_core.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../injection.dart';
import '../../contact/contact_admin_repository.dart';
import '../../data/pack_admin_auth.dart';
import '../../data/pack_admin_repository.dart';
import '../../export/data/archive_xlsx_writer.dart';
import '../../export/domain/export_contact_messages_usecase.dart';
import '../../export/domain/export_quotes_usecase.dart';
import '../../export/domain/quote_export_failure.dart';
import '../../export/domain/quote_export_headers.dart';

import 'admin_quotes_state.dart';

export 'admin_quotes_state.dart';

/// Drives the admin console: session restore, sign-in, quotes fetch and the
/// tab/selection bookkeeping. Every async path lands somewhere  no silent
/// failure, never a stuck spinner (the screen contract, unchanged).
class AdminQuotesCubit extends Cubit<AdminQuotesState> {
  final PackAdminAuth auth;
  final PackAdminRepository repo;

  /// Contact messages read  the /admin route may inject a dio-backed fake;
  /// otherwise the console's own repo rides the SAME auth boundary (lazy,
  /// first contact-tab open  same as the old screen).
  final ContactAdminRepository? injectedContactRepo;
  ContactAdminRepository? _contactRepo;

  /// TASK PACK-EXPORT-WIRING: injectable export use cases (tests pass
  /// fakes); defaults resolve in the getters below  quotes via sl, contact
  /// over this console's own contact repo + the shared ArchiveXlsxWriter.
  final ExportQuotesUseCase? injectedQuotesExport;
  final ExportContactMessagesUseCase? injectedContactExport;

  AdminQuotesCubit({
    required this.auth,
    required this.repo,
    ContactAdminRepository? contactRepo,
    ExportQuotesUseCase? quotesExport,
    ExportContactMessagesUseCase? contactExport,
  }) : injectedContactRepo = contactRepo,
       injectedQuotesExport = quotesExport,
       injectedContactExport = contactExport,
       super(const AdminQuotesState());

  /// The contact console rides the SAME session: its repo defaults to the
  /// screen's own auth boundary.
  ContactAdminRepository contactRepo() => _contactRepo ??=
      injectedContactRepo ??
      ContactAdminRepository(tokenProvider: () => auth.accessToken());

  ExportQuotesUseCase get quotesExportUseCase =>
      injectedQuotesExport ?? sl<ExportQuotesUseCase>();

  ExportContactMessagesUseCase get contactExportUseCase =>
      injectedContactExport ??
      ExportContactMessagesUseCase(
        repository: contactRepo(),
        writer: const ArchiveXlsxWriter(),
      );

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
    } on PackAdminUnauthorized {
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
        clearFilter: true,
        tab: AdminTab.quotes,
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

  /// Same contract as a quotes 401/403: dead or non-admin session → sign
  /// out, back to the login form, never a stuck spinner.
  Future<void> contactUnauthorized() => signOut();

  void select(PackAdminQuote q) => emit(state.copyWith(selected: q));

  void setTab(AdminTab tab) => emit(state.copyWith(tab: tab));

  /// TASK PACK-FILTERS: the caller passes picked range ends; both null
  /// clears (the documented contract  PACK-GROUP-VERIFY: the original
  /// no-op silently kept a stale filter). When one end is set and the
  /// other is null, the null end KEEPS its current value (from-only =
  /// "since day X").
  void setDateFilter({DateTime? from, DateTime? to}) {
    if (from == null && to == null) {
      clearDateFilter();
      return;
    }
    emit(state.copyWith(filterFrom: from, filterTo: to));
  }

  void clearDateFilter() =>
      emit(state.copyWith(clearFilter: true, filterFrom: null, filterTo: null));

  /// TASK PACK-EXPORT-WIRING: runs the quotes export. Returns the xlsx
  /// bytes on success (the UI writes + shares the file); null on failure —
  /// a dead session signs out (same contract as a fetch 401), anything
  /// else flips [networkError] for the localized snackbar.
  Future<Uint8List?> exportQuotes({
    required ExportQuotesUseCase useCase,
    required QuoteExportHeaders headers,
  }) async {
    if (state.exporting) return null;
    emit(state.copyWith(exporting: true));
    final result = await useCase(headers: headers);
    if (isClosed) return null;
    Uint8List? bytes;
    QuoteExportFailure? failure;
    result.fold((f) => failure = f, (b) => bytes = b);
    if (failure != null) {
      await _onExportFailure(failure!);
      return null;
    }
    emit(state.copyWith(exporting: false));
    return bytes;
  }

  /// Same contract as [exportQuotes], against the contact console's repo.
  Future<Uint8List?> exportContacts({
    required ExportContactMessagesUseCase useCase,
    required ContactExportHeaders headers,
  }) async {
    if (state.exporting) return null;
    emit(state.copyWith(exporting: true));
    final result = await useCase(headers: headers);
    if (isClosed) return null;
    Uint8List? bytes;
    QuoteExportFailure? failure;
    result.fold((f) => failure = f, (b) => bytes = b);
    if (failure != null) {
      await _onExportFailure(failure!);
      return null;
    }
    emit(state.copyWith(exporting: false));
    return bytes;
  }

  Future<void> _onExportFailure(QuoteExportFailure failure) async {
    emit(state.copyWith(exporting: false));
    if (failure is QuoteExportUnauthorized) {
      // Dead/non-admin session mid-export → the login form, same as a
      // quotes fetch 401. Awaited: the caller checks state right after.
      await _signedOut();
    } else {
      emit(state.copyWith(networkError: true));
    }
  }

  Future<void> _signedOut() async {
    await auth.signOut();
    clearAdawySentryUser();
    if (isClosed) return;
    emit(
      state.copyWith(
        clearQuotes: true,
        clearSelected: true,
        clearFilter: true,
        loading: false,
        checkingSession: false,
      ),
    );
  }
}
