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

part 'admin_quotes_view.dart';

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
