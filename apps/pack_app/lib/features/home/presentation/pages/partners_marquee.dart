part of 'home_sections.dart';

/// Seamless auto-scrolling partner strip: content duplicated once and the
/// offset wraps at half the extent, so the loop has no visible seam.
/// W3: rides the kit [AdawyMarquee] (mode A, 28 px/s driver) — public
/// surface unchanged.
class PartnersMarquee extends StatelessWidget {
  final List<Partner> partners;

  /// Page-level scroll controller. When supplied, the driver pauses while
  /// this strip is scrolled fully out of view and resumes on re-entry.
  /// Null = always runs (back-compat).
  final ScrollController? pageScroll;

  /// Which shell branch this strip lives in (IMP-5a). With the shell's
  /// ActiveBranchScope above it, the driver idles while that scope names a
  /// DIFFERENT branch (this one hidden under the kept-alive IndexedStack)
  /// and runs when it matches. Null = not pinned, always runs (back-compat;
  /// no scope above + no pin = today's behavior).
  final int? branchIndex;

  const PartnersMarquee({
    super.key,
    required this.partners,
    this.pageScroll,
    this.branchIndex,
  });

  @override
  Widget build(BuildContext context) {
    return AdawyMarquee(
      itemCount: partners.length,
      itemBuilder: (ctx, i) => PartnerChip(partner: partners[i]),
      height: 56,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      separatorBuilder: (_) => const SizedBox(width: 10),
      pxPerSecond: 28.0,
      pageScroll: pageScroll,
      branchIndex: branchIndex,
    );
  }
}

class PartnerChip extends StatelessWidget {
  final Partner partner;
  const PartnerChip({super.key, required this.partner});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (partner.logoUrl != null) ...[
            SizedBox(
              width: 28,
              height: 28,
              child: AdawyProductImage(
                imageUrl: partner.logoUrl!,
                assetPrefixes: PackAssetPrefixes.table,
                fit: BoxFit.contain,
                cacheWidth: 56,
                errorWidget: (_, _, _) => Icon(
                  Icons.storefront_rounded,
                  size: 20,
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ),
            const SizedBox(width: 8),
          ],
          Text(partner.name, style: tt.labelMedium),
        ],
      ),
    );
  }
}
