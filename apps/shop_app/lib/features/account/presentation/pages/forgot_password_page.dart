import 'dart:async';

import 'package:adawy_auth/adawy_auth.dart';
import 'package:adawy_l10n/l10n_x.dart';
import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:shop_app/injection.dart';

/// AUTH-CYCLE G3: the full forgot-password flow — email → 6-digit code →
/// new password — as ONE page with local step state (no pushed sub-routes).
///
/// The verify step persists the session DIRECTLY (a verified reset code IS
/// server auth — the owner-ratified bypass class), so after
/// [AuthRepository.completePasswordReset] the user is already signed in:
/// the page re-runs [AuthCubit.restore()] and the router gate (router.dart)
/// redirects home with go-semantics — Back can never return to /login.
/// Resend is throttled client-side (60s countdown, button disabled during
/// it). Every failure surfaces through the stable [AuthErrorCode] → localized
/// authError mapping; backend text never reaches the UI.
class ForgotPasswordPage extends StatefulWidget {
  const ForgotPasswordPage({super.key});

  @override
  State<ForgotPasswordPage> createState() => _ForgotPasswordPageState();
}

class _ForgotPasswordPageState extends State<ForgotPasswordPage> {
  static const _resendCooldown = Duration(seconds: 60);
  static final _emailShape = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  final _email = TextEditingController();
  final _code = TextEditingController();
  final _pass = TextEditingController();
  final _confirm = TextEditingController();
  int _step = 0;
  bool _busy = false;
  int _resendLeft = 0;
  Timer? _resendTimer;

  /// ACCOUNT-FULL degradation seam (mirrors AccountPage._tryRepo): a
  /// composition without an [AuthRepository] in `sl` degrades to null and
  /// every action fails closed with the localized error mapping.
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
    _resendTimer?.cancel();
    _email.dispose();
    _code.dispose();
    _pass.dispose();
    _confirm.dispose();
    super.dispose();
  }

  void _snack(String message) {
    final messenger = ScaffoldMessenger.of(context);
    messenger.showSnackBar(SnackBar(content: Text(message)));
  }

  void _snackCode(AuthErrorCode code) => _snack(context.str.authError(code));

  void _startResendCooldown() {
    _resendTimer?.cancel();
    setState(() => _resendLeft = _resendCooldown.inSeconds);
    _resendTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      setState(() => _resendLeft -= 1);
      if (_resendLeft <= 0) timer.cancel();
    });
  }

  /// Step 1 (and resend): the email-OTP send. One stable failure for every
  /// backend rejection (otpSendFailed) — the page also pre-checks the email
  /// shape client-side so a typo never burns a send.
  Future<void> _sendCode() async {
    final repo = _repo;
    if (repo == null || _busy) return;
    if (!_emailShape.hasMatch(_email.text.trim())) {
      _snack(context.str.invalidEmail);
      return;
    }
    setState(() => _busy = true);
    final r = await repo.requestPasswordReset(_email.text);
    if (!mounted) return;
    setState(() => _busy = false);
    r.fold(
      (f) => _snackCode(f.code ?? AuthErrorCode.otpSendFailed),
      (_) {
        setState(() => _step = 1);
        _startResendCooldown();
      },
    );
  }

  /// Step 2: verify the emailed code — the session lands persisted HERE, so
  /// a wrong/expired code is the ONLY failure the user can hit (otpInvalid).
  Future<void> _verifyCode() async {
    final repo = _repo;
    if (repo == null || _busy) return;
    setState(() => _busy = true);
    final r = await repo.verifyPasswordResetCode(
      _email.text.trim(),
      _code.text.trim(),
    );
    if (!mounted) return;
    setState(() => _busy = false);
    r.fold(
      (f) => _snackCode(f.code ?? AuthErrorCode.otpInvalid),
      (_) => setState(() => _step = 2),
    );
  }

  /// Step 3: the password change itself (min-length guarded client-side,
  /// mirroring the account page's rule; the repo guards only the empty case).
  Future<void> _completeReset() async {
    final repo = _repo;
    if (repo == null || _busy) return;
    final str = context.str;
    if (_pass.text.length < 6) {
      _snack(str.passwordTooShort);
      return;
    }
    if (_confirm.text != _pass.text) {
      _snack(str.passwordMismatch);
      return;
    }
    setState(() => _busy = true);
    final r = await repo.completePasswordReset(_pass.text);
    if (!mounted) return;
    setState(() => _busy = false);
    r.fold(
      (f) => _snackCode(f.code ?? AuthErrorCode.accountUpdateFailed),
      (_) {
        _snack(str.changePasswordSuccess);
        // Session was persisted at the verify step — the cubit re-reads
        // storage and emits authenticated; the router gate lands /home
        // (go-semantics replacement: Back cannot return to /login).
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
      appBar: AdawyAppBar(title: str.forgotPasswordTitle),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.xl),
          children: [
            GlassCard(
              highlight: true,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: switch (_step) {
                  0 => _emailStep(str, scheme, tt),
                  1 => _codeStep(str, scheme, tt),
                  _ => _newPasswordStep(str, scheme, tt),
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _emailStep(AppStrings str, ColorScheme scheme, TextTheme tt) => [
    Text(str.forgotPasswordTitle, style: tt.titleMedium),
    const SizedBox(height: AppSpacing.xs),
    Text(
      str.forgotPasswordEmailHint,
      style: tt.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
    ),
    const SizedBox(height: AppSpacing.lg),
    TextField(
      controller: _email,
      keyboardType: TextInputType.emailAddress,
      textInputAction: TextInputAction.done,
      onSubmitted: (_) => _sendCode(),
      decoration: InputDecoration(
        labelText: str.email,
        prefixIcon: const Icon(Icons.mail_rounded),
      ),
    ),
    const SizedBox(height: AppSpacing.lg),
    FilledButton(
      onPressed: _busy ? null : _sendCode,
      child: _busy
          ? const SizedBox(
              height: 20,
              width: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : Text(str.sendCode),
    ),
  ];

  List<Widget> _codeStep(AppStrings str, ColorScheme scheme, TextTheme tt) => [
    Text(str.forgotPasswordTitle, style: tt.titleMedium),
    const SizedBox(height: AppSpacing.lg),
    TextField(
      controller: _code,
      keyboardType: TextInputType.number,
      textInputAction: TextInputAction.done,
      onSubmitted: (_) => _verifyCode(),
      decoration: InputDecoration(
        labelText: str.resetCodeHint,
        prefixIcon: const Icon(Icons.password_rounded),
      ),
    ),
    const SizedBox(height: AppSpacing.lg),
    FilledButton(
      onPressed: _busy ? null : _verifyCode,
      child: _busy
          ? const SizedBox(
              height: 20,
              width: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : Text(str.verifyCode),
    ),
    // Resend: throttled client-side — the button stays disabled for the
    // whole 60s window and its label counts down.
    TextButton(
      onPressed: _busy || _resendLeft > 0 ? null : _sendCode,
      child: Text(
        _resendLeft > 0 ? str.resendIn(_resendLeft) : str.resendCode,
      ),
    ),
  ];

  List<Widget> _newPasswordStep(AppStrings str, ColorScheme scheme, TextTheme tt) => [
    Text(str.newPasswordTitle, style: tt.titleMedium),
    const SizedBox(height: AppSpacing.lg),
    TextField(
      controller: _pass,
      obscureText: true,
      textInputAction: TextInputAction.next,
      decoration: InputDecoration(
        labelText: str.newPassword,
        prefixIcon: const Icon(Icons.lock_rounded),
      ),
    ),
    const SizedBox(height: AppSpacing.md),
    TextField(
      controller: _confirm,
      obscureText: true,
      textInputAction: TextInputAction.done,
      onSubmitted: (_) => _completeReset(),
      decoration: InputDecoration(
        labelText: str.confirmPassword,
        prefixIcon: const Icon(Icons.lock_rounded),
      ),
    ),
    const SizedBox(height: AppSpacing.lg),
    FilledButton(
      onPressed: _busy ? null : _completeReset,
      child: _busy
          ? const SizedBox(
              height: 20,
              width: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : Text(str.changePasswordSave),
    ),
  ];
}
