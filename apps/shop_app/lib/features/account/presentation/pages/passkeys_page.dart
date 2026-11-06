import 'dart:async';

import 'package:adawy_auth/adawy_auth.dart';
import 'package:adawy_core/adawy_core.dart';
import 'package:adawy_l10n/l10n_x.dart';
import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import 'package:shop_app/features/account/presentation/cubit/passkeys_cubit.dart';
import 'package:shop_app/shared/widgets/shop_brand_mark.dart';

/// ACCOUNT-FULL (2026-10-07): the enrolled-credentials management page —
/// a TOP-LEVEL pushed route (`/account/passkeys`, full-screen like
/// /notifications; the shop router carries no _pushTransition helper, the
/// plain builder mirrors that route). The [PasskeysCubit] is page-scoped
/// (created per push by the router, house §4.9) and drives everything:
/// rename/delete speak through it; success/failure feedback lands as
/// snackbars from THIS page's listener, user-cancelled dialogs stay silent.

/// Rename dialog  one field, local rule: trimmed non-empty + <= 120 chars
/// (mirrors the spec's client-side cap). The disabled CTA is the validation
/// surface (no validation-copy getters exist).
Future<void> showRenamePasskeyDialog(
  BuildContext context, {
  required String initial,
  required ValueChanged<String> onRename,
}) => showDialog<void>(
  context: context,
  builder: (_) => _RenamePasskeyDialog(initial: initial, onRename: onRename),
);

class PasskeysPage extends StatelessWidget {
  const PasskeysPage({super.key});

  void _feedbackSnackBar(BuildContext context, String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _rename(BuildContext context, PasskeyInfo passkey) async {
    final cubit = context.read<PasskeysCubit>();
    await showRenamePasskeyDialog(
      context,
      initial: passkey.friendlyName ?? '',
      // Fire the cubit and close  the in-flight/done/failure feedback is
      // the page listener's job (dialog-cancelled = silent by design).
      onRename: (name) => cubit.rename(passkey.id, name),
    );
  }

  Future<void> _delete(BuildContext context, PasskeyInfo passkey) async {
    final cubit = context.read<PasskeysCubit>();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => _DeletePasskeyDialog(
        // Spec: deleting the LAST passkey disables passkey sign-in until a
        // re-register (GoTrue documented)  the confirm carries the warning.
        isLast: cubit.state.passkeys.length == 1,
      ),
    );
    if (confirmed != true) return; // user-cancelled  silent
    unawaited(cubit.delete(passkey.id));
  }

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AdawyAppBar(
        title: str.myPasskeys,
        mark: const ShopBrandMark(variant: ShopBrandMarkVariant.onDark),
      ),
      body: AdawyContentWidth(
        child: BlocConsumer<PasskeysCubit, PasskeysState>(
          listenWhen: (prev, cur) =>
              prev.feedback != cur.feedback ||
              prev.actionFailed != cur.actionFailed,
          listener: (context, state) {
            if (state.actionFailed) {
              _feedbackSnackBar(
                context,
                context.str.authError(AuthErrorCode.accountUpdateFailed),
              );
            } else if (state.feedback == PasskeyFeedback.renamed) {
              _feedbackSnackBar(context, context.str.passkeyRenamed);
            } else if (state.feedback == PasskeyFeedback.deleted) {
              _feedbackSnackBar(context, context.str.passkeyDeleted);
            }
          },
          builder: (context, state) => switch (state.status) {
            PasskeysStatus.loading => const AdawyLoadingView(),
            // The initial fetch failed  the stable load-failure copy, no
            // retry loop (a re-entry re-loads).
            PasskeysStatus.error => AdawyStatusView(
              failureText: context.str.accountLoadFailed,
              failureStyle: Theme.of(context).textTheme.bodyLarge,
            ),
            _ =>
              state.passkeys.isEmpty
                  ? AdawyEmptyState(
                      // Empty-state choice: the house empty-state pattern with a
                      // pop-back CTA (existing `back` getter)  richer than a
                      // bare message, still zero new strings.
                      icon: Icons.fingerprint_rounded,
                      title: str.myPasskeys,
                      actionLabel: str.back,
                      onAction: () => context.pop(),
                    )
                  : ListView.builder(
                      itemCount: state.passkeys.length,
                      itemBuilder: (context, i) => _passkeyTile(
                        context,
                        scheme,
                        state.passkeys[i],
                        state,
                      ),
                    ),
          },
        ),
      ),
    );
  }

  Widget _passkeyTile(
    BuildContext context,
    ColorScheme scheme,
    PasskeyInfo passkey,
    PasskeysState state,
  ) {
    final str = context.str;
    // REVIEW-FIX (F3): the gate is PAGE-WIDE  while ANY action is in
    // flight every tile's menu is disabled (a second rename/delete racing
    // the first would interleave list re-reads), the per-tile inFlightId
    // still keys which tile shows as busy.
    final name = passkey.friendlyName;
    final title = name != null && name.isNotEmpty
        ? name
        // Spec fallback: an unnamed credential shows its id prefix (8).
        : passkey.id.length > 8
        ? passkey.id.substring(0, 8)
        : passkey.id;
    final lastUsed = passkey.lastUsedAt;
    return ListTile(
      leading: Icon(Icons.fingerprint_rounded, color: scheme.primary),
      title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text(
        lastUsed == null
            ? str.passkeyNeverUsed
            // d/M/y  the shared core preset (IMP-5c; was inline).
            : '${str.passkeyLastUsed} ${formatDateDmy(lastUsed)}',
      ),
      // REVIEW-FIX (F3): disabled while ANY action is in flight (was:
      // only the in-flight tile's own menu).
      trailing: PopupMenuButton<String>(
        enabled: state.inFlightId == null,
        onSelected: (value) {
          if (value == 'rename') {
            unawaited(_rename(context, passkey));
          } else if (value == 'delete') {
            unawaited(_delete(context, passkey));
          }
        },
        itemBuilder: (_) => [
          PopupMenuItem(value: 'rename', child: Text(str.passkeyRename)),
          PopupMenuItem(value: 'delete', child: Text(str.passkeyDelete)),
        ],
      ),
    );
  }
}

/// Rename dialog  one field, local rule: trimmed non-empty + <= 120 chars
/// (mirrors the spec's client-side cap). The disabled CTA is the validation
/// surface (no validation-copy getters exist).
class _RenamePasskeyDialog extends StatefulWidget {
  final String initial;
  final ValueChanged<String> onRename;

  const _RenamePasskeyDialog({required this.initial, required this.onRename});

  @override
  State<_RenamePasskeyDialog> createState() => _RenamePasskeyDialogState();
}

class _RenamePasskeyDialogState extends State<_RenamePasskeyDialog> {
  late final TextEditingController _nameCtrl;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.initial);
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    return AlertDialog(
      title: Text(str.passkeyRename),
      content: TextField(
        controller: _nameCtrl,
        maxLength: 120,
        autofocus: true,
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(str.cancel),
        ),
        ValueListenableBuilder<TextEditingValue>(
          valueListenable: _nameCtrl,
          builder: (_, value, _) => FilledButton(
            onPressed: value.text.trim().isEmpty || value.text.length > 120
                ? null
                : () {
                    widget.onRename(value.text.trim());
                    Navigator.of(context).pop();
                  },
            child: Text(str.passkeyRenameSave),
          ),
        ),
      ],
    );
  }
}

/// Delete confirm  the last-passkey warning joins the body when exactly
/// one credential remains (spec's dedicated warning).
class _DeletePasskeyDialog extends StatelessWidget {
  final bool isLast;

  const _DeletePasskeyDialog({required this.isLast});

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    final scheme = Theme.of(context).colorScheme;
    return AlertDialog(
      title: Text(str.passkeyDeleteConfirmTitle),
      content: Text(
        isLast
            ? '${str.passkeyDeleteConfirmBody}\n\n${str.passkeyLastWarning}'
            : str.passkeyDeleteConfirmBody,
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(str.cancel),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: scheme.error,
            foregroundColor: scheme.onError,
          ),
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(str.passkeyDelete),
        ),
      ],
    );
  }
}
