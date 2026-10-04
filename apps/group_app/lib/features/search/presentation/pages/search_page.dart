import 'dart:async';

import 'package:adawy_l10n/l10n_x.dart';
import 'package:adawy_l10n/app_strings_group.dart';
import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:get_it/get_it.dart';

import '../cubit/search_cubit.dart';
import '../../../../shared/widgets/async_status_view.dart';
import '../../../catalog/presentation/widgets/product_card.dart';

/// Global product search over both catalogs (G3): free-text field +
/// company filter chips + a result grid (2/3/4 columns via the standard
/// responsive grid helper). Empty query shows the full shelf.
class SearchPage extends StatelessWidget {
  const SearchPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider<SearchCubit>(
      create: (_) => GetIt.instance<SearchCubit>()..load(),
      child: const _SearchView(),
    );
  }
}

class _SearchView extends StatelessWidget {
  const _SearchView();

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    return Scaffold(
      appBar: AdawyAppBar(title: str.groupSearchTitle),
      body: BlocBuilder<SearchCubit, SearchState>(
        builder: (context, state) {
          return AsyncStatusView(
            loading:
                state.status == SearchStatus.initial ||
                    state.status == SearchStatus.loading
                ? const Center(child: CircularProgressIndicator())
                : null,
            failureText: state.failure ?? str.groupLoadError,
            ready: state.status == SearchStatus.ready
                ? _SearchBody(state: state)
                : null,
          );
        },
      ),
    );
  }
}

/// TASK 34-P3: search keystrokes are debounced 250ms — the field updates
/// live while the cubit filter fires once after typing settles.
class _SearchBody extends StatefulWidget {
  final SearchState state;

  const _SearchBody({required this.state});

  @override
  State<_SearchBody> createState() => _SearchBodyState();
}

class _SearchBodyState extends State<_SearchBody> {
  Timer? _searchDebounce;

  void _onQueryChanged(String q) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(
      const Duration(milliseconds: 250),
      () => context.read<SearchCubit>().setQuery(q),
    );
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final str = context.str;
    final locale = Localizations.localeOf(context).languageCode;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: TextField(
            onChanged: _onQueryChanged,
            decoration: InputDecoration(
              hintText: str.groupSearchHint,
              prefixIcon: const Icon(Icons.search_rounded),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: Wrap(
            spacing: 8,
            children: [
              for (final f in CatalogCompanyFilter.values)
                ChoiceChip(
                  label: Text(switch (f) {
                    CatalogCompanyFilter.all => str.all,
                    CatalogCompanyFilter.pack =>
                      state.companyNames['pack']?.byLocale(locale) ?? '',
                    CatalogCompanyFilter.supplies =>
                      state.companyNames['supplies']?.byLocale(locale) ?? '',
                  }),
                  selected: state.company == f,
                  onSelected: (_) => context.read<SearchCubit>().setCompany(f),
                ),
            ],
          ),
        ),
        Expanded(
          child: state.results.isEmpty
              // R2 adoption: shared empty state (UI-KIT-R1) — existing group
              // getter + common CTA routed to the home tab (existing route).
              ? Center(
                  child: AdawyEmptyState(
                    title: str.groupSearchEmpty,
                    icon: Icons.search_off_rounded,
                    actionLabel: str.commonEmptyCta,
                    onAction: () => context.go('/home'),
                  ),
                )
              : LayoutBuilder(
                  builder: (context, constraints) {
                    final width = constraints.maxWidth;
                    final columns = width >= 1024
                        ? 4
                        : width >= 600
                        ? 3
                        : 2;
                    return GridView.builder(
                      padding: const EdgeInsets.all(16),
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: columns,
                        mainAxisSpacing: 12,
                        crossAxisSpacing: 12,
                        childAspectRatio: 0.72,
                      ),
                      itemCount: state.results.length,
                      itemBuilder: (_, i) {
                        final hit = state.results[i];
                        return ProductCard(
                          product: hit,
                          companyLabel:
                              state.companyNames[hit.companyId]?.byLocale(
                                locale,
                              ) ??
                              '',
                          width: double.infinity,
                        );
                      },
                    );
                  },
                ),
        ),
      ],
    );
  }
}
