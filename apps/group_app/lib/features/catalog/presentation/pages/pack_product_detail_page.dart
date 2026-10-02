import 'package:adawy_l10n/l10n_x.dart';
import 'package:adawy_l10n/app_strings_group.dart';
import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_it/get_it.dart';

import '../../../../shared/content/catalog_models.dart';
import '../../../../shared/utils/launch_external.dart';
import '../../../../shared/utils/share_product.dart';
import '../../../../shared/widgets/async_status_view.dart';
import '../../../companies/presentation/cubit/companies_cubit.dart';
import '../cubit/catalog_cubit.dart';

/// Pushed detail for one pack format (/product/pack/:slug): hero image,
/// spec rows, the 7-layer laminate exploder and a WhatsApp quote CTA.
/// The exploder is an APP-LOCAL copy of pack_app's _LaminateExploder
/// (extraction into adawy_ui is a separate approved task) with the G2
/// closed-form easing (1 - t³ — the bezier solver's endpoint noise broke
/// strict monotonicity in tests).
class PackProductDetailPage extends StatelessWidget {
  final String slug;

  const PackProductDetailPage({super.key, required this.slug});

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider<CatalogCubit>(
          create: (_) => GetIt.instance<CatalogCubit>()..load(),
        ),
        BlocProvider<CompaniesCubit>(
          create: (_) => GetIt.instance<CompaniesCubit>()..load(),
        ),
      ],
      child: _PackDetailView(slug: slug),
    );
  }
}

class _PackDetailView extends StatefulWidget {
  final String slug;

  const _PackDetailView({required this.slug});

  @override
  State<_PackDetailView> createState() => _PackDetailViewState();
}

class _PackDetailViewState extends State<_PackDetailView> {
  // The ONE page scroll controller — drives the laminate exploder.
  final ScrollController _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    return Scaffold(
      // AppBar carries the product name once loaded (pack_app pattern);
      // while loading it shows the section title.
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(kToolbarHeight),
        child: BlocBuilder<CatalogCubit, CatalogState>(
          builder: (context, state) {
            final name = state.status == CatalogStatus.ready
                ? state.content!.packProducts
                      .where((p) => p.slug == widget.slug)
                      .firstOrNull
                      ?.name
                      .byLocale(Localizations.localeOf(context).languageCode)
                : null;
            return AdawyAppBar(title: name ?? str.groupNavCompanies);
          },
        ),
      ),
      // Sticky quote CTA on every window class (pack_app precedent) —
      // WhatsApp with the product name prefilled.
      bottomNavigationBar: SafeArea(
        // NO AdawyContentWidth: Scaffold's bottomNavigationBar slot has
        // loose height — Center expands and collapses the body to 0.
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: BlocBuilder<CompaniesCubit, CompaniesState>(
            builder: (context, companies) => BlocBuilder<CatalogCubit, CatalogState>(
              builder: (context, catalog) {
                final phone = companies.status == CompaniesStatus.ready
                    ? companies.content!.contact.phone
                    : '';
                final productName = catalog.status == CatalogStatus.ready
                    ? catalog.content!.packProducts
                          .where((p) => p.slug == widget.slug)
                          .firstOrNull
                          ?.name
                          .byLocale(
                            Localizations.localeOf(context).languageCode,
                          )
                    : null;
                return FilledButton.icon(
                  onPressed: (phone.isEmpty || productName == null)
                      ? null
                      : () => launchExternal(
                          'https://wa.me/${phone.replaceAll(RegExp(r'[^\d]'), '')}'
                          '?text=${Uri.encodeComponent('${str.packCtaQuote}: $productName')}',
                        ),
                  icon: const Icon(Icons.tune_rounded),
                  label: Text(str.packCtaQuote),
                );
              },
            ),
          ),
        ),
      ),
      body: BlocBuilder<CatalogCubit, CatalogState>(
        builder: (context, state) {
          final product = state.status == CatalogStatus.ready
              ? state.content!.packProducts
                    .where((p) => p.slug == widget.slug)
                    .firstOrNull
              : null;
          return AsyncStatusView(
            loading:
                state.status == CatalogStatus.initial ||
                    state.status == CatalogStatus.loading
                ? const Center(child: CircularProgressIndicator())
                : null,
            failureText: str.groupLoadError,
            ready: state.status == CatalogStatus.ready
                ? product != null
                      ? _DetailBody(
                          product: product,
                          layers: state.content!.laminateLayers,
                          scroll: _scroll,
                        )
                      : Center(child: Text(str.groupProductNotFound))
                : null,
          );
        },
      ),
    );
  }
}

class _DetailBody extends StatelessWidget {
  final PackProductInfo product;
  final List<LaminateLayerInfo> layers;
  final ScrollController scroll;

  const _DetailBody({
    required this.product,
    required this.layers,
    required this.scroll,
  });

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    final locale = Localizations.localeOf(context).languageCode;
    final tt = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final specs = <String, String>{
      if (product.layers != null) str.packSpecLayers: product.layers!,
      if (product.materials != null) str.packSpecMaterials: product.materials!,
      if (product.colors != null) str.packSpecColors: product.colors!,
      if (product.finish != null) str.packSpecFinish: product.finish!,
      if (product.closure != null) str.packSpecClosure: product.closure!,
    };
    final catLabel = switch (product.category) {
      'rolls' => str.packCatRolls,
      'bags' => str.packCatBags,
      _ => str.packCatSpecialty,
    };
    // Plain scroll body (home pattern): AdawyContentWidth's Center hands
    // the scroll view loose height — SingleChildScrollView shrink-wraps
    // (vertical centering on tall windows) and a ListView would collapse
    // to 0. Scaffold body constraints are already tight.
    return SingleChildScrollView(
      controller: scroll,
      padding: const EdgeInsets.all(16),
      child: ResponsiveTwoPane(
        firstFlex: 5,
        secondFlex: 7,
        gap: 24,
        first: SizedBox(width: double.infinity, child: _image(scheme)),
        second: SizedBox(
          width: double.infinity,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: scheme.secondary.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(99),
                    ),
                    child: Text(
                      catLabel,
                      style: tt.labelMedium?.copyWith(color: scheme.secondary),
                    ),
                  ),
                  if (product.colors != null)
                    Text(
                      '${str.packSpecColors}: ${product.colors}',
                      style: tt.labelMedium?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Text(product.desc.byLocale(locale), style: tt.bodyLarge),
              const SizedBox(height: 20),
              SectionHeader(title: str.packDetailSpecs),
              const SizedBox(height: 8),
              _specsCard(specs, tt, scheme),
              const SizedBox(height: 20),
              SectionHeader(title: str.packLaminateTitle),
              const SizedBox(height: 4),
              Text(str.packLaminateSub, style: tt.bodySmall),
              const SizedBox(height: 10),
              _LaminateExploder(
                controller: scroll,
                layers: layers,
                locale: locale,
              ),
              const SizedBox(height: 16),
              OutlinedButton.icon(
                onPressed: () => shareProduct(
                  product.companyId,
                  product.slug,
                  product.name.byLocale(locale),
                ),
                icon: const Icon(Icons.share_rounded),
                label: Text(str.groupShareProduct),
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }

  Widget _image(ColorScheme scheme) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: AspectRatio(
        aspectRatio: 1.6,
        child: Image.asset(
          product.image,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => Container(
            color: scheme.surfaceContainerHighest,
            child: Icon(
              Icons.inventory_2_outlined,
              size: 56,
              color: scheme.onSurfaceVariant,
            ),
          ),
        ),
      ),
    );
  }

  Widget _specsCard(
    Map<String, String> specs,
    TextTheme tt,
    ColorScheme scheme,
  ) {
    return GlassCard(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          for (final entry in specs.entries)
            Column(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          entry.key,
                          style: tt.bodyMedium?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                      Text(
                        entry.value,
                        style: tt.titleSmall,
                        textDirection: TextDirection.ltr,
                      ),
                    ],
                  ),
                ),
                if (entry.key != specs.keys.last)
                  Divider(height: 1, indent: 16, color: scheme.outlineVariant),
              ],
            ),
        ],
      ),
    );
  }
}

/// The "wow" laminate explainer — APP-LOCAL copy of pack_app's
/// _LaminateExploder (see class doc on PackProductDetailPage for why).
/// Collapsed below the fold, fully exploded at 45% viewport height; sized
/// by the EXPLODED gap so no frame can overflow; symmetric center-out fan
/// is direction-neutral (AR/EN identical).
class _LaminateExploder extends StatefulWidget {
  final ScrollController controller;
  final List<LaminateLayerInfo> layers;
  final String locale;

  const _LaminateExploder({
    required this.controller,
    required this.layers,
    required this.locale,
  });

  @override
  State<_LaminateExploder> createState() => _LaminateExploderState();
}

class _LaminateExploderState extends State<_LaminateExploder> {
  double _explode = 0; // 0 = collapsed, 1 = fully exploded

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _update());
    widget.controller.addListener(_update);
  }

  @override
  void didUpdateWidget(covariant _LaminateExploder old) {
    super.didUpdateWidget(old);
    if (old.controller != widget.controller) {
      old.controller.removeListener(_update);
      widget.controller.addListener(_update);
    }
  }

  void _update() {
    if (!mounted) return;
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.attached || !box.hasSize) return;
    if (!widget.controller.hasClients) return;
    final viewport = widget.controller.position.viewportDimension;
    final top = box.localToGlobal(Offset.zero).dy;
    // Closed form of easeOutCubic's mirror — pack's Curves.easeOutCubic
    // transform(1 - t) has solver noise at the endpoint that broke strict
    // monotonicity in the G2 timeline tests; 1 - t³ is exact.
    final t = ((top - viewport * 0.45) / (viewport * 0.55)).clamp(0.0, 1.0);
    final e = 1 - t * t * t;
    if ((e - _explode).abs() > 0.002) setState(() => _explode = e);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_update);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final gap = 4.0 + 14.0 * _explode;
    final n = widget.layers.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, layer) in widget.layers.indexed) ...[
          if (i > 0) SizedBox(height: gap),
          Transform.translate(
            offset: Offset((i - (n - 1) / 2) * 10 * (1 - _explode), 0),
            child: GlassCard(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: scheme.secondary.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(99),
                    ),
                    child: Text(
                      layer.code,
                      style: tt.labelMedium?.copyWith(color: scheme.secondary),
                      textDirection: TextDirection.ltr,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      layer.role.byLocale(widget.locale),
                      style: tt.bodySmall,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  Text(
                    '#${i + 1}',
                    style: tt.labelSmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                    textDirection: TextDirection.ltr,
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}
