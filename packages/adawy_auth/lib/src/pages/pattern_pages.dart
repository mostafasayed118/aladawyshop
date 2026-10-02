import 'package:adawy_l10n/l10n_x.dart';
import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../auth_error_l10n.dart';
import '../cubit/auth_cubit.dart';
import 'pattern_lock.dart';

/// Layer 3a: first-run pattern setup. [onBiometricRequired] must
/// `push` the biometric layer.
class PatternSetupPage extends StatelessWidget {
  final VoidCallback onBiometricRequired;
  const PatternSetupPage({super.key, required this.onBiometricRequired});
  @override
  Widget build(BuildContext context) {
    final str = context.str;
    final tt = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AdawyAppBar(title: str.patternSetupTitle),
      body: BlocListener<AuthCubit, AuthState>(
        listener: (_, s) {
          if (s.status == AuthStatus.biometricRequired) onBiometricRequired();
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
              child: Column(
                children: [
                  Icon(
                    Icons.grid_3x3_rounded,
                    color: scheme.secondary,
                    size: 28,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    str.patternSetupHint,
                    style: tt.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ).animate().fadeIn(),
            const SizedBox(height: AppSpacing.lg),
            PatternLock(
              onCompleted: (p) => context.read<AuthCubit>().savePattern(p),
            ),
          ],
        ),
      ),
    );
  }
}

/// Layer 3b: returning-user pattern lock. [onBiometricRequired] must
/// `push` the biometric layer.
class PatternLockPage extends StatelessWidget {
  final VoidCallback onBiometricRequired;
  const PatternLockPage({super.key, required this.onBiometricRequired});
  @override
  Widget build(BuildContext context) {
    final str = context.str;
    final tt = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AdawyAppBar(title: str.patternLockTitle),
      body: BlocListener<AuthCubit, AuthState>(
        listener: (_, s) {
          if (s.status == AuthStatus.biometricRequired) onBiometricRequired();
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
            Text(
              str.patternLockHint,
              style: tt.bodyMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpacing.lg),
            PatternLock(
              onCompleted: (p) => context.read<AuthCubit>().verifyPattern(p),
            ),
          ],
        ),
      ),
    );
  }
}
