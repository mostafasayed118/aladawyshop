part of '../pages/catalog_page.dart';

/// CATALOG-UX round 10 (B10-4): the "most ordered" strip — top-3 products
/// mined from the quote history (read-time join through CatalogCubit).
/// The future is computed ONCE per State (rebuilds never re-query); a
/// history-less worker sees nothing (SizedBox.shrink).
///
/// B4b-5: optional constructor injection seam (house ScanPage/scannerBuilder
/// precedent) — production resolves via GetIt; tests inject fakes. The
/// parent (catalog_page.dart) is untouched — the param is optional.
class _MostOrderedRow extends StatefulWidget {
  final void Function(Product p) onOpen;
  final MostOrderedQuery? mostOrderedQuery;

  // The seam is exercised by tests constructing the widget directly —
  // the parent call site (catalog_page.dart) stays unchanged.
  // ignore: unused_element_parameter
  const _MostOrderedRow({required this.onOpen, this.mostOrderedQuery});

  @override
  State<_MostOrderedRow> createState() => _MostOrderedRowState();
}

class _MostOrderedRowState extends State<_MostOrderedRow> {
  Future<List<MostOrderedEntry>>? _future;

  // B4b-5: service edge — a constructor-passed instance ALWAYS wins
  // (test fakes), otherwise resolve via GetIt (production).
  MostOrderedQuery get _query =>
      widget.mostOrderedQuery ?? sl<MostOrderedQuery>();

  Future<List<MostOrderedEntry>> _load() async {
    // Capture the cubit BEFORE any await (no BuildContext across gaps).
    final catalog = context.read<CatalogCubit>();
    // SHOP-PERF P4: the quote-history orchestration moved behind the
    // MostOrderedQuery seam (quote/services — pages never touch the quote
    // repositories directly, TASK 34-P5 rule). The shelf join stays the
    // sanctioned CatalogCubit read.
    final shelf = {for (final p in await catalog.allProducts()) p.id: p};
    // B11-4: cancelled + >30-day-old quotes no longer shape the row.
    return _query.load(shelf: shelf);
  }

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    final tt = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return FutureBuilder<List<MostOrderedEntry>>(
      future: _future ??= _load(),
      builder: (context, snap) {
        final entries = snap.data ?? const <MostOrderedEntry>[];
        if (entries.isEmpty) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                str.mostOrdered,
                style: tt.titleSmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              SizedBox(
                height: 112,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: entries.length,
                  itemBuilder: (_, i) {
                    final e = entries[i];
                    return InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () => widget.onOpen(e.product),
                      child: SizedBox(
                        width: 92,
                        child: Column(
                          children: [
                            SizedBox(
                              height: 72,
                              width: 72,
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(12),
                                child: AdawyProductImage(
                                  imageUrl: e.product.imagePath,
                                  // Decode at display size (72 thumb × DPR,
                                  // capped at the 600px master) — DPR-derived
                                  // beats a fixed 144 on dpr-3 screens.
                                  cacheWidth:
                                      (72 *
                                              MediaQuery.devicePixelRatioOf(
                                                context,
                                              ))
                                          .round()
                                          .clamp(1, 600),
                                ),
                              ),
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            // maxLines:1 — AHEM wrap-starvation family.
                            Text(
                              str.productName(
                                e.product.nameAr,
                                e.product.nameEn,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: tt.labelSmall,
                            ),
                            Text(
                              '×${e.totalQty}',
                              style: tt.labelSmall?.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                  separatorBuilder: (_, _) => const SizedBox(width: 8),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
