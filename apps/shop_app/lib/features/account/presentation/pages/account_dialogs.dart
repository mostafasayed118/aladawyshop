import 'package:adawy_auth/adawy_auth.dart';
import 'package:adawy_l10n/l10n_x.dart';
import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';

import 'package:shop_app/shared/shop_identity.dart';
import 'package:shop_app/shared/theme/shop_identity_theme.dart';
import 'package:shop_app/shared/theme/shop_identity_tokens.dart';

/// SHOP-W4B6 identity gate — canonical const in shared/shop_identity.dart
/// (leaf import, drags nothing).

/// ACCOUNT-FULL (2026-10-07): the account hub's dialogs  split out of
/// account_page.dart for the 500-line cap (house rule §8). The hub owns the
/// ONE sl-guarded repository seam and hands each dialog a plain [onSave]
/// callback (null result = success, [AuthFailure] = the stable token to
/// localize), so no dialog ever touches `sl<>` directly.
///
/// Controllers live in the dialog's own State and are disposed there (the
/// house bottom-sheet lesson: the caller's try/finally disposal races the
/// pop animation while the exiting TextFields still hold them).

/// Edit display-name: one field pre-filled with the current name. Resolves
/// `true` only when the save SUCCEEDED (the hub refreshes the profile on
/// true); a failed save closes the dialog with its failure snackbar shown,
/// a dismissed dialog resolves null silently.
Future<bool?> showEditNameDialog(
  BuildContext context, {
  required String? initial,
  required Future<AuthFailure?> Function(String name) onSave,
}) => showDialog<bool>(
  context: context,
  builder: (_) => _EditNameDialog(initial: initial, onSave: onSave),
);

/// Change password: new + confirm fields. Local validity (non-empty, >= 6,
/// matching  mirroring the sign-up rules) is expressed ONLY through the
/// disabled save CTA: no validation-copy getters exist and inventing labels
/// is banned.
Future<bool?> showChangePasswordDialog(
  BuildContext context, {
  required Future<AuthFailure?> Function(String newPassword) onSave,
}) => showDialog<bool>(
  context: context,
  builder: (_) => _ChangePasswordDialog(onSave: onSave),
);

/// Sign-out confirmation. Resolves true only on the confirm action  the
/// cancel TextButton and a barrier dismissal both resolve false (silent).
Future<bool> showSignOutConfirmDialog(BuildContext context) async =>
    await showDialog<bool>(
      context: context,
      builder: (_) => const _SignOutConfirmDialog(),
    ) ??
    false;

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
        } catch (_) {}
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

// ── SHOP-W4B6: identity helpers (SHOP_IDENTITY=true only) ──────────────────
// §7.4/§8 theme contract restated per-widget so the dialogs keep their
// identity geometry in non-theme harnesses too: square 44 px fields with the
// 1 px lineControl border (2 px ink focus) and square 44 px buttons. Flag
// OFF every helper returns its input untouched (byte-identical).
InputDecoration _identityFieldDeco(BuildContext context, InputDecoration base) {
  if (!shopIdentity) return base;
  final c = ShopSurface.of(context);
  OutlineInputBorder edge(Color color, double width) => OutlineInputBorder(
    borderRadius: BorderRadius.zero,
    borderSide: BorderSide(color: color, width: width),
  );
  return base.copyWith(
    constraints: const BoxConstraints(minHeight: ShopSize.touchTarget),
    border: edge(c.lineControl, 1),
    enabledBorder: edge(c.lineControl, 1),
    focusedBorder: edge(c.ink, 2),
  );
}

ButtonStyle? _identityButtonStyle() => shopIdentity
    ? FilledButton.styleFrom(
        minimumSize: const Size(0, ShopSize.touchTarget),
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
      )
    : null;

/// §8 theme contract: square dialog with the 1 px lineStrong border.
/// Flag OFF = null (today's M3 default shape untouched).
RoundedRectangleBorder? _identityDialogShape(BuildContext context) =>
    shopIdentity
    ? RoundedRectangleBorder(
        borderRadius: BorderRadius.zero,
        side: BorderSide(color: ShopSurface.of(context).lineStrong),
      )
    : null;

/// Shared result plumbing for the two saving dialogs: shows the outcome
/// snackbar (success copy, or the localized stable failure) and pops with
/// the success flag.
Future<void> _finishSave(
  BuildContext context,
  AuthFailure? failure, {
  required String successText,
}) async {
  // REVIEW-FIX (F9): the mounted guard comes FIRST  context.str reads a
  // defunct Element's dependencies when the dialog unmounted mid-save.
  if (!context.mounted) return;
  final str = context.str;
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(
        failure == null
            ? successText
            : str.authError(failure.code ?? AuthErrorCode.accountUpdateFailed),
      ),
    ),
  );
  Navigator.of(context).pop(failure == null);
}

class _EditNameDialog extends StatefulWidget {
  final String? initial;
  final Future<AuthFailure?> Function(String name) onSave;

  const _EditNameDialog({required this.initial, required this.onSave});

  @override
  State<_EditNameDialog> createState() => _EditNameDialogState();
}

class _EditNameDialogState extends State<_EditNameDialog> {
  late final TextEditingController _nameCtrl;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.initial ?? '');
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    final failure = await widget.onSave(_nameCtrl.text);
    if (!mounted) return;
    await _finishSave(
      context,
      failure,
      successText: context.str.nameSaved,
    );
  }

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    return AlertDialog(
      // SHOP-W4B6: identity branch only  square + 1 px lineStrong border.
      shape: _identityDialogShape(context),
      title: Text(str.editName),
      content: TextField(
        controller: _nameCtrl,
        decoration: _identityFieldDeco(
          context,
          InputDecoration(labelText: str.displayName),
        ),
        maxLength: 120,
        enabled: !_saving,
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
          child: Text(str.cancel),
        ),
        ValueListenableBuilder<TextEditingValue>(
          valueListenable: _nameCtrl,
          builder: (_, value, _) => FilledButton(
            style: _identityButtonStyle(),
            // Empty names fail closed client-side (the repo's empty-update
            // guard)  the disabled CTA mirrors that rule in the dialog.
            onPressed: _saving || value.text.trim().isEmpty ? null : _save,
            child: Text(str.passkeyRenameSave),
          ),
        ),
      ],
    );
  }
}

class _ChangePasswordDialog extends StatefulWidget {
  final Future<AuthFailure?> Function(String newPassword) onSave;

  const _ChangePasswordDialog({required this.onSave});

  @override
  State<_ChangePasswordDialog> createState() => _ChangePasswordDialogState();
}

class _ChangePasswordDialogState extends State<_ChangePasswordDialog> {
  late final TextEditingController _newCtrl;
  late final TextEditingController _confirmCtrl;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _newCtrl = TextEditingController();
    _confirmCtrl = TextEditingController();
  }

  @override
  void dispose() {
    _newCtrl.dispose();
    _confirmCtrl.dispose();
    super.dispose();
  }

  /// Mirrors the sign-up rules: non-empty + >= 6 + matching confirm. The
  /// disabled CTA IS the validation surface (no validation-copy getters).
  bool get _valid =>
      _newCtrl.text.isNotEmpty &&
      _newCtrl.text.length >= 6 &&
      _newCtrl.text == _confirmCtrl.text;

  Future<void> _save() async {
    setState(() => _saving = true);
    final failure = await widget.onSave(_newCtrl.text);
    if (!mounted) return;
    await _finishSave(
      context,
      failure,
      successText: context.str.changePasswordSuccess,
    );
  }

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    return AlertDialog(
      // SHOP-W4B6: identity branch only  square + 1 px lineStrong border.
      shape: _identityDialogShape(context),
      title: Text(str.changePassword),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _newCtrl,
            decoration: _identityFieldDeco(
              context,
              InputDecoration(labelText: str.newPassword),
            ),
            obscureText: true,
            enabled: !_saving,
          ),
          TextField(
            controller: _confirmCtrl,
            decoration: _identityFieldDeco(
              context,
              InputDecoration(labelText: str.confirmPassword),
            ),
            obscureText: true,
            enabled: !_saving,
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
          child: Text(str.cancel),
        ),
        AnimatedBuilder(
          animation: Listenable.merge([_newCtrl, _confirmCtrl]),
          builder: (_, _) => FilledButton(
            style: _identityButtonStyle(),
            onPressed: _saving || !_valid ? null : _save,
            child: Text(str.changePasswordSave),
          ),
        ),
      ],
    );
  }
}

class _SignOutConfirmDialog extends StatelessWidget {
  const _SignOutConfirmDialog();

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    final scheme = Theme.of(context).colorScheme;
    return AlertDialog(
      // SHOP-W4B6: identity branch only  square + 1 px lineStrong border.
      shape: _identityDialogShape(context),
      title: Text(str.signOutConfirmTitle),
      content: Text(str.signOutConfirmBody),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(str.cancel),
        ),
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
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(str.signOutConfirmAction),
        ),
      ],
    );
  }
}
