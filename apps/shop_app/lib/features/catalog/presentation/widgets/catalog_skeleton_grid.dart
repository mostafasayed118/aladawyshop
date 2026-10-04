part of '../pages/catalog_page.dart';

/// TASK 1 pilot skeleton: the real 2/3/4 layout with placeholder cards.
class _CatalogSkeletonGrid extends StatelessWidget {
  const _CatalogSkeletonGrid();

  @override
  Widget build(BuildContext context) {
    return AdawySkeleton(
      child: LayoutBuilder(
        builder: (_, constraints) => GridView.builder(
          padding: const EdgeInsets.all(16),
          gridDelegate: adawyGridDelegate(
            constraints.maxWidth,
            mobileColumns: 2,
            tabletColumns: 3,
            desktopColumns: 4,
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 0.70,
          ),
          itemCount: 6,
          itemBuilder: (_, _) => const _CatalogSkeletonCard(),
        ),
      ),
    );
  }
}

/// Placeholder card for the catalog skeleton pilot — plain containers only
/// (no text, so nothing hardcoded); [AdawySkeleton] shades them while
/// loading, and the surface color shows in tests with the gate disabled.
class _CatalogSkeletonCard extends StatelessWidget {
  const _CatalogSkeletonCard();

  @override
  Widget build(BuildContext context) {
    final surface = Theme.of(context).colorScheme.surfaceContainerHighest;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: ColoredBox(color: surface)),
          Padding(
            padding: const EdgeInsets.all(10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(height: 14, color: surface),
                const SizedBox(height: 6),
                FractionallySizedBox(
                  widthFactor: 0.6,
                  child: Container(height: 12, color: surface),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
