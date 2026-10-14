import 'package:adawy_l10n/l10n_x.dart';
import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../auth_error_l10n.dart';
import '../cubit/auth_cubit.dart';

/// Layer 4: passkey / biometric gate.
///
/// Terminal layer: [onAuthenticated] fires instead of navigation —
/// the app decides (typically `go` home, clearing the auth stack).
class BiometricPage extends StatelessWidget {
  final VoidCallback onAuthenticated;
  const BiometricPage({super.key, required this.onAuthenticated});
  @override
  Widget build(BuildContext context) {
    final str = context.str;
    final scheme = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AdawyAppBar(title: str.bioTitle),
      body: BlocListener<AuthCubit, AuthState>(
        listener: (_, s) {
          if (s.status == AuthStatus.authenticated) onAuthenticated();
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
                    width: 96,
                    height: 96,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [scheme.secondary, scheme.tertiary],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(30),
                      boxShadow: [
                        BoxShadow(
                          color: scheme.secondary.withValues(alpha: 0.35),
                          blurRadius: 24,
                          offset: const Offset(0, 10),
                        ),
                      ],
                    ),
                    // B1: theme colorScheme instead of hardcoded white (the
                    // gradient runs secondary→tertiary, so onSecondary is
                    // the matching foreground role).
                    child: Icon(
                      Icons.fingerprint_rounded,
                      size: 48,
                      color: scheme.onSecondary,
                    ),
                  ).animate().scale(
                    duration: 550.ms,
                    curve: Curves.easeOutBack,
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  Text(
                    str.bioTitle,
                    style: tt.titleMedium,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    str.bioSubtitle,
                    style: tt.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: () => context.read<AuthCubit>().useBiometrics(
                        biometricReason: str.biometricReason,
                      ),
                      icon: const Icon(Icons.verified_user_rounded),
                      label: Text(str.bioCta),
                    ),
                  ),
                  TextButton(
                    onPressed: () => context.read<AuthCubit>().skipBiometrics(),
                    child: Text(str.bioSkip),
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
