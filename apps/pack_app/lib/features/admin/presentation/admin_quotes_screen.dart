import 'package:adawy_core/adawy_core.dart';
import 'package:adawy_l10n/l10n_x.dart';
import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/pack_admin_auth.dart';
import '../data/pack_admin_repository.dart';
import 'admin_quote_details.dart';

/// Admin console: hidden entry from the About tab, pushed as a full-screen
/// route. Task 5.7 — entry is a real Supabase Auth login (email + password);
/// the demo PIN is deleted. The session JWT authorizes the quotes read and
/// row access is enforced by RLS — nothing secret lives in the client.
///
/// Responsive (approved standard):
/// mobile   — card list, tap opens a details bottom sheet
/// tablet   — list + live details side panel (tap = select, no sheet)
/// desktop  — quote TABLE + details side panel
class AdminQuotesScreen extends StatefulWidget {
  final PackAdminRepository repo;
  final PackAdminAuth auth;
  const AdminQuotesScreen({super.key, required this.repo, required this.auth});

  @override
  State<AdminQuotesScreen> createState() => _AdminQuotesScreenState();
}

class _AdminQuotesScreenState extends State<AdminQuotesScreen> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _checkingSession = true;
  bool _loading = false;
  String? _authError;
  bool _networkError = false;
  List<PackAdminQuote>? _quotes;
  PackAdminQuote? _selected;

  @override
  void initState() {
    super.initState();
    _boot();
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  /// A stored refresh token signs the admin straight in; otherwise the
  /// login form is shown. No silent failure — every path lands somewhere.
  Future<void> _boot() async {
    final restored = await widget.auth.restore();
    if (!mounted) return;
    if (restored) {
      await _load();
      return;
    }
    setState(() => _checkingSession = false);
  }

  Future<void> _signIn() async {
    setState(() {
      _loading = true;
      _authError = null;
      _networkError = false;
    });
    try {
      await widget.auth.signIn(
        email: _emailController.text,
        password: _passwordController.text,
      );
    } on SupabaseAuthException catch (e) {
      if (!mounted) return;
      setState(() {
        _authError = e.message;
        _loading = false;
      });
      return;
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _networkError = true;
        _loading = false;
      });
      return;
    }
    if (!mounted) return;
    await _load();
  }

  Future<void> _load() async {
    try {
      final quotes = await widget.repo.fetchQuotes();
      if (!mounted) return;
      setState(() {
        _quotes = quotes;
        _loading = false;
        _checkingSession = false;
        _selected = quotes.isEmpty ? null : quotes.first;
      });
    } on PackAdminUnauthorized {
      // Session died (or the user is not an admin) — back to the login
      // form, never a stuck spinner.
      if (!mounted) return;
      await widget.auth.signOut();
      if (!mounted) return;
      setState(() {
        _quotes = null;
        _loading = false;
        _checkingSession = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _networkError = true;
        _loading = false;
        _checkingSession = false;
      });
    }
  }

  Future<void> _signOut() async {
    await widget.auth.signOut();
    if (!mounted) return;
    setState(() {
      _quotes = null;
      _selected = null;
      _passwordController.clear();
    });
  }

  void _copy(String value) {
    Clipboard.setData(ClipboardData(text: value));
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(context.str.packAdminCopied)));
  }

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    final scheme = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    // Structural decision (sheet vs panel vs table) is a WINDOW decision.
    final window = AppBreakpoints.windowOf(MediaQuery.sizeOf(context).width);
    return Scaffold(
      appBar: AdawyAppBar(
        title: str.packAdminTitle,
        actions: [
          if (_quotes != null)
            IconButton(
              tooltip: str.packAdminSignOut,
              icon: const Icon(Icons.logout_rounded),
              onPressed: _signOut,
            ),
        ],
      ),
      body: _checkingSession
          ? const Center(child: CircularProgressIndicator())
          : _quotes == null
          ? _loginBody(str, scheme, tt)
          : _quotesBody(str, tt, window),
    );
  }

  Widget _loginBody(AppStrings str, ColorScheme scheme, TextTheme tt) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.admin_panel_settings_outlined,
              size: 40,
              color: scheme.primary,
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: 280,
              child: TextField(
                controller: _emailController,
                keyboardType: TextInputType.emailAddress,
                textAlign: TextAlign.center,
                decoration: InputDecoration(labelText: str.packAdminEmailLabel),
                onSubmitted: (_) => _signIn(),
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: 280,
              child: TextField(
                controller: _passwordController,
                obscureText: true,
                textAlign: TextAlign.center,
                decoration: InputDecoration(
                  labelText: str.packAdminPasswordLabel,
                  errorText: _authError,
                ),
                onSubmitted: (_) => _signIn(),
              ),
            ),
            if (_networkError) ...[
              const SizedBox(height: 12),
              Text(
                str.packAdminLoadError,
                style: tt.bodySmall?.copyWith(color: scheme.error),
              ),
            ],
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _loading ? null : _signIn,
              child: _loading
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(str.packAdminSignIn),
            ),
          ],
        ),
      ),
    );
  }

  Widget _quotesBody(AppStrings str, TextTheme tt, WindowSize window) {
    final quotes = _quotes!;
    if (quotes.isEmpty) {
      return Center(child: Text(str.packAdminEmpty));
    }
    final scheme = Theme.of(context).colorScheme;
    if (window == WindowSize.mobile) {
      return _quoteList(str, tt, quotes, null);
    }
    // Tablet/desktop: list or table on one side, live details on the other.
    final detailsWidth = window == WindowSize.desktop ? 340.0 : 320.0;
    return AdawyContentWidth(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: window == WindowSize.desktop
                ? _quoteTable(str, tt, scheme, quotes)
                : _quoteList(str, tt, quotes, scheme.secondary),
          ),
          VerticalDivider(width: 1, color: scheme.outlineVariant),
          SizedBox(
            width: detailsWidth,
            child: AdminQuoteDetailsPanel(
              quote: _selected,
              str: str,
              onCopy: _copy,
            ),
          ),
        ],
      ),
    );
  }

  Widget _quoteList(
    AppStrings str,
    TextTheme tt,
    List<PackAdminQuote> quotes,
    Color? selectedColor,
  ) {
    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: quotes.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (_, i) {
        final q = quotes[i];
        return GlassCard(
          onTap: () => _onSelect(q),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              if (selectedColor != null)
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: 8),
                  child: Icon(
                    q == _selected
                        ? Icons.check_circle_rounded
                        : Icons.radio_button_unchecked_rounded,
                    size: 18,
                    color: q == _selected
                        ? selectedColor
                        : Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      q.reference,
                      style: tt.titleSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(q.fullName, style: tt.bodySmall),
                  ],
                ),
              ),
              Text(formatQuoteDate(q.createdAt), style: tt.bodySmall),
            ],
          ),
        );
      },
    );
  }

  /// Desktop table — scannable columns, tap a row to load its details in
  /// the side panel.
  Widget _quoteTable(
    AppStrings str,
    TextTheme tt,
    ColorScheme scheme,
    List<PackAdminQuote> quotes,
  ) {
    TextStyle headerStyle = tt.labelMedium!.copyWith(
      color: scheme.onSurfaceVariant,
    );
    // 6.6: truly lazy — the old SingleChildScrollView laid out all 100 rows
    // up front; the viewport (bounded by the Scaffold body) now builds only
    // visible AdminQuoteRows.
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: scheme.surfaceContainerLowest,
              border: Border(bottom: BorderSide(color: scheme.outlineVariant)),
            ),
            child: Row(
              children: [
                Expanded(
                  flex: 3,
                  child: Text(str.packAdminColRef, style: headerStyle),
                ),
                Expanded(
                  flex: 4,
                  child: Text(str.packAdminColName, style: headerStyle),
                ),
                Expanded(
                  flex: 2,
                  child: Text(str.packAdminColProduct, style: headerStyle),
                ),
                Expanded(
                  flex: 3,
                  child: Text(str.packAdminColDate, style: headerStyle),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView.builder(
              itemCount: quotes.length,
              itemBuilder: (context, i) {
                final q = quotes[i];
                return AdminQuoteRow(
                  quote: q,
                  selected: q == _selected,
                  date: formatQuoteDate(q.createdAt),
                  onTap: () => _onSelect(q),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  void _onSelect(PackAdminQuote q) {
    final window = AppBreakpoints.windowOf(MediaQuery.sizeOf(context).width);
    if (window == WindowSize.mobile) {
      _openDetails(q);
      return;
    }
    setState(() => _selected = q);
  }

  void _openDetails(PackAdminQuote q) {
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
            AdminQuoteCopyActions(quote: q, str: str, onCopy: _copy),
          ],
        ),
      ),
    );
  }
}
