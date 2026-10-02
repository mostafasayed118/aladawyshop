import 'package:adawy_l10n/l10n_x.dart';
import 'package:adawy_l10n/app_strings_group.dart';
import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';

import '../../../../../shared/content/group_content_models.dart';

String thousands(int v) {
  final s = v.toString();
  final buf = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    buf.write(s[i]);
    final remaining = s.length - i - 1;
    if (remaining > 0 && remaining % 3 == 0) buf.write(',');
  }
  return buf.toString();
}

/// By-the-numbers grid for the group's five pinned site stats. The pack_app
/// _NumbersGrid pattern reused EXACTLY: the five stats count up once on
/// first paint, staggered by per-index Interval curves over ONE shared
/// AnimationController (no per-stat timers, so tests stay deterministic).
/// Honors MediaQuery.disableAnimations (reduced motion pins to final value).
/// Column count is a LOCAL decision (LayoutBuilder + adawyGridDelegate —
/// RESPONSIVE_STANDARD): 2 on mobile, 3 on tablet, 5 on desktop.
class GroupStatsGrid extends StatefulWidget {
  final List<GroupStat> stats;

  const GroupStatsGrid({super.key, required this.stats});

  @override
  State<GroupStatsGrid> createState() => _GroupStatsGridState();
}

class _GroupStatsGridState extends State<GroupStatsGrid>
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

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    final tt = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final labels = {
      'founded': str.groupStatFounded,
      'years': str.groupStatYears,
      'companies': str.groupStatCompanies,
      'businesses': str.groupStatBusinesses,
      'clients': str.groupStatClients,
    };
    return LayoutBuilder(
      builder: (context, constraints) => GridView(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        padding: EdgeInsets.zero,
        gridDelegate: adawyGridDelegate(
          constraints.maxWidth,
          mobileColumns: 2,
          tabletColumns: 3,
          desktopColumns: 5,
          childAspectRatio: 1.5,
        ),
        children: [
          for (final (i, stat) in widget.stats.indexed)
            GlassCard(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AnimatedBuilder(
                    animation: _clock,
                    builder: (context, _) {
                      final curve = Interval(
                        0.12 * i,
                        1,
                        curve: Curves.easeOutCubic,
                      );
                      final value = (stat.value * curve.transform(_clock.value))
                          .round();
                      final text = '${thousands(value)}${stat.plus ? '+' : ''}';
                      return Text(
                        text,
                        style: tt.titleLarge?.copyWith(color: scheme.secondary),
                        textDirection: TextDirection.ltr,
                      );
                    },
                  ),
                  Text(
                    labels[stat.id] ?? stat.label.en,
                    style: tt.labelSmall,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
