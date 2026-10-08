import 'package:adawy_auth/adawy_auth.dart';
import 'package:adawy_l10n/l10n_x.dart';
import 'package:flutter/material.dart';

/// ACCOUNT-FULL (2026-10-07): the account hub's dialogs — split out of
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
/// matching — mirroring the sign-up rules) is expressed ONLY through the
/// disabled save CTA: no validation-copy getters exist and inventing labels
/// is banned.
Future<bool?> showChangePasswordDialog(
  BuildContext context, {
  required Future<AuthFailure?> Function(String newPassword) onSave,
}) => showDialog<bool>(
  context: context,
  builder: (_) => _ChangePasswordDialog(onSave: onSave),
);

/// Sign-out confirmation. Resolves true only on the confirm action — the
/// cancel TextButton and a barrier dismissal both resolve false (silent).
Future<bool> showSignOutConfirmDialog(BuildContext context) async =>
    await showDialog<bool>(
      context: context,
      builder: (_) => const _SignOutConfirmDialog(),
    ) ??
    false;

/// Shared result plumbing for the two saving dialogs: shows the outcome
/// snackbar (success copy, or the localized stable failure) and pops with
/// the success flag.
Future<void> _finishSave(
  BuildContext context,
  AuthFailure? failure, {
  required String successText,
}) async {
  // REVIEW-FIX (F9): the mounted guard comes FIRST — context.str reads a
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
      title: Text(str.editName),
      content: TextField(
        controller: _nameCtrl,
        decoration: InputDecoration(labelText: str.displayName),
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
            // Empty names fail closed client-side (the repo's empty-update
            // guard) — the disabled CTA mirrors that rule in the dialog.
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
      title: Text(str.changePassword),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _newCtrl,
            decoration: InputDecoration(labelText: str.newPassword),
            obscureText: true,
            enabled: !_saving,
          ),
          TextField(
            controller: _confirmCtrl,
            decoration: InputDecoration(labelText: str.confirmPassword),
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
      title: Text(str.signOutConfirmTitle),
      content: Text(str.signOutConfirmBody),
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
          child: Text(str.signOutConfirmAction),
        ),
      ],
    );
  }
}
