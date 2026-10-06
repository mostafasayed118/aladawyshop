part of 'about_page.dart';

/// PERF2: ONE blur for the whole USP + persons area — the glass
/// identity lives on this section wrapper; the cards inside are
/// solid [_SolidCard]s (no per-card BackdropFilter).
class _UspSectionGlass extends StatelessWidget {
  final List<Widget> children;
  const _UspSectionGlass({required this.children});

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    );
  }
}

/// PERF2: solid replacement for per-card [GlassCard] on the about page —
/// surface (surfaceContainerHighest in dark for contrast) + 1px
/// outlineVariant border + the same [AppRadius.lgAll] radius, so the
/// layout does not shift while the dark-mode blur budget drops.
class _SolidCard extends StatelessWidget {
  final EdgeInsetsGeometry padding;
  final Widget child;
  const _SolidCard({
    required this.child,
    this.padding = const EdgeInsets.all(16),
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: dark ? scheme.surfaceContainerHighest : scheme.surface,
        borderRadius: AppRadius.lgAll,
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: child,
    );
  }
}

class _UspCard extends StatelessWidget {
  final int index;
  final String title;
  final String body;
  const _UspCard({
    required this.index,
    required this.title,
    required this.body,
  });

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: _SolidCard(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CircleAvatar(
              radius: 13,
              backgroundColor: scheme.secondary,
              child: Text(
                '$index',
                style: tt.labelSmall?.copyWith(color: scheme.onSecondary),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: tt.titleSmall),
                  const SizedBox(height: 4),
                  Text(
                    body,
                    style: tt.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PersonCard extends StatelessWidget {
  final Person person;
  final String locale;
  const _PersonCard({required this.person, required this.locale});

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: _SolidCard(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            if (person.imageUrl != null)
              CircleAvatar(
                radius: 24,
                backgroundImage: AdawyProductImage.providerFor(
                  person.imageUrl!,
                  PackAssetPrefixes.table,
                ),
                onBackgroundImageError: (_, _) {},
              )
            else
              CircleAvatar(
                radius: 24,
                backgroundColor: scheme.surfaceContainerHighest,
                child: Icon(
                  Icons.person_rounded,
                  color: scheme.onSurfaceVariant,
                ),
              ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(person.name(locale), style: tt.titleSmall),
                  Text(
                    person.role(locale),
                    style: tt.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ContactRow extends StatelessWidget {
  final IconData icon;
  final String label;
  const _ContactRow({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return Row(
      children: [
        Icon(icon, size: 20, color: scheme.secondary),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            label,
            style: tt.bodyMedium,
            textDirection: TextDirection.ltr,
          ),
        ),
      ],
    );
  }
}
