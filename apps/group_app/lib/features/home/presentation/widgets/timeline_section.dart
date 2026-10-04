import 'package:adawy_l10n/app_strings_group.dart';
import 'package:adawy_l10n/l10n_x.dart';
import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';

import '../../../../../shared/content/group_content_models.dart';

/// Pure reveal math, extracted for the clamp test (G2 DoD): the section's
/// top edge (viewport-relative) and the viewport height map to an explode
/// factor in 0..1 — collapsed while the section is still below the fold,
/// fully exploded once its top rises to 45% of the viewport. Never throws
/// for degenerate viewports (clamped both ways). The ease is the exact
/// easeOutCubic formula (1-(1-t)^3) computed inline — Curves.easeOutCubic's
/// bezier SOLVER has endpoint noise (transform(0.9999) can dip BELOW
/// transform(1.0)), which broke a strict monotonicity assertion; the closed
/// form is perfectly monotone and identical at the pinned endpoints.
double timelineExplodeFactor(double sectionTopDy, double viewportHeight) {
  if (viewportHeight <= 0) return 0;
  final t = ((sectionTopDy - viewportHeight * 0.45) / (viewportHeight * 0.55))
      .clamp(0.0, 1.0);
  // easeOutCubic(1-t) = 1 - (1-(1-t))^3 = 1 - t^3, in closed form —
  // monotone, exact endpoints, no bezier-solver endpoint noise.
  return (1 - t * t * t).clamp(0.0, 1.0);
}

/// The laminate-exploder spirit applied to the 1971→today story: the six
/// milestones start as a tight stack and explode apart — vertical gaps open
/// and each card fans out from center — as the section rises through the
/// viewport. Coupled to the page ScrollController (position listener + own
/// RenderBox), clamped 0..1 via [timelineExplodeFactor], and sized by the
/// EXPLODED gap so no frame can overflow. Transform.translate with a
/// symmetric fan is direction-neutral: identical in AR (RTL) and EN.
class TimelineSection extends StatefulWidget {
  final ScrollController controller;
  final List<TimelineMilestone> milestones;

  const TimelineSection({
    super.key,
    required this.controller,
    required this.milestones,
  });

  @override
  State<TimelineSection> createState() => _TimelineSectionState();
}

class _TimelineSectionState extends State<TimelineSection> {
  double _explode = 0; // 0 = collapsed, 1 = fully exploded

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _update());
    widget.controller.addListener(_update);
  }

  @override
  void didUpdateWidget(covariant TimelineSection old) {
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
    final e = timelineExplodeFactor(
      box.localToGlobal(Offset.zero).dy,
      widget.controller.position.viewportDimension,
    );
    if ((e - _explode).abs() > 0.002) setState(() => _explode = e);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_update);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final locale = Localizations.localeOf(context).languageCode;
    final tt = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final gap = 4.0 + 14.0 * _explode;
    final n = widget.milestones.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, m) in widget.milestones.indexed) ...[
          if (i > 0) SizedBox(height: gap),
          Transform.translate(
            offset: Offset((i - (n - 1) / 2) * 10 * (1 - _explode), 0),
            child: GlassCard(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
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
                      m.year == 'present'
                          ? context.str.groupTimelineToday
                          : m.year,
                      style: tt.labelMedium?.copyWith(color: scheme.secondary),
                      textDirection: TextDirection.ltr,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          m.title.byLocale(locale),
                          style: tt.titleSmall,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          m.body.byLocale(locale),
                          style: tt.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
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
