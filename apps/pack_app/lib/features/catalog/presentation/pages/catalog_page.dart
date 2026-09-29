import 'package:adawy_l10n/l10n_x.dart';
import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../shared/domain/pack_models.dart';
import '../cubit/catalog_cubit.dart';
import '../widgets/product_card.dart';

/// Catalog tab — the 15-format catalogue with category chips + search,
/// mirroring aladawypack.com/products filters.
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
    final locale = Localizations.localeOf(context).languageCode;
    final tt = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AdawyAppBar(title: str.packNavCatalog),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: TextField(
              onChanged: context.read<CatalogCubit>().search,
              decoration: InputDecoration(
                hintText: str.packSearchHint,
                prefixIcon: const Icon(Icons.search_rounded),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
            child: BlocBuilder<CatalogCubit, CatalogState>(
              buildWhen: (a, b) => a.category != b.category,
              builder: (_, state) => Wrap(
                spacing: 8,
                children: [
                  for (final entry in {
                    null: str.all,
                    ProductCategory.rolls: str.packCatRolls,
                    ProductCategory.bags: str.packCatBags,
                    ProductCategory.specialty: str.packCatSpecialty,
                  }.entries)
                    FilterChip(
                      selected: state.category == entry.key,
                      label: Text(entry.value),
                      showCheckmark: false,
                      onSelected: (_) =>
                          context.read<CatalogCubit>().filterBy(entry.key),
                    ),
                ],
              ),
            ),
          ),
          Expanded(
            child: BlocBuilder<CatalogCubit, CatalogState>(
              builder: (context, state) {
                if (state.results.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.search_off_rounded,
                            size: 44, color: Theme.of(context).colorScheme.onSurfaceVariant),
                        const SizedBox(height: 10),
                        Text(str.packNoResults, style: tt.bodyLarge),
                      ],
                    ),
                  );
                }
                return GridView.builder(
                  padding: const EdgeInsets.all(16),
                  gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                    maxCrossAxisExtent: 240,
                    mainAxisSpacing: 12,
                    crossAxisSpacing: 12,
                    childAspectRatio: 0.78,
                  ),
                  itemCount: state.results.length,
                  itemBuilder: (_, i) => ProductCard(
                    product: state.results[i],
                    locale: locale,
                    onTap: () => context.push('/catalog/${state.results[i].slug}'),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
