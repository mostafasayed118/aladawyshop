import 'dart:async';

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
///
/// Responsive (approved standard):
/// mobile   — search + chips inline, grid 2 columns
/// tablet   — filters in an endDrawer (AppBar tune button), grid 3 columns
/// desktop  — permanent sidebar filters + grid 4 columns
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
    final scheme = Theme.of(context).colorScheme;
    // Structural decision (drawer vs sidebar) is a WINDOW decision — the
    // grid itself re-resolves from its local width below.
    final window = AppBreakpoints.windowOf(MediaQuery.sizeOf(context).width);
    final sidebar = window == WindowSize.desktop;
    final drawer = window == WindowSize.tablet;
    return Scaffold(
      appBar: AdawyAppBar(
        title: str.packNavCatalog,
        actions: [
          if (drawer)
            Builder(
              builder: (drawerContext) => IconButton(
                tooltip: str.packFilters,
                icon: const Icon(Icons.tune_rounded),
                onPressed: () => Scaffold.of(drawerContext).openEndDrawer(),
              ),
            ),
        ],
      ),
      endDrawer: drawer
          ? Drawer(child: SafeArea(child: _FiltersPanel(inPanel: true)))
          : null,
      body: sidebar
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(width: 280, child: _FiltersPanel(inPanel: true)),
                VerticalDivider(width: 1, color: scheme.outlineVariant),
                const Expanded(child: _ResultsGrid()),
              ],
            )
          : const Column(
              children: [
                _FiltersPanel(inPanel: false),
                Expanded(child: _ResultsGrid()),
              ],
            ),
    );
  }
}

/// Search field + category chips — shared by the inline (mobile), drawer
/// (tablet) and sidebar (desktop) placements.
/// TASK 34-P3: search keystrokes are debounced 250ms (the field updates
/// live; the cubit filter fires once after typing settles).
class _FiltersPanel extends StatefulWidget {
  final bool inPanel;
  const _FiltersPanel({required this.inPanel});

  @override
  State<_FiltersPanel> createState() => _FiltersPanelState();
}

class _FiltersPanelState extends State<_FiltersPanel> {
  Timer? _searchDebounce;

  void _onSearchChanged(String q) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(
      const Duration(milliseconds: 250),
      () => context.read<CatalogCubit>().search(q),
    );
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    final padding = widget.inPanel
        ? const EdgeInsets.all(16)
        : const EdgeInsets.fromLTRB(16, 12, 16, 4);
    return Padding(
      padding: padding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            onChanged: _onSearchChanged,
            decoration: InputDecoration(
              hintText: str.packSearchHint,
              prefixIcon: const Icon(Icons.search_rounded),
            ),
          ),
          Padding(
            padding: EdgeInsets.only(
              top: widget.inPanel ? 12 : 10,
              bottom: widget.inPanel ? 0 : 4,
            ),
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
        ],
      ),
    );
  }
}

/// Product grid: 2 / 3 / 4 columns stretching with the LOCAL width (on
/// desktop the sidebar already took its share — the grid responds to the
/// space it actually gets).
class _ResultsGrid extends StatelessWidget {
  const _ResultsGrid();

  @override
  Widget build(BuildContext context) {
    final locale = Localizations.localeOf(context).languageCode;
    return BlocBuilder<CatalogCubit, CatalogState>(
      builder: (context, state) {
        if (state.results.isEmpty) {
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.search_off_rounded,
                  size: 44,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
                const SizedBox(height: 10),
                Text(
                  context.str.packNoResults,
                  style: Theme.of(context).textTheme.bodyLarge,
                ),
              ],
            ),
          );
        }
        return LayoutBuilder(
          builder: (context, constraints) => GridView.builder(
            padding: const EdgeInsets.all(16),
            gridDelegate: adawyGridDelegate(
              constraints.maxWidth,
              mobileColumns: 2,
              tabletColumns: 3,
              desktopColumns: 4,
              childAspectRatio: 0.78,
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
            ),
            itemCount: state.results.length,
            itemBuilder: (_, i) => ProductCard(
              product: state.results[i],
              locale: locale,
              onTap: () => context.push('/catalog/${state.results[i].slug}'),
            ),
          ),
        );
      },
    );
  }
}
