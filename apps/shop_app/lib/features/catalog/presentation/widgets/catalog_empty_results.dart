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
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.xl),
      child: AdawyEmptyState(
        title: query.trim().isEmpty
            ? str.noResults
            : str.searchNoResultsFor(query.trim()),
        icon: Icons.search_off_rounded,
        actionLabel: str.clearFilters,
        onAction: onClearFilters,
      ),
    );
  }
}
