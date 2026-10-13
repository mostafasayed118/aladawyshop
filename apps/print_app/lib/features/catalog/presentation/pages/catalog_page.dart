import 'package:adawy_l10n/l10n_x.dart';
import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../shared/domain/print_models.dart';
import '../cubit/catalog_cubit.dart';
import '../widgets/product_card.dart';

/// Catalog tab  the 12-product catalogue with category chips + search,
/// mirroring the pack_app catalog structure. The page body is the shared
/// [AdawyCatalogPageShell] (REUSE-W2 A4); this file owns the bloc wiring
/// and the print product card.
class CatalogPage extends StatelessWidget {
  const CatalogPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => PrintCatalogCubit(),
      child: const _CatalogView(),
    );
  }
}

class _CatalogView extends StatelessWidget {
  const _CatalogView();

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    return BlocBuilder<PrintCatalogCubit, PrintCatalogState>(
      builder: (context, state) {
        return AdawyCatalogPageShell<PrintProduct, PrintCategory>(
          appBar: AdawyAppBar(title: str.printNavCatalog),
          tuneTooltip: str.printFilters,
          searchHint: str.printSearchHint,
          chips: {
            null: str.all,
            PrintCategory.offset: str.printCatOffset,
            PrintCategory.digital: str.printCatDigital,
            PrintCategory.signage: str.printCatSignage,
          },
          selectedCategory: state.category,
          results: state.results,
          // R2 empty state: shared-kit adoption mirroring pack  the
          // noResults copy stays caller-owned (print getter); the CTA
          // clears the active search/category filters.
          emptyTitle: str.printNoResults,
          emptyActionLabel: str.commonEmptyCta,
          onSearch: (q) => context.read<PrintCatalogCubit>().search(q),
          onCategorySelected: (category) =>
              context.read<PrintCatalogCubit>().filterBy(category),
          onClear: () => context.read<PrintCatalogCubit>().reset(),
          itemBuilder: (itemContext, product) {
            final locale =
                Localizations.localeOf(itemContext).languageCode;
            return ProductCard(
              product: product,
              locale: locale,
              onTap: () =>
                  itemContext.push('/catalog/${product.slug}'),
            );
          },
        );
      },
    );
  }
}
