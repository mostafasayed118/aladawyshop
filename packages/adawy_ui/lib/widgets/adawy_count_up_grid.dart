import 'package:flutter/material.dart';

import 'glass_card.dart';

/// One stat of an [AdawyCountUpGrid]: an integer target, an already
/// localized label, and how the number is dressed — [grouped] applies
/// thousands-separator formatting, [suffix] is appended verbatim
/// (' t/yr', '+', ' mm', ...).
class AdawyCountUpStat {
  final int target;
  final String label;
  final bool grouped;
  final String suffix;

  const AdawyCountUpStat({
    required this.target,
    required this.label,
    this.grouped = false,
    this.suffix = '',
  });
}

/// Count-up stats grid (W4 S-2): the stats count up once on first paint,
/// staggered left-to-right via interval curves over ONE shared 1600ms
/// AnimationController (no per-stat timers — deterministic in tests).
/// Honors MediaQuery.disableAnimations (reduced motion = pinned final
/// values). The grid shell is the caller's LOCAL decision per the
/// responsive standard: pass a [delegateBuilder] (width -> delegate) and
/// optionally [padding] (GridView convention: null = MediaQuery padding).
class AdawyCountUpGrid extends StatefulWidget {
  final List<AdawyCountUpStat> stats;
  final SliverGridDelegate Function(BoxConstraints constraints) delegateBuilder;
  final EdgeInsetsGeometry? padding;

  const AdawyCountUpGrid({
    super.key,
    required this.stats,
    required this.delegateBuilder,
    this.padding,
  });

  @override
  State<AdawyCountUpGrid> createState() => _AdawyCountUpGridState();
}

class _AdawyCountUpGridState extends State<AdawyCountUpGrid>
    with SingleTickerProviderStateMixin {
  late final AnimationController _clock = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
  );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      // Reduced motion (and the test binding) pins the clock to the final
      // state — never leave it at zero.
      if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
        _clock.value = 1;
      } else {
        _clock.forward();
      }
    });
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  static String _thousands(int v) {
    final s = v.toString();
    final buf = StringBuffer();
    for (var i = 0; i < s.length; i++) {
      buf.write(s[i]);
      final remaining = s.length - i - 1;
      if (remaining > 0 && remaining % 3 == 0) buf.write(',');
    }
    return buf.toString();
  }

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return LayoutBuilder(
      builder: (context, constraints) => GridView(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        padding: widget.padding,
        gridDelegate: widget.delegateBuilder(constraints),
        children: [
          for (final (i, stat) in widget.stats.indexed)
            GlassCard(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Flexible (loose) both texts: identical layout at scale
                  // 1.0 (natural sizes fit), but at large text scales the
                  // cell absorbs the growth instead of overflowing — the
                  // value wraps, the label ellipsizes.
                  Flexible(
                    child: AnimatedBuilder(
                      animation: _clock,
                      builder: (context, _) {
                        final curve = Interval(
                          0.12 * i,
                          1,
                          curve: Curves.easeOutCubic,
                        );
                        final value =
                            (stat.target * curve.transform(_clock.value))
                                .round();
                        final text = stat.grouped
                            ? '${_thousands(value)}${stat.suffix}'
                            : '$value${stat.suffix}';
                        return Text(
                          text,
                          style: tt.titleLarge?.copyWith(
                            color: scheme.secondary,
                          ),
                          textDirection: TextDirection.ltr,
                        );
                      },
                    ),
                  ),
                  Flexible(
                    child: Text(
                      stat.label,
                      style: tt.labelSmall,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
