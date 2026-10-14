import 'dart:async';

import 'package:adawy_l10n/l10n_x.dart';
import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../auth_error_l10n.dart';
import '../cubit/auth_cubit.dart';

/// Layer 1: password gate.
///
/// Navigation out is app-owned: [onOtpRequired] must `push` the OTP layer
/// (push keeps Back working between layers, per HARD RULES).
class LoginPage extends StatefulWidget {
  final VoidCallback onOtpRequired;
  final String initialEmail;
  final String initialPassword;

  /// REVIEW-FIX (F1): app-owned navigation out on passkey success  the
  /// passkey grant lands a FULL session with no intermediate layer, so the
  /// router must `go` home itself (mirrors BiometricPage.onAuthenticated).
  /// Null (group/legacy callers) = no navigation on success, zero break.
  final void Function()? onAuthenticated;

  /// AUTH-CYCLE Task C (2026-10-08): app-owned self-service links (forgot
  /// password / self sign-up). Null (default) = the link never renders —
  /// every existing composition (group, frozen tests) sees zero change.
  final VoidCallback? onForgotPassword;
  final VoidCallback? onSignUp;

  /// SHOP-BRAND: caller-owned brand voice. [brandTitle] replaces the header
  /// name (null = [AppStrings.brandName]); [brandMarkDark]/[brandMarkLight]
  /// are app-bundled asset paths for the logo mark per brightness (the
  /// package never imports app assets  a missing/unbundled path falls back
  /// to the drawn AdawyLogo tile, so tests and asset-less callers are safe).
  /// Null (default) = today's group brand everywhere, zero change.
  final String? brandTitle;
  final String? brandMarkDark;
  final String? brandMarkLight;

  const LoginPage({
    super.key,
    required this.onOtpRequired,
    this.initialEmail = '',
    this.initialPassword = '',
    this.onAuthenticated,
    this.onForgotPassword,
    this.onSignUp,
    this.brandTitle,
    this.brandMarkDark,
    this.brandMarkLight,
  });
  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  late final _email = TextEditingController(text: widget.initialEmail);
  late final _pass = TextEditingController(text: widget.initialPassword);
  bool _obscure = true;

  @override
  void initState() {
    super.initState();
    // PASSKEY-AUTH: probe device support ONCE per mount  fire-and-forget
    // (the result lands as a state field, never a build dependency). A fake
    // seam (tests) and desktop builds report false, so the frozen harnesses
    // never see the passkey entry.
    unawaited(context.read<AuthCubit>().checkPasskeySupport());
  }

  @override
  void dispose() {
    _email.dispose();
    _pass.dispose();
    super.dispose();
  }

  /// E2: the single guarded submit for BOTH the keyboard Done action and
  /// the CTA — a loading cubit or an in-flight passkey ceremony swallows
  /// the submit, so a double-tap/double-Done can never start a second
  /// login while one is running.
  void _guardedLogin() {
    final cubit = context.read<AuthCubit>();
    final s = cubit.state;
    if (s.status == AuthStatus.loading || s.passkeyInFlight) return;
    cubit.login(_email.text, _pass.text);
  }

  /// SHOP-BRAND mark resolver  brightness picks the caller asset; any null
  /// or unloadable path falls back to the drawn tile (same voice as the bar).
  Widget _brandMark(double size) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final asset = dark ? widget.brandMarkDark : widget.brandMarkLight;
    if (asset == null || asset.isEmpty) return AdawyLogo(size: size);
    return Image.asset(
      asset,
      width: size,
      height: size,
      fit: BoxFit.contain,
      errorBuilder: (_, _, _) => AdawyLogo(size: size),
    );
  }

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    final scheme = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AdawyAppBar(
        title: str.loginTitle,
        showBack: false,
        mark: _brandMark(30),
      ),
      body: BlocListener<AuthCubit, AuthState>(
        listener: (_, s) {
          if (s.status == AuthStatus.otpRequired) widget.onOtpRequired();
          // REVIEW-FIX (F1): passkey success bypasses the OTP/pattern/
          // biometric layers  navigation out is the app's callback here.
          if (s.status == AuthStatus.authenticated) {
            widget.onAuthenticated?.call();
          }
          if (s.status == AuthStatus.error) {
            // REVIEW-FIX (F6): a user-cancelled ceremony is a SILENT
            // bail-out (the account page's semantics)  no error snackbar;
            // every other code keeps the existing feedback.
            if (s.code == AuthErrorCode.passkeyCancelled) return;
            // TASK T4: code-less error emits (defensive) fall back to the
            // generic code  the SnackBar never dereferences a null code.
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  str.authError(s.code ?? AuthErrorCode.networkFallback),
                ),
              ),
            );
          }
        },
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.xl),
          children: [
            Column(
              children: [
                _brandMark(54),
                const SizedBox(height: AppSpacing.md),
                Text(
                  widget.brandTitle ?? str.brandName,
                  style: tt.titleMedium?.copyWith(letterSpacing: 2.2),
                ),
                Text(
                  str.brandTagline,
                  style: tt.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                ),
              ],
            ).animate().fadeIn(duration: 450.ms).slideY(begin: -0.08, end: 0),
            const SizedBox(height: AppSpacing.xl),
            GlassCard(
              highlight: true,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(str.loginTitle, style: tt.titleMedium),
                  const SizedBox(height: AppSpacing.lg),
                  TextField(
                    controller: _email,
                    keyboardType: TextInputType.emailAddress,
                    textInputAction: TextInputAction.next,
                    decoration: InputDecoration(
                      labelText: str.email,
                      prefixIcon: const Icon(Icons.mail_rounded),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  TextField(
                    controller: _pass,
                    obscureText: _obscure,
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) => _guardedLogin(),
                    decoration: InputDecoration(
                      labelText: str.password,
                      prefixIcon: const Icon(Icons.lock_rounded),
                      suffixIcon: IconButton(
                        tooltip: str.passwordToggle,
                        icon: Icon(
                          _obscure
                              ? Icons.visibility_rounded
                              : Icons.visibility_off_rounded,
                        ),
                        onPressed: () => setState(() => _obscure = !_obscure),
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  // P3: ONE builder on the cubit for both buttons (was two
                  // builders rebuilding the same state twice per emit).
                  // Same widgets, same conditions, same order — pixels only.
                  BlocBuilder<AuthCubit, AuthState>(
                    builder: (_, s) => Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        FilledButton(
                          // REVIEW-FIX (F7): a running passkey ceremony also
                          // disables the password CTA (both ends of the gate).
                          onPressed: s.status == AuthStatus.loading ||
                                  s.passkeyInFlight
                              ? null
                              : _guardedLogin,
                          child: s.status == AuthStatus.loading
                              ? const SizedBox(
                                  height: 20,
                                  width: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : Text(str.loginCta),
                        ),
                        // PASSKEY-AUTH: the ADDITIONAL (owner-ratified)
                        // sign-in grant under the password CTA. Rendered ONLY
                        // when the device seam reported support (initState
                        // probe); a running ceremony disables it  double-tap
                        // cannot start a second WebAuthn ceremony. The padding
                        // lives INSIDE the conditional so the unsupported
                        // case changes nothing.
                        if (s.passkeySupported)
                          Padding(
                            padding: const EdgeInsets.only(top: AppSpacing.md),
                            child: OutlinedButton.icon(
                              onPressed: s.passkeyInFlight
                                  ? null
                                  : () => context
                                        .read<AuthCubit>()
                                        .signInWithPasskey(),
                              icon: const Icon(Icons.fingerprint_rounded),
                              label: Text(str.authPasskeySignIn),
                            ),
                          )
                        else
                          const SizedBox.shrink(),
                      ],
                    ),
                  ),
                  // AUTH-CYCLE Task C: the secondary flows row  rendered
                  // only when the app passes the callbacks (padding lives
                  // INSIDE the conditional, same idiom as the passkey entry
                  // above, so legacy compositions change nothing).
                  if (widget.onForgotPassword != null ||
                      widget.onSignUp != null)
                    Padding(
                      padding: const EdgeInsets.only(top: AppSpacing.md),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          if (widget.onForgotPassword != null)
                            TextButton(
                              onPressed: widget.onForgotPassword,
                              child: Text(str.forgotPassword),
                            ),
                          if (widget.onSignUp != null)
                            TextButton(
                              onPressed: widget.onSignUp,
                              child: Text(str.groupAuthCreateAccountCta),
                            ),
                        ],
                      ),
                    ),
                ],
              ),
            ).animate().fadeIn(delay: 120.ms).slideY(begin: 0.08, end: 0),
            const SizedBox(height: AppSpacing.md),
            // Hint renders the injected credentials (AuthConfig is the single
            // source of truth). Hidden when the app injects none (production).
            if (widget.initialEmail.isNotEmpty)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerHighest.withValues(alpha: 0.55),
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  border: Border.all(color: scheme.outlineVariant),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.info_outline_rounded,
                      size: 16,
                      color: scheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        str.demoHint(
                          widget.initialEmail,
                          widget.initialPassword,
                        ),
                        textAlign: TextAlign.center,
                        style: tt.labelSmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
              ).animate().fadeIn(delay: 220.ms),
          ],
        ),
      ),
    );
  }
}
