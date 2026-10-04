import 'package:flutter/material.dart';

import 'glass_card.dart';

/// The submit-success body for fire-and-forget submission flows (quote
/// builders, contact forms): centered icon, title, body, a reference
/// GlassCard and primary/secondary actions. Hoisted to the kit once it
/// gained its second consumer (pack → print, PRINT-BACKEND-SEAM) ending the
/// documented print fork per governance §4.1. Strings arrive resolved from
/// l10n — this widget adds none.
class SubmitSuccessView extends StatelessWidget {
  final IconData icon;
  final String title;
  final String body;
  final String refLabel;
  final String reference;
  final String primaryLabel;
  final VoidCallback onPrimary;
  final String secondaryLabel;
  final VoidCallback onSecondary;

  const SubmitSuccessView({
    super.key,
    required this.icon,
    required this.title,
    required this.body,
    required this.refLabel,
    required this.reference,
    required this.primaryLabel,
    required this.onPrimary,
    required this.secondaryLabel,
    required this.onSecondary,
  });

  @override
  Widget build(BuildContext context) {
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
              Icon(icon, size: 64, color: scheme.secondary),
              const SizedBox(height: 16),
              Text(
                title,
                style: tt.headlineSmall,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                body,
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
                      refLabel,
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
              FilledButton(onPressed: onPrimary, child: Text(primaryLabel)),
              const SizedBox(height: 8),
              TextButton(onPressed: onSecondary, child: Text(secondaryLabel)),
            ],
          ),
        ),
      ),
    );
  }
}
