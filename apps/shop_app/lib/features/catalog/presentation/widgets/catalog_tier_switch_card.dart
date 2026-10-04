part of '../pages/catalog_page.dart';

/// Instant retail/wholesale switch — the tier source for the whole app
/// (quote page chips + totals follow it).
class _TierSwitchCard extends StatelessWidget {
  final bool wholesale;
  final ValueChanged<bool> onToggle;

  const _TierSwitchCard({required this.wholesale, required this.onToggle});

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    final scheme = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final accent = Theme.of(context).brightness == Brightness.dark
        ? scheme.primary
        : scheme.secondary;
    return GlassCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: wholesale
                  ? accent.withValues(alpha: 0.14)
                  : scheme.surfaceContainerHighest.withValues(alpha: 0.6),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              Icons.sell_rounded,
              size: 20,
              color: wholesale ? accent : scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(child: Text(str.wholesale, style: tt.titleSmall)),
          Switch(value: wholesale, onChanged: onToggle),
        ],
      ),
    );
  }
}
