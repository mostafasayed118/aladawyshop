import 'package:adawy_l10n/l10n_x.dart';
import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';

/// Shown inside the builder tab after a successful submit (view swap, not a
/// route — a pushed route would survive tab switches and go stale).
class SubmitQuoteScreen extends StatelessWidget {
  final String reference;
  final VoidCallback onNewQuote;
  final VoidCallback onHome;

  const SubmitQuoteScreen({
    super.key,
    required this.reference,
    required this.onNewQuote,
    required this.onHome,
  });

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    final tt = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Icon(
                Icons.check_circle_rounded,
                size: 64,
                color: scheme.secondary,
              ),
              const SizedBox(height: 16),
              Text(
                str.packSuccessTitle,
                style: tt.headlineSmall,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                str.packSuccessBody,
                style: tt.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              GlassCard(
                padding: const EdgeInsets.all(20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      str.packSuccessRef,
                      style: tt.labelMedium?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      reference,
                      style: tt.titleLarge?.copyWith(
                        color: scheme.secondary,
                        letterSpacing: 1.5,
                      ),
                      textDirection: TextDirection.ltr,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              FilledButton(
                onPressed: onNewQuote,
                child: Text(str.packSuccessNewQuote),
              ),
              const SizedBox(height: 8),
              TextButton(onPressed: onHome, child: Text(str.packSuccessHome)),
            ],
          ),
        ),
      ),
    );
  }
}
