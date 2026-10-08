import 'dart:async';

import 'package:adawy_auth/adawy_auth.dart';
import 'package:adawy_l10n/l10n_x.dart';
import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import 'package:shop_app/injection.dart';

/// AUTH-CYCLE G4: self sign-up — name + email + password + confirm-password,
/// all validation client-side (email shape, >=6 password, match). On success
/// the repository persists the session DIRECTLY (auto-confirm project), so
/// the page re-runs [AuthCubit.restore()] and the router gate (router.dart)
/// redirects /sign-up → /home with go-semantics — Back can never return.
/// When the project flips OFF auto-confirm
/// ([SignUpOutcome.needsEmailConfirmation]) the card swaps to a localized
/// check-your-inbox state; there is NO deep-link verification — the user
/// confirms from the email client, then signs in normally from /login
/// (the documented posture, spec G4).
class SignUpPage extends StatefulWidget {
  const SignUpPage({super.key});

  @override
  State<SignUpPage> createState() => _SignUpPageState();
}

class _SignUpPageState extends State<SignUpPage> {
  static final _emailShape = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  final _name = TextEditingController();
  final _email = TextEditingController();
  final _pass = TextEditingController();
  final _confirm = TextEditingController();
  bool _busy = false;
  bool _obscure = true;

  /// Per-field submit validation (null = clean). Error copy comes from the
  /// AppStrings validation getters — never hardcoded.
  String? _nameError;
  String? _emailError;
  String? _passError;
  String? _confirmError;

  /// Whether the just-created account still awaits email confirmation
  /// (non-auto-confirm project) — swaps the card to the check-inbox state.
  bool _needsConfirmation = false;

  /// ACCOUNT-FULL degradation seam (mirrors AccountPage._tryRepo): a
  /// composition without an [AuthRepository] in `sl` degrades to null and
  /// the submit fails closed with the localized error mapping.
  AuthRepository? _repo;

  @override
  void initState() {
    super.initState();
    try {
      _repo = sl<AuthRepository>();
    } catch (_) {
      _repo = null;
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _pass.dispose();
    _confirm.dispose();
    super.dispose();
  }

  void _snackCode(AuthErrorCode code) {
    final messenger = ScaffoldMessenger.of(context);
    messenger.showSnackBar(
      SnackBar(content: Text(context.str.authError(code))),
    );
  }

  void _submit() {
    if (_busy) return;
    final str = context.str;
    setState(() {
      _nameError = _name.text.trim().isEmpty ? str.fieldRequired : null;
      _emailError = _emailShape.hasMatch(_email.text.trim())
          ? null
          : str.invalidEmail;
      _passError = _pass.text.length < 6 ? str.passwordTooShort : null;
      _confirmError = _confirm.text != _pass.text
          ? str.passwordMismatch
          : null;
    });
    if (_nameError != null ||
        _emailError != null ||
        _passError != null ||
        _confirmError != null) {
      return;
    }
    unawaited(_signUp());
  }

  Future<void> _signUp() async {
    final repo = _repo;
    if (repo == null) {
      _snackCode(AuthErrorCode.signupUnavailable);
      return;
    }
    setState(() => _busy = true);
    final r = await repo.signUp(
      email: _email.text.trim(),
      password: _pass.text,
      displayName: _name.text.trim(),
    );
    if (!mounted) return;
    setState(() => _busy = false);
    r.fold(
      (f) => _snackCode(f.code ?? AuthErrorCode.signupFailed),
      (outcome) {
        if (outcome.needsEmailConfirmation && !outcome.signedIn) {
          setState(() => _needsConfirmation = true);
          return;
        }
        // Session persisted by the repository — the cubit re-reads storage
        // and emits authenticated; the router gate lands /home (go-semantics
        // replacement: Back cannot return to /login).
        unawaited(context.read<AuthCubit>().restore());
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    final scheme = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AdawyAppBar(title: str.signUpAction),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.xl),
          children: [
            GlassCard(
              highlight: true,
              child: _needsConfirmation
                  ? _inboxView(str, scheme, tt)
                  : _formView(str, scheme, tt),
            ),
          ],
        ),
      ),
    );
  }

  Widget _inboxView(AppStrings str, ColorScheme scheme, TextTheme tt) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Icon(
        Icons.mark_email_unread_rounded,
        size: 56,
        color: scheme.onSurfaceVariant,
      ),
      const SizedBox(height: AppSpacing.md),
      Text(
        str.signUpCheckInbox,
        textAlign: TextAlign.center,
        style: tt.bodyMedium,
      ),
      const SizedBox(height: AppSpacing.lg),
      // go (not push): /sign-up has nothing to stack on top of — Back must
      // not return into a dead sign-up form.
      FilledButton.tonal(
        onPressed: () => context.go('/login'),
        child: Text(str.groupAuthLoginCta),
      ),
    ],
  );

  Widget _formView(AppStrings str, ColorScheme scheme, TextTheme tt) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(str.signUpAction, style: tt.titleMedium),
      const SizedBox(height: AppSpacing.lg),
      TextField(
        controller: _name,
        textInputAction: TextInputAction.next,
        decoration: InputDecoration(
          labelText: str.displayName,
          errorText: _nameError,
          prefixIcon: const Icon(Icons.person_rounded),
        ),
      ),
      const SizedBox(height: AppSpacing.md),
      TextField(
        controller: _email,
        keyboardType: TextInputType.emailAddress,
        textInputAction: TextInputAction.next,
        decoration: InputDecoration(
          labelText: str.email,
          errorText: _emailError,
          prefixIcon: const Icon(Icons.mail_rounded),
        ),
      ),
      const SizedBox(height: AppSpacing.md),
      TextField(
        controller: _pass,
        obscureText: _obscure,
        textInputAction: TextInputAction.next,
        decoration: InputDecoration(
          labelText: str.groupAuthPasswordLabel,
          errorText: _passError,
          prefixIcon: const Icon(Icons.lock_rounded),
          suffixIcon: IconButton(
            icon: Icon(
              _obscure
                  ? Icons.visibility_rounded
                  : Icons.visibility_off_rounded,
            ),
            onPressed: () => setState(() => _obscure = !_obscure),
          ),
        ),
      ),
      const SizedBox(height: AppSpacing.md),
      TextField(
        controller: _confirm,
        obscureText: true,
        textInputAction: TextInputAction.done,
        onSubmitted: (_) => _submit(),
        decoration: InputDecoration(
          labelText: str.confirmPassword,
          errorText: _confirmError,
          prefixIcon: const Icon(Icons.lock_rounded),
        ),
      ),
      const SizedBox(height: AppSpacing.lg),
      FilledButton(
        onPressed: _busy ? null : _submit,
        child: _busy
            ? const SizedBox(
                height: 20,
                width: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : Text(str.signUpAction),
      ),
    ],
  );
}
