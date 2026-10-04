part of '../pages/catalog_page.dart';

/// Zero search hits (or an empty shelf): guided clear, never a blank void.
class _EmptyResults extends StatelessWidget {
  /// CATALOG-UX round 7: non-empty = the search-aware copy echoes the
  /// query back; null/empty keeps the generic shelf-empty copy.
  final String query;
  final VoidCallback onClearFilters;

  const _EmptyResults({this.query = '', required this.onClearFilters});

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    final scheme = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.xl),
      child: Column(
        children: [
          Icon(
            Icons.search_off_rounded,
            size: 56,
            color: scheme.onSurfaceVariant,
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            query.trim().isEmpty ? str.noResults : str.searchNoResultsFor(query.trim()),
            textAlign: TextAlign.center,
            style: tt.bodyLarge,
          ),
          const SizedBox(height: AppSpacing.md),
          FilledButton.tonal(
            onPressed: onClearFilters,
            child: Text(str.clearFilters),
          ),
        ],
      ),
    );
  }
}
