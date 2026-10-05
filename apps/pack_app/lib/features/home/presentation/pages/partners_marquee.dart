part of 'home_sections.dart';

/// Seamless auto-scrolling partner strip: content duplicated once and the
/// offset wraps at half the extent, so the loop has no visible seam.
class PartnersMarquee extends StatefulWidget {
  final List<Partner> partners;
  const PartnersMarquee({super.key, required this.partners});

  @override
  State<PartnersMarquee> createState() => _PartnersMarqueeState();
}

class _PartnersMarqueeState extends State<PartnersMarquee>
    with SingleTickerProviderStateMixin {
  late final ScrollController _scroll = ScrollController();
  late final AnimationController _driver = AnimationController(
    vsync: this,
    duration: const Duration(days: 365),
  )..repeat();
  Duration _last = Duration.zero;

  static const _pxPerSecond = 28.0;

  @override
  void initState() {
    super.initState();
    _driver.addListener(_tick);
  }

  void _tick() {
    if (!_scroll.hasClients || !_scroll.position.hasContentDimensions) return;
    final now = _driver.lastElapsedDuration;
    if (now == null) return;
    final delta = (now - _last).inMicroseconds / 1e6 * _pxPerSecond;
    _last = now;
    final half = _scroll.position.maxScrollExtent / 2;
    if (half <= 0) return;
    final next = _scroll.offset + delta;
    _scroll.jumpTo(next >= half ? next - half : next);
  }

  @override
  void dispose() {
    _driver.dispose();
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final all = [...widget.partners, ...widget.partners];
    return SizedBox(
      height: 56,
      child: ListView.separated(
        controller: _scroll,
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: all.length,
        separatorBuilder: (_, _) => const SizedBox(width: 10),
        itemBuilder: (_, i) => PartnerChip(partner: all[i]),
      ),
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
