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
  const LoginPage({
    super.key,
    required this.onOtpRequired,
    this.initialEmail = '',
    this.initialPassword = '',
  });
  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  late final _email = TextEditingController(text: widget.initialEmail);
  late final _pass = TextEditingController(text: widget.initialPassword);
  bool _obscure = true;

  @override
  void dispose() {
    _email.dispose();
    _pass.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    final scheme = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AdawyAppBar(title: str.loginTitle, showBack: false),
      body: BlocListener<AuthCubit, AuthState>(
        listener: (_, s) {
          if (s.status == AuthStatus.otpRequired) widget.onOtpRequired();
          if (s.status == AuthStatus.error) {
            // TASK T4: code-less error emits (defensive) fall back to the
            // generic code — the SnackBar never dereferences a null code.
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
                const AdawyLogo(size: 54),
                const SizedBox(height: AppSpacing.md),
                Text(
                  str.brandName,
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
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    str.otpSubtitle,
                    style: tt.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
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
                    onSubmitted: (_) => context.read<AuthCubit>().login(
                      _email.text,
                      _pass.text,
                    ),
                    decoration: InputDecoration(
                      labelText: str.password,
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
                  const SizedBox(height: AppSpacing.lg),
                  BlocBuilder<AuthCubit, AuthState>(
                    builder: (_, s) => FilledButton(
                      onPressed: s.status == AuthStatus.loading
                          ? null
                          : () => context.read<AuthCubit>().login(
                              _email.text,
                              _pass.text,
                            ),
                      child: s.status == AuthStatus.loading
                          ? const SizedBox(
                              height: 20,
                              width: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Text(str.loginCta),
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
