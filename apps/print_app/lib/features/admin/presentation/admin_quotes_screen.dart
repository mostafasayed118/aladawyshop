import 'package:adawy_l10n/l10n_x.dart';
import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../data/print_admin_auth.dart';
import '../data/print_admin_repository.dart';
import 'admin_login_form.dart';
import 'admin_quote_details.dart';
import 'admin_quote_list.dart';
import 'cubit/admin_quotes_cubit.dart';

/// Print admin console: hidden entry from the About tab, pushed as a
/// full-screen route. Entry is a real Supabase Auth login (email +
/// password); row access is the `print_quotes_admin_select` RLS policy.
///
/// LEAN Task-5.7-shape console  pack's later contact/export/filter layers
/// are out of scope until print grows a contact form.
///
/// Responsive (approved standard):
/// mobile    card list, tap opens a details bottom sheet
/// tablet    list + live details side panel (tap = select, no sheet)
/// desktop   quote TABLE + details side panel
class PrintAdminQuotesScreen extends StatelessWidget {
  final PrintAdminRepository repo;
  final PrintAdminAuth auth;

  const PrintAdminQuotesScreen({
    super.key,
    required this.repo,
    required this.auth,
  });

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => PrintAdminQuotesCubit(auth: auth, repo: repo)..boot(),
      child: const _PrintAdminQuotesView(),
    );
  }
}

class _PrintAdminQuotesView extends StatelessWidget {
  const _PrintAdminQuotesView();

  void _copy(BuildContext context, String value) {
    // Shared kit helper (REUSE-W1): fire-and-forget write  awaiting the
    // channel in a snackbar flow stalls tests (CATALOG-UX round 9 lesson);
    // the confirmation lands now.
    copyToClipboard(
      context,
      value,
      message: context.str.printAdminCopied,
      hideFirst: true,
    );
  }

  /// Structural decision (sheet vs panel vs table) is a WINDOW decision;
  /// selection (panel update) is cubit state  the mobile sheet never
  /// touches it.
  void _onSelect(
    BuildContext context,
    PrintAdminQuotesState state,
    PrintAdminQuote q,
  ) {
    final window = AppBreakpoints.windowOf(MediaQuery.sizeOf(context).width);
    if (window == WindowSize.mobile) {
      _openDetails(context, q);
      return;
    }
    context.read<PrintAdminQuotesCubit>().select(q);
  }

  void _openDetails(BuildContext context, PrintAdminQuote q) {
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
          // SAFE-2 (SAFE-1 audit 2026-10-15): gesture-nav inset — see docs ledger.
          padding: EdgeInsets.fromLTRB(
            20,
            0,
            20,
            24 + MediaQuery.paddingOf(context).bottom,
          ),
          children: [
            ...quoteDetailChildren(q, str, tt, scheme),
            const SizedBox(height: 16),
            PrintAdminQuoteCopyActions(
              quote: q,
              str: str,
              onCopy: (v) => _copy(context, v),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    final cubit = context.watch<PrintAdminQuotesCubit>();
    final state = cubit.state;
    // Structural decision (sheet vs panel vs table) is a WINDOW decision.
    final window = AppBreakpoints.windowOf(MediaQuery.sizeOf(context).width);
    return Scaffold(
      appBar: AdawyAppBar(
        title: str.printAdminTitle,
        actions: [
          if (state.signedIn)
            IconButton(
              tooltip: str.printAdminSignOut,
              icon: const Icon(Icons.logout_rounded),
              onPressed: () => cubit.signOut(),
            ),
        ],
      ),
      body: state.checkingSession
          ? const AdawyLoadingView()
          : !state.signedIn
          ? _PrintAdminLoginFormSection(state: state)
          : _QuotesBody(
              state: state,
              window: window,
              onSelect: (q) => _onSelect(context, state, q),
              onCopy: (v) => _copy(context, v),
            ),
    );
  }
}

/// Login form wired to the cubit (controllers live in [PrintAdminLoginForm]).
class _PrintAdminLoginFormSection extends StatelessWidget {
  final PrintAdminQuotesState state;
  const _PrintAdminLoginFormSection({required this.state});

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<PrintAdminQuotesCubit>();
    return PrintAdminLoginForm(
      loading: state.loading,
      authErrorCode: state.authErrorCode,
      networkError: state.networkError,
      onRetry: () => cubit.retryLoad(),
      onSubmitted: (email, password) =>
          cubit.signIn(email: email, password: password),
    );
  }
}

class _QuotesBody extends StatelessWidget {
  final PrintAdminQuotesState state;
  final WindowSize window;
  final ValueChanged<PrintAdminQuote> onSelect;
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
    final quotes = state.quotes ?? const <PrintAdminQuote>[];
    if (quotes.isEmpty) {
      return AdawyEmptyState(title: str.printAdminEmpty);
    }
    final scheme = Theme.of(context).colorScheme;
    if (window == WindowSize.mobile) {
      return PrintAdminQuoteList(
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
                ? PrintAdminQuoteTable(
                    quotes: quotes,
                    selected: state.selected,
                    onSelect: onSelect,
                  )
                : PrintAdminQuoteList(
                    quotes: quotes,
                    selected: state.selected,
                    selectedColor: scheme.secondary,
                    onSelect: onSelect,
                  ),
          ),
          VerticalDivider(width: 1, color: scheme.outlineVariant),
          SizedBox(
            width: detailsWidth,
            child: PrintAdminQuoteDetailsPanel(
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
