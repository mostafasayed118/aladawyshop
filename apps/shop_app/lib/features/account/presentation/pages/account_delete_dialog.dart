part of 'account_dialogs.dart';

// ── DELETE-ACCT-1 (2026-10-14): server-side account deletion ───────────────

/// DELETE-ACCT-1 destructive account-deletion confirmation. The confirm
/// action runs [onDelete] itself (the logout-shaped cubit contract behind
/// it): failure keeps the dialog OPEN (inline localized failure line, the
/// confirm CTA re-armed for retry, cancel always safe  the session stays
/// KEPT by the cubit contract), a confirmed success pops `true`. The
/// barrier is not dismissible on purpose: a stray outside tap must never
/// orphan a destructive round-trip mid-flight  an explicit Cancel is the
/// only way out before the confirm.
Future<bool> showDeleteAccountConfirmDialog(
  BuildContext context, {
  required Future<AuthFailure?> Function() onDelete,
}) async =>
    await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _DeleteAccountConfirmDialog(onDelete: onDelete),
    ) ??
    false;

class _DeleteAccountConfirmDialog extends StatefulWidget {
  final Future<AuthFailure?> Function() onDelete;

  const _DeleteAccountConfirmDialog({required this.onDelete});

  @override
  State<_DeleteAccountConfirmDialog> createState() =>
      _DeleteAccountConfirmDialogState();
}

class _DeleteAccountConfirmDialogState
    extends State<_DeleteAccountConfirmDialog> {
  bool _deleting = false;
  AuthFailure? _failure;

  Future<void> _confirm() async {
    if (_deleting) return;
    setState(() {
      _deleting = true;
      _failure = null;
    });
    final failure = await widget.onDelete();
    if (failure == null) {
      // Success: the cubit wiped the session and emitted the signed-out
      // state; the router's initial-emit redirect owns the screen swap.
      // Pop only when the route is still alive (a hub-less harness keeps
      // this dialog mountable). Never throw across the wipe.
      if (mounted) {
        try {
          Navigator.of(context).pop(true);
        } catch (_) {
          // catch-by-design: pop after await — route may already be disposing (SW-1 2026-10-16).
        }
      }
      return;
    }
    if (!mounted) return;
    setState(() {
      _deleting = false;
      _failure = failure;
    });
  }

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    final scheme = Theme.of(context).colorScheme;
    return AlertDialog(
      // SHOP-W4B6: identity branch only  square + 1 px lineStrong border.
      shape: _identityDialogShape(context),
      title: Text(str.deleteAccountTitle),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // The explicit irreversibility copy (DELETE-ACCT-1 l10n grant).
          Text(str.deleteAccountBody),
          // Failure line only appears AFTER a failed attempt (session KEPT,
          // dialog stays open, retry re-arms).
          if (_failure != null)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.md),
              child: Text(
                str.authError(
                  _failure!.code ?? AuthErrorCode.accountDeleteFailed,
                ),
                style: TextStyle(color: scheme.error),
              ),
            ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: _deleting ? null : () => Navigator.of(context).pop(false),
          child: Text(str.cancel),
        ),
        // Destructive-red confirm (the sign-out dialog's exact red CTA
        // anatomy); while deleting it swaps to the progress copy and
        // disables BOTH actions.
        FilledButton(
          style: shopIdentity
              ? _identityButtonStyle()?.copyWith(
                  backgroundColor: WidgetStatePropertyAll(scheme.error),
                  foregroundColor: WidgetStatePropertyAll(scheme.onError),
                )
              : FilledButton.styleFrom(
                  backgroundColor: scheme.error,
                  foregroundColor: scheme.onError,
                ),
          onPressed: _deleting ? null : _confirm,
          child: Text(
            _deleting
                ? str.deleteAccountProgress
                : str.deleteAccountAction,
          ),
        ),
      ],
    );
  }
}
