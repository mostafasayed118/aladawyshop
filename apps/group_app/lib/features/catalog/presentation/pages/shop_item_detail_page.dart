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
import '../cubit/catalog_cubit.dart';

/// Pushed detail for one shop item (/product/supplies/:code): bundled
/// image, retail/wholesale price cards, unit + qty rules, AR description
/// (site ships AR-only descriptions) and an "order on AlAdawy Shop" CTA
/// to the item's source URL.
class ShopItemDetailPage extends StatelessWidget {
  final String code;

  const ShopItemDetailPage({super.key, required this.code});

  @override
  Widget build(BuildContext context) {
    return BlocProvider<CatalogCubit>(
      create: (_) => GetIt.instance<CatalogCubit>()..load(),
      child: _ShopDetailView(code: code),
    );
  }
}

/// Integral prices render without decimals (30 EGP, not 30.0 EGP) —
/// seed prices are integers; the model keeps double for safety.
String _egp(num v) =>
    v == v.roundToDouble() ? v.toInt().toString() : v.toString();

class _ShopDetailView extends StatelessWidget {
  final String code;

  const _ShopDetailView({required this.code});

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    return Scaffold(
      appBar: AdawyAppBar(title: str.groupNavCompanies),
      bottomNavigationBar: SafeArea(
        // NO AdawyContentWidth here: Scaffold lays out bottomNavigationBar
        // with loose height, and Center/Align EXPAND under loose height —
        // the CTA would eat the whole screen and collapse the body to 0.
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: BlocBuilder<CatalogCubit, CatalogState>(
            builder: (context, state) {
              final item = state.status == CatalogStatus.ready
                  ? state.content!.shopItems
                        .where((s) => s.code == code)
                        .firstOrNull
                  : null;
              return FilledButton.icon(
                onPressed: item == null
                    ? null
                    : () => launchExternal(item.sourceUrl),
                icon: const Icon(Icons.shopping_cart_outlined),
                label: Text(str.groupOrderShop),
              );
            },
          ),
        ),
      ),
      body: BlocBuilder<CatalogCubit, CatalogState>(
        builder: (context, state) {
          final item = state.status == CatalogStatus.ready
              ? state.content!.shopItems
                    .where((s) => s.code == code)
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
                ? item != null
                      ? _DetailBody(item: item)
                      : Center(child: Text(str.groupProductNotFound))
                : null,
          );
        },
      ),
    );
  }
}

class _DetailBody extends StatelessWidget {
  final ShopItemInfo item;

  const _DetailBody({required this.item});

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    final locale = Localizations.localeOf(context).languageCode;
    final tt = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final qtyRule =
        '${item.minQty} · ${str.groupShopQtyMultiple} ${item.qtyMultiple}';
    // Plain ListView (home pattern): Scaffold body constraints are tight,
    // but AdawyContentWidth's Center hands the viewport LOOSE height and a
    // non-shrinkWrap ListView sizes to constraints.smallest == 0.
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: AspectRatio(
            aspectRatio: 1.6,
            child: Image.asset(
              item.image,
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
        ),
        const SizedBox(height: 16),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: scheme.secondary.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(99),
              ),
              child: Text(
                str.categoryLabel(item.category),
                style: tt.labelMedium?.copyWith(color: scheme.secondary),
              ),
            ),
            if (item.bestSeller)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: scheme.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Text(
                  str.bestSeller,
                  style: tt.labelMedium?.copyWith(color: scheme.primary),
                ),
              ),
          ],
        ),
        const SizedBox(height: 12),
        Text(item.name.byLocale(locale), style: tt.headlineSmall),
        const SizedBox(height: 16),
        // Price cards — the shop_app spirit: both tiers side by side,
        // currency label via l10n, numbers LTR.
        Row(
          children: [
            Expanded(
              child: GlassCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      str.retail,
                      style: tt.labelMedium?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${_egp(item.retail)} ${str.egp}',
                      style: tt.titleLarge,
                      textDirection: TextDirection.ltr,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: GlassCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      str.wholesale,
                      style: tt.labelMedium?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${_egp(item.wholesale)} ${str.egp}',
                      style: tt.titleLarge,
                      textDirection: TextDirection.ltr,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        GlassCard(
          // Flexible + ellipsis: google_fonts is NOT bundled in tests, so
          // AHEM glyphs make this row ~90px too wide at 390 — real fonts
          // fit, but the layout must survive the exaggerated metrics.
          child: Row(
            children: [
              Text(str.unitLabel(item.unit), style: tt.bodyMedium),
              const Spacer(),
              Flexible(
                child: Text(
                  '${str.groupShopMinQty}: $qtyRule',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: tt.bodyMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                  textDirection: TextDirection.ltr,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        // Site ships AR-only descriptions — BiDi resolves inside the
        // ambient directionality; never force a hard direction here.
        Text(item.description, style: tt.bodyMedium),
        const SizedBox(height: 16),
        OutlinedButton.icon(
          onPressed: () =>
              shareProduct(item.companyId, item.code, item.name.en),
          icon: const Icon(Icons.share_rounded),
          label: Text(str.groupShareProduct),
        ),
        const SizedBox(height: 24),
      ],
    );
  }
}
