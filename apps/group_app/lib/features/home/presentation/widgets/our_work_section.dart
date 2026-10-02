import 'package:adawy_l10n/l10n_x.dart';
import 'package:adawy_l10n/app_strings_group.dart';
import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';

import '../../../../shared/content/catalog_models.dart';
import '../../../../shared/content/group_content_models.dart';
import '../../../../shared/widgets/async_status_view.dart';
import '../../../catalog/presentation/cubit/catalog_cubit.dart';
import '../../../catalog/presentation/widgets/product_card.dart';

/// Home "our work" strip (G3): featured products from both businesses —
/// the first 4 pack formats + the first 4 shop best sellers — plus the
/// search entry that opens the global search screen. Company names come
/// from the group content (content, not l10n).
class OurWorkSection extends StatelessWidget {
  final GroupContent group;

  const OurWorkSection({super.key, required this.group});

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    return BlocProvider<CatalogCubit>(
      create: (_) => GetIt.instance<CatalogCubit>()..load(),
      child: BlocBuilder<CatalogCubit, CatalogState>(
        builder: (context, state) {
          final catalog = state.status == CatalogStatus.ready
              ? state.content!
              : null;
          return AsyncStatusView(
            loading:
                state.status == CatalogStatus.initial ||
                    state.status == CatalogStatus.loading
                ? const Padding(
                    padding: EdgeInsets.all(16),
                    child: Center(child: CircularProgressIndicator()),
                  )
                : null,
            failureText: str.groupLoadError,
            ready: catalog == null ? null : _readyColumn(context, catalog),
          );
        },
      ),
    );
  }

  Widget _readyColumn(BuildContext context, CatalogContent catalog) {
    final str = context.str;
    final names = {for (final c in group.companies) c.id: c.name};
    final featured = [
      for (final p in catalog.packProducts.take(4))
        (hit: p.hit, name: names[p.companyId]),
      for (final s in catalog.shopItems.where((s) => s.bestSeller).take(4))
        (hit: s.hit, name: names[s.companyId]),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: SectionHeader(
            title: str.groupOurWorkSection,
            count: featured.length,
          ),
        ),
        SizedBox(
          height: 240,
          child: ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            scrollDirection: Axis.horizontal,
            itemCount: featured.length,
            separatorBuilder: (_, _) => const SizedBox(width: 12),
            itemBuilder: (_, i) {
              final locale = Localizations.localeOf(context).languageCode;
              final f = featured[i];
              return ProductCard(
                product: f.hit,
                companyLabel: f.name?.byLocale(locale) ?? '',
              );
            },
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: OutlinedButton.icon(
            onPressed: () => context.push('/search'),
            icon: const Icon(Icons.search_rounded),
            label: Text(str.groupSearchAll),
          ),
        ),
      ],
    );
  }
}
