import 'package:adawy_l10n/l10n_x.dart';
import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../shared/domain/pack_models.dart';
import '../cubit/catalog_cubit.dart';
import '../widgets/product_card.dart';

/// Catalog tab  the 15-format catalogue with category chips + search,
/// mirroring aladawypack.com/products filters. The page body is the
/// shared [AdawyCatalogPageShell] (REUSE-W2 A4); this file owns the
/// bloc wiring (cubit + state reads + search/category/reset closures)
/// and the pack product card.
class CatalogPage extends StatelessWidget {
  const CatalogPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => CatalogCubit(),
      child: const _CatalogView(),
    );
  }
}

class _CatalogView extends StatelessWidget {
  const _CatalogView();

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    return BlocBuilder<CatalogCubit, CatalogState>(
      builder: (context, state) {
        return AdawyCatalogPageShell<PackProduct, ProductCategory>(
          appBar: AdawyAppBar(title: str.packNavCatalog),
          tuneTooltip: str.packFilters,
          searchHint: str.packSearchHint,
          chips: {
            null: str.all,
            ProductCategory.rolls: str.packCatRolls,
            ProductCategory.bags: str.packCatBags,
            ProductCategory.specialty: str.packCatSpecialty,
          },
          selectedCategory: state.category,
          results: state.results,
          // R2 empty state: shared-kit adoption  the noResults copy stays
          // caller-owned (pack getter); the CTA clears the active
          // search/category filters back to the full catalogue.
          emptyTitle: str.packNoResults,
          emptyActionLabel: str.commonEmptyCta,
          onSearch: (q) => context.read<CatalogCubit>().search(q),
          onCategorySelected: (category) =>
              context.read<CatalogCubit>().filterBy(category),
          onClear: () => context.read<CatalogCubit>().reset(),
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
