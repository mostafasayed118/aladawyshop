part of 'admin_quotes_screen.dart';

class _AdminQuotesView extends StatelessWidget {
  const _AdminQuotesView();

  void _copy(BuildContext context, String value) {
    // Shared kit helper (REUSE-W1): the write is fire-and-forget (a bare
    // Clipboard.setData could stall FakeAsync tests awaiting nothing
    // visible), then the confirmation lands.
    copyToClipboard(
      context,
      value,
      message: context.str.packAdminCopied,
      hideFirst: true,
    );
  }

  /// TASK PACK-FILTERS: Material date-range picker (localized by the app
  /// locale  no custom strings needed). Dismissal keeps the current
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
  /// open the share sheet  the exact shop_app quote-PDF pattern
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
    // PACK-GROUP-VERIFY: write and share get SEPARATE guards  a file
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
      // Share sheet unavailable (desktop/test)  the file is still written;
      // no-op rather than a dead-end error.
    }
  }

  /// R2 retry affordance: the export failure snackbar carries a Retry
  /// action that re-fires the SAME export (the app-bar button also stays
  /// enabled  the retry path existed; this surfaces it on the failure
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
  /// selection (panel update) is cubit state  the mobile sheet never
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
          ? const AdawyLoadingView()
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
