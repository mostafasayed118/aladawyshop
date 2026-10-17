import 'package:adawy_l10n/l10n_x.dart';
import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:pinput/pinput.dart';
import '../auth_error_l10n.dart';
import '../cubit/auth_cubit.dart';

/// Layer 2: two-factor OTP. [onPatternSetup]/[onPatternRequired] must
/// `push` the pattern layer (setup for first run, lock for return users).
class OtpPage extends StatelessWidget {
  final VoidCallback onPatternSetup;
  final VoidCallback onPatternRequired;

  /// Injected demo code (from AuthConfig). Empty in production: the pill
  /// hides and resend shows the secure note instead of a code.
  final String demoCode;
  const OtpPage({
    super.key,
    required this.onPatternSetup,
    required this.onPatternRequired,
    this.demoCode = '',
  });
  @override
  Widget build(BuildContext context) {
    final str = context.str;
    final scheme = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final pinTheme = PinTheme(
      width: 48,
      height: 58,
      textStyle: tt.headlineSmall,
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: scheme.outlineVariant),
      ),
      margin: const EdgeInsets.symmetric(horizontal: 3),
    );
    return Scaffold(
      appBar: AdawyAppBar(title: str.otpTitle),
      body: BlocListener<AuthCubit, AuthState>(
        listener: (_, s) {
          if (s.status == AuthStatus.patternSetup) onPatternSetup();
          if (s.status == AuthStatus.patternRequired) onPatternRequired();
          if (s.status == AuthStatus.error) {
            // TASK T4: code-less error emits fall back to the generic code.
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
            GlassCard(
              highlight: true,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 64,
                    height: 64,
                    decoration: BoxDecoration(
                      color: scheme.secondary.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: scheme.secondary.withValues(alpha: 0.3),
                      ),
                    ),
                    child: Icon(
                      Icons.sms_rounded,
                      size: 30,
                      color: scheme.secondary,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    str.otpSubtitle,
                    style: tt.titleSmall,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  if (kDebugMode && demoCode.isNotEmpty)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: scheme.surfaceContainerHighest.withValues(
                          alpha: 0.6,
                        ),
                        borderRadius: BorderRadius.circular(99),
                      ),
                      child: Text(
                        str.otpHint(demoCode),
                        style: tt.labelMedium?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  const SizedBox(height: AppSpacing.lg),
                  Directionality(
                    textDirection: TextDirection.ltr,
                    child: Pinput(
                      length: 6,
                      defaultPinTheme: pinTheme,
                      focusedPinTheme: pinTheme.copyWith(
                        decoration: pinTheme.decoration!.copyWith(
                          border: Border.all(
                            color: scheme.secondary,
                            width: 1.8,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: scheme.secondary.withValues(alpha: 0.18),
                              blurRadius: 12,
                            ),
                          ],
                        ),
                      ),
                      submittedPinTheme: pinTheme.copyWith(
                        decoration: pinTheme.decoration!.copyWith(
                          border: Border.all(
                            color: scheme.tertiary,
                            width: 1.4,
                          ),
                        ),
                      ),
                      errorPinTheme: pinTheme.copyWith(
                        decoration: pinTheme.decoration!.copyWith(
                          border: Border.all(color: scheme.error),
                        ),
                      ),
                      // E3: Pinput fires onCompleted with no loading guard —
                      // ignore completions while a verification is already
                      // running (double-paste / auto-fill echo).
                      onCompleted: (v) {
                        final cubit = context.read<AuthCubit>();
                        if (cubit.state.status == AuthStatus.loading) return;
                        cubit.verifyOtp(v);
                      },
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  Text(
                    str.otpSecureNote,
                    style: tt.labelSmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  TextButton(
                    onPressed: () => ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          demoCode.isEmpty || !kDebugMode
                              ? str.otpSecureNote
                              : str.otpHint(demoCode),
                        ),
                      ),
                    ),
                    child: Text(str.otpResend),
                  ),
                ],
              ),
            ).animate().fadeIn().slideY(begin: 0.06, end: 0),
          ],
        ),
      ),
    );
  }
}
