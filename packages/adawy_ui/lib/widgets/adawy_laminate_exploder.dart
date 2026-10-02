import 'package:flutter/material.dart';

import 'glass_card.dart';

/// One laminate layer as the exploder renders it — already-resolved strings
/// (the widget is locale-agnostic; apps map their own models to this VM).
class AdawyLaminateLayer {
  final String code;
  final String label;

  const AdawyLaminateLayer({required this.code, required this.label});
}

/// The "wow" laminate explainer: layers start as a tight stack and explode
/// apart — vertical gaps open and each card fans out from center — as the
/// section rises through the viewport. Coupled to the page scroll
/// controller (position listener + own RenderBox), clamped 0..1, and sized
/// by the EXPLODED gap so no frame can overflow. Transform.translate is
/// direction-neutral (symmetric fan), so it behaves identically in AR and EN.
///
/// Easing is the G2 closed form `1 - t³`: Curves.easeOutCubic's bezier
/// solver has endpoint noise that broke strict monotonicity in tests —
/// the closed form is exact (W3 X-1 adoption from group_app).
class AdawyLaminateExploder extends StatefulWidget {
  final ScrollController controller;
  final List<AdawyLaminateLayer> layers;

  const AdawyLaminateExploder({
    super.key,
    required this.controller,
    required this.layers,
  });

  @override
  State<AdawyLaminateExploder> createState() => _AdawyLaminateExploderState();
}

class _AdawyLaminateExploderState extends State<AdawyLaminateExploder> {
  double _explode = 0; // 0 = collapsed, 1 = fully exploded

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _update());
    widget.controller.addListener(_update);
  }

  @override
  void didUpdateWidget(covariant AdawyLaminateExploder old) {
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
    // Collapsed while the section top is still below the fold, fully
    // exploded once it rises to 45% of the viewport height. Closed form
    // of the mirrored cubic — the bezier solver's endpoint noise broke
    // strict monotonicity in the G2 timeline tests; 1 - t³ is exact.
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
                      layer.label,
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
