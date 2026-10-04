import 'dart:async';
import 'dart:io';

import 'package:adawy_l10n/l10n_x.dart';
import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../contact/contact_admin_repository.dart';
import '../contact/contact_admin_section.dart';
import '../data/pack_admin_auth.dart';
import '../data/pack_admin_repository.dart';
import '../export/domain/export_contact_messages_usecase.dart';
import '../export/domain/export_quotes_usecase.dart';
import '../export/domain/quote_export_headers.dart';
import 'admin_login_form.dart';
import 'admin_quote_details.dart';
import 'admin_quote_list.dart';
import 'cubit/admin_quotes_cubit.dart';

/// Admin console: hidden entry from the About tab, pushed as a full-screen
/// route. Task 5.7 — entry is a real Supabase Auth login (email + password).
/// TASK CONTACT-ADMIN: a segmented toggle adds the contact messages
/// console under the SAME session.
///
/// TASK T1: the old setState+awaits body is cubit-driven ([AdminQuotesCubit])
/// and split — [AdminQuoteList]/[AdminQuoteTable] (this package),
/// [AdminQuoteDetailsPanel] and [AdminLoginForm] keep their own files. No
/// behavior change.
///
/// Responsive (approved standard):
/// mobile   — card list, tap opens a details bottom sheet
/// tablet   — list + live details side panel (tap = select, no sheet)
/// desktop  — quote TABLE + details side panel
class AdminQuotesScreen extends StatelessWidget {
  final PackAdminRepository repo;
  final PackAdminAuth auth;

  /// Contact messages read — defaults to a [ContactAdminRepository] on the
  /// SAME [auth] boundary (the /admin route injects auth from sl). Tests
  /// inject a dio-backed fake here; router/injection stay untouched.
  final ContactAdminRepository? contactRepo;

  /// TASK PACK-EXPORT-WIRING: the quotes export use case — defaults to the
  /// DI-registered one; tests inject a fake. Null-aware: the cubit carries
  /// whatever the screen got.
  final ExportQuotesUseCase? quotesExport;

  /// The contact-messages export — defaults to a use case over this
  /// screen's [contactRepo] + [ArchiveXlsxWriter]; tests inject a fake.
  final ExportContactMessagesUseCase? contactExport;
  const AdminQuotesScreen({
    super.key,
    required this.repo,
    required this.auth,
    this.contactRepo,
    this.quotesExport,
    this.contactExport,
  });

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => AdminQuotesCubit(
        auth: auth,
        repo: repo,
        contactRepo: contactRepo,
        quotesExport: quotesExport,
        contactExport: contactExport,
      )..boot(),
      child: const _AdminQuotesView(),
    );
  }
}

class _AdminQuotesView extends StatelessWidget {
  const _AdminQuotesView();

  void _copy(BuildContext context, String value) {
    Clipboard.setData(ClipboardData(text: value));
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(context.str.packAdminCopied)));
  }

  /// TASK PACK-FILTERS: Material date-range picker (localized by the app
  /// locale — no custom strings needed). Dismissal keeps the current
  /// filter; picking a range applies it; sign-out resets (cubit contract).
  Future<void> _pickDateFilter(
    BuildContext context,
    AdminQuotesCubit cubit,
  ) async {
    final state = cubit.state;
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2024),
      lastDate: DateTime(now.year + 1),
      currentDate: now,
      initialDateRange: (state.filterFrom != null && state.filterTo != null)
          ? DateTimeRange(start: state.filterFrom!, end: state.filterTo!)
          : null,
    );
    if (picked == null) return;
    cubit.setDateFilter(from: picked.start, to: picked.end);
  }

  /// TASK PACK-EXPORT-WIRING: build the localized headers for the active
  /// tab, run the matching use case, write the bytes to a temp file and
  /// open the share sheet — the exact shop_app quote-PDF pattern
  /// (share_plus v13 needs a real file on disk). A share-sheet absence
  /// (desktop/test) is a silent no-op; failures surface the localized
  /// load-error snackbar; a dead session lands back on the login form via
  /// the cubit's 401 contract.
  Future<void> _export(
    BuildContext context,
    AdminQuotesCubit cubit,
    AdminTab tab,
  ) async {
    final str = context.str;
    final messenger = ScaffoldMessenger.of(context);
    final Uint8List? bytes;
    if (tab == AdminTab.quotes) {
      bytes = await cubit.exportQuotes(
        useCase: cubit.quotesExportUseCase,
        headers: QuoteExportHeaders(
          sheetName: str.packContactAdminQuotesTab,
          reference: str.packAdminColRef,
          customer: str.packAdminColName,
          company: str.packFieldCompany,
          product: str.packAdminColProduct,
          quantity: str.packStepQuantity,
          email: str.packFieldEmail,
          phone: str.packFieldPhone,
          notes: str.packFieldNotes,
          date: str.packAdminColDate,
        ),
      );
    } else {
      bytes = await cubit.exportContacts(
        useCase: cubit.contactExportUseCase,
        headers: ContactExportHeaders(
          sheetName: str.packContactAdminMessagesTab,
          reference: str.packAdminColRef,
          name: str.packAdminColName,
          email: str.packFieldEmail,
          phone: str.packFieldPhone,
          message: str.packContactAdminMessageSection,
          date: str.packAdminColDate,
        ),
      );
    }
    if (bytes == null) {
      if (!cubit.isClosed && cubit.state.networkError && context.mounted) {
        messenger
          ..hideCurrentSnackBar()
          ..showSnackBar(_errorSnackbar(context, str, cubit, tab));
      }
      return;
    }
    // PACK-GROUP-VERIFY: write and share get SEPARATE guards — a file
    // failure must surface (it used to be swallowed as a silent success),
    // while a missing share sheet (desktop/test) stays a silent no-op.
    final File file;
    try {
      final dir = await getTemporaryDirectory();
      final stamp = DateTime.now().millisecondsSinceEpoch;
      final name = tab == AdminTab.quotes
          ? 'pack-quotes-$stamp.xlsx'
          : 'pack-contact-messages-$stamp.xlsx';
      file = File('${dir.path}/$name');
      await file.writeAsBytes(bytes, flush: true);
    } catch (_) {
      if (context.mounted && !cubit.isClosed) {
        messenger
          ..hideCurrentSnackBar()
          ..showSnackBar(_errorSnackbar(context, str, cubit, tab));
      }
      return;
    }
    try {
      await SharePlus.instance.share(
        ShareParams(
          files: [
            XFile(
              file.path,
              mimeType:
                  'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
            ),
          ],
        ),
      );
    } catch (_) {
      // Share sheet unavailable (desktop/test) — the file is still written;
      // no-op rather than a dead-end error.
    }
  }

  /// R2 retry affordance: the export failure snackbar carries a Retry
  /// action that re-fires the SAME export (the app-bar button also stays
  /// enabled — the retry path existed; this surfaces it on the failure
  /// itself). Guards the async gap before touching context/cubit.
  SnackBar _errorSnackbar(
    BuildContext context,
    AppStrings str,
    AdminQuotesCubit cubit,
    AdminTab tab,
  ) => SnackBar(
    content: Text(str.packAdminLoadError),
    action: SnackBarAction(
      label: str.commonRetry,
      onPressed: () {
        if (!context.mounted || cubit.isClosed) return;
        unawaited(_export(context, cubit, tab));
      },
    ),
  );

  void _openDetails(BuildContext context, PackAdminQuote q) {
    final str = context.str;
    final tt = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (_) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.7,
        builder: (_, controller) => ListView(
          controller: controller,
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          children: [
            ...quoteDetailChildren(q, str, tt, scheme),
            const SizedBox(height: 16),
            AdminQuoteCopyActions(
              quote: q,
              str: str,
              onCopy: (v) => _copy(context, v),
            ),
          ],
        ),
      ),
    );
  }

  /// Structural decision (sheet vs panel vs table) is a WINDOW decision;
  /// selection (panel update) is cubit state — the mobile sheet never
  /// touches it (same behavior as the old _onSelect/_openDetails).
  void _onSelect(
    BuildContext context,
    AdminQuotesState state,
    PackAdminQuote q,
  ) {
    final window = AppBreakpoints.windowOf(MediaQuery.sizeOf(context).width);
    if (window == WindowSize.mobile) {
      _openDetails(context, q);
      return;
    }
    context.read<AdminQuotesCubit>().select(q);
  }

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    final cubit = context.watch<AdminQuotesCubit>();
    final state = cubit.state;
    // Structural decision (sheet vs panel vs table) is a WINDOW decision.
    final window = AppBreakpoints.windowOf(MediaQuery.sizeOf(context).width);
    return Scaffold(
      appBar: AdawyAppBar(
        title: str.packAdminTitle,
        actions: [
          if (state.signedIn) ...[
            // TASK PACK-FILTERS: date-range filter over the loaded quotes
            // (in-memory only). Active filter = filled icon.
            if (state.tab == AdminTab.quotes)
              IconButton(
                // R3 a11y: semantic label (existing getter) for the
                // icon-only filter entry.
                tooltip: str.packFilters,
                icon: Icon(
                  (state.filterFrom == null && state.filterTo == null)
                      ? Icons.filter_alt_outlined
                      : Icons.filter_alt,
                ),
                onPressed: () => _pickDateFilter(context, cubit),
              ),
            // TASK PACK-EXPORT-WIRING: export the active console's rows to
            // xlsx and open the share sheet.
            IconButton(
              // R3 a11y: semantic label (existing getter).
              tooltip: str.exportCsv,
              icon: state.exporting
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.ios_share),
              onPressed: state.exporting
                  ? null
                  : () => unawaited(_export(context, cubit, state.tab)),
            ),
            IconButton(
              tooltip: str.packAdminSignOut,
              icon: const Icon(Icons.logout_rounded),
              onPressed: () => cubit.signOut(),
            ),
          ],
        ],
      ),
      body: state.checkingSession
          ? const Center(child: CircularProgressIndicator())
          : !state.signedIn
          ? _AdminLoginFormSection(state: state)
          : Column(
              children: [
                _AdminTabBar(state: state),
                Expanded(
                  child: state.tab == AdminTab.quotes
                      ? _QuotesBody(
                          state: state,
                          window: window,
                          onSelect: (q) => _onSelect(context, state, q),
                          onCopy: (v) => _copy(context, v),
                        )
                      : ContactAdminSection(
                          repo: cubit.contactRepo(),
                          onUnauthorized: cubit.contactUnauthorized,
                        ),
                ),
              ],
            ),
    );
  }
}

/// Login form wired to the cubit (controllers live in [AdminLoginForm]).
class _AdminLoginFormSection extends StatelessWidget {
  final AdminQuotesState state;
  const _AdminLoginFormSection({required this.state});

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<AdminQuotesCubit>();
    return AdminLoginForm(
      loading: state.loading,
      authErrorCode: state.authErrorCode,
      networkError: state.networkError,
      onRetry: () => cubit.retryLoad(),
      onSubmitted: (email, password) =>
          cubit.signIn(email: email, password: password),
    );
  }
}

/// Quotes / messages toggle — visible only once signed in.
class _AdminTabBar extends StatelessWidget {
  final AdminQuotesState state;
  const _AdminTabBar({required this.state});

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: SegmentedButton<AdminTab>(
        segments: [
          ButtonSegment(
            value: AdminTab.quotes,
            label: Text(str.packContactAdminQuotesTab),
          ),
          ButtonSegment(
            value: AdminTab.messages,
            label: Text(str.packContactAdminMessagesTab),
          ),
        ],
        selected: {state.tab},
        onSelectionChanged: (selection) =>
            context.read<AdminQuotesCubit>().setTab(selection.first),
      ),
    );
  }
}

class _QuotesBody extends StatelessWidget {
  final AdminQuotesState state;
  final WindowSize window;
  final ValueChanged<PackAdminQuote> onSelect;
  final ValueChanged<String> onCopy;

  const _QuotesBody({
    required this.state,
    required this.window,
    required this.onSelect,
    required this.onCopy,
  });

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    // TASK PACK-FILTERS: bodies render the in-memory FILTERED list — the
    // raw fetch stays untouched (no API change).
    final quotes = state.filteredQuotes;
    if (quotes.isEmpty) {
      // R2 empty state: shared-kit adoption — the no-quote copy stays the
      // existing pack getter (l10n frozen).
      return AdawyEmptyState(title: str.packAdminEmpty);
    }
    final scheme = Theme.of(context).colorScheme;
    if (window == WindowSize.mobile) {
      return AdminQuoteList(
        quotes: quotes,
        selected: state.selected,
        onSelect: onSelect,
      );
    }
    // Tablet/desktop: list or table on one side, live details on the other.
    final detailsWidth = window == WindowSize.desktop ? 340.0 : 320.0;
    return AdawyContentWidth(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: window == WindowSize.desktop
                ? AdminQuoteTable(
                    quotes: quotes,
                    selected: state.selected,
                    onSelect: onSelect,
                  )
                : AdminQuoteList(
                    quotes: quotes,
                    selected: state.selected,
                    selectedColor: scheme.secondary,
                    onSelect: onSelect,
                  ),
          ),
          VerticalDivider(width: 1, color: scheme.outlineVariant),
          SizedBox(
            width: detailsWidth,
            child: AdminQuoteDetailsPanel(
              quote: state.selected,
              str: str,
              onCopy: onCopy,
            ),
          ),
        ],
      ),
    );
  }
}
