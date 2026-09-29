import 'package:adawy_l10n/l10n_x.dart';
import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';

/// Initial shell (T6 scaffold): auth-gated home placeholder.
/// Catalog, quote, sync UI land in T7–T10 — no new strings until then.
class HomeShellPage extends StatelessWidget {
  const HomeShellPage({super.key});
  @override
  Widget build(BuildContext context) {
    final str = context.str;
    return Scaffold(
      appBar: AdawyAppBar(title: str.shopTitle, showBack: false),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.xl),
        children: [
          GlassCard(
            highlight: true,
            child: Column(
              children: [
                const AdawyLogo(size: 54),
                const SizedBox(height: AppSpacing.md),
                Text(str.brandName,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(letterSpacing: 2.2)),
                Text(str.brandTagline,
                    style: Theme.of(context)
                        .textTheme
                        .bodySmall
                        ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
