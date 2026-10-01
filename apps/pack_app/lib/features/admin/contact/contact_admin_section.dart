import 'package:adawy_l10n/l10n_x.dart';
import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../presentation/admin_quote_details.dart' show formatQuoteDate;
import 'contact_admin_repository.dart';

/// Contact messages console INSIDE the admin screen (TASK CONTACT-ADMIN).
/// Reads `pack_contact_messages` with the admin's own user JWT — the same
/// session boundary as the quotes console; row access is enforced
/// server-side by the `pack_contact_admin_select` RLS policy.
///
/// Responsive (mirrors the host quotes console's window decision):
/// mobile   — card list, tap opens a details bottom sheet
/// tablet   — list + live details side panel (tap = select, no sheet)
/// desktop  — same as tablet (messages are two-line cards; the quotes
///            table stays the host screen's desktop view).
class ContactAdminSection extends StatefulWidget {
  final ContactAdminRepository repo;

  /// Fired on 401/403 — the host signs the session out and returns to the
  /// login form (same handling as a quotes read).
  final VoidCallback? onUnauthorized;

  const ContactAdminSection({
    super.key,
    required this.repo,
    this.onUnauthorized,
  });

  @override
  State<ContactAdminSection> createState() => _ContactAdminSectionState();
}

class _ContactAdminSectionState extends State<ContactAdminSection> {
  bool _loading = true;
  bool _error = false;
  List<ContactAdminMessage>? _messages;
  ContactAdminMessage? _selected;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = false;
    });
    try {
      final messages = await widget.repo.fetchMessages();
      if (!mounted) return;
      setState(() {
        _messages = messages;
        _selected = messages.isEmpty ? null : messages.first;
        _loading = false;
      });
    } on ContactAdminUnauthorized {
      // Session died (or the user is not an admin) — let the host fall
      // back to the login form; standalone (no handler) shows the error.
      if (!mounted) return;
      if (widget.onUnauthorized != null) {
        widget.onUnauthorized!();
      } else {
        setState(() {
          _error = true;
          _loading = false;
        });
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = true;
        _loading = false;
      });
    }
  }

  void _copy(String value) {
    Clipboard.setData(ClipboardData(text: value));
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(context.str.packAdminCopied)));
  }

  void _onSelect(ContactAdminMessage m) {
    final window = AppBreakpoints.windowOf(MediaQuery.sizeOf(context).width);
    if (window == WindowSize.mobile) {
      _openSheet(m);
      return;
    }
    setState(() => _selected = m);
  }

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error) return Center(child: Text(str.packAdminLoadError));
    final messages = _messages!;
    if (messages.isEmpty) {
      return Center(child: Text(str.packContactAdminEmpty));
    }
    final window = AppBreakpoints.windowOf(MediaQuery.sizeOf(context).width);
    if (window == WindowSize.mobile) {
      return _messageList(str, null);
    }
    // Tablet/desktop: list on one side, live details on the other —
    // same bones as the host quotes console.
    final scheme = Theme.of(context).colorScheme;
    final detailsWidth = window == WindowSize.desktop ? 340.0 : 320.0;
    return AdawyContentWidth(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: _messageList(str, scheme.secondary)),
          VerticalDivider(width: 1, color: scheme.outlineVariant),
          SizedBox(width: detailsWidth, child: _detailsPanel(str)),
        ],
      ),
    );
  }

  Widget _messageList(AppStrings str, Color? selectedColor) {
    final messages = _messages!;
    final tt = Theme.of(context).textTheme;
    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: messages.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (_, i) {
        final m = messages[i];
        return GlassCard(
          onTap: () => _onSelect(m),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              if (selectedColor != null)
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: 8),
                  child: Icon(
                    m == _selected
                        ? Icons.check_circle_rounded
                        : Icons.radio_button_unchecked_rounded,
                    size: 18,
                    color: m == _selected
                        ? selectedColor
                        : Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      m.ref,
                      style: tt.titleSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(m.name, style: tt.bodySmall),
                  ],
                ),
              ),
              Text(formatQuoteDate(m.createdAt), style: tt.bodySmall),
            ],
          ),
        );
      },
    );
  }

  Widget _detailsPanel(AppStrings str) {
    final tt = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final m = _selected;
    if (m == null) {
      return Center(
        child: Text(
          str.packContactAdminEmpty,
          style: tt.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
        ),
      );
    }
    return Container(
      color: scheme.surfaceContainerLowest,
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ...contactDetailChildren(m, str, tt, scheme),
              const SizedBox(height: 16),
              ContactAdminCopyActions(message: m, str: str, onCopy: _copy),
            ],
          ),
        ),
      ),
    );
  }

  void _openSheet(ContactAdminMessage m) {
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
            ...contactDetailChildren(m, str, tt, scheme),
            const SizedBox(height: 16),
            ContactAdminCopyActions(message: m, str: str, onCopy: _copy),
          ],
        ),
      ),
    );
  }
}

/// The message detail rows — shared by the mobile bottom sheet and the
/// tablet/desktop side panel (mirrors quoteDetailChildren).
List<Widget> contactDetailChildren(
  ContactAdminMessage m,
  AppStrings str,
  TextTheme tt,
  ColorScheme scheme,
) {
  return [
    Text(
      str.packContactAdminDetails,
      style: tt.titleSmall?.copyWith(color: scheme.onSurfaceVariant),
    ),
    const SizedBox(height: 4),
    Text(
      m.ref,
      style: tt.titleLarge?.copyWith(fontWeight: FontWeight.bold),
    ),
    const SizedBox(height: 4),
    Text(formatQuoteDate(m.createdAt), style: tt.bodySmall),
    const SizedBox(height: 16),
    Text(
      str.packAdminContactSection,
      style: tt.titleSmall?.copyWith(fontWeight: FontWeight.bold),
    ),
    const SizedBox(height: 8),
    _DetailRow(str, str.packContactFieldName, m.name),
    _DetailRow(str, str.packFieldEmail, m.email),
    _DetailRow(str, str.packFieldPhone, m.phone),
    const SizedBox(height: 16),
    Text(
      str.packContactAdminMessageSection,
      style: tt.titleSmall?.copyWith(fontWeight: FontWeight.bold),
    ),
    const SizedBox(height: 8),
    Text(m.message.isEmpty ? '—' : m.message, style: tt.bodyMedium),
  ];
}

/// Copy phone/email actions — shared by the mobile bottom sheet and the
/// side panel (mirrors AdminQuoteCopyActions).
class ContactAdminCopyActions extends StatelessWidget {
  final ContactAdminMessage message;
  final AppStrings str;
  final ValueChanged<String> onCopy;

  const ContactAdminCopyActions({
    super.key,
    required this.message,
    required this.str,
    required this.onCopy,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: OutlinedButton.icon(
            onPressed: () => onCopy(message.phone),
            icon: const Icon(Icons.phone_rounded, size: 18),
            label: Text(str.packAdminCopyPhone),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: OutlinedButton.icon(
            onPressed: () => onCopy(message.email),
            icon: const Icon(Icons.alternate_email_rounded, size: 18),
            label: Text(str.packAdminCopyEmail),
          ),
        ),
      ],
    );
  }
}

class _DetailRow extends StatelessWidget {
  final AppStrings str;
  final String label;
  final String? value;
  const _DetailRow(this.str, this.label, this.value);

  @override
  Widget build(BuildContext context) {
    if (value == null || value!.isEmpty) return const SizedBox.shrink();
    final tt = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 110,
            child: Text(
              label,
              style: tt.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
            ),
          ),
          Expanded(child: Text(value!, style: tt.bodyMedium)),
        ],
      ),
    );
  }
}
