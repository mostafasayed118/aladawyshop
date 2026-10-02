import 'package:adawy_l10n/l10n_x.dart';
import 'package:adawy_l10n/app_strings_group.dart';
import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';

import '../../../../../shared/content/group_content_models.dart';

/// By-the-numbers grid for the group's five pinned site stats — the shared
/// adawy_ui `AdawyCountUpGrid` (W4 S-2 extraction of the pack pattern this
/// app had copied verbatim). Column count is a LOCAL decision
/// (LayoutBuilder + adawyGridDelegate — RESPONSIVE_STANDARD): 2 on mobile,
/// 3 on tablet, 5 on desktop.
class GroupStatsGrid extends StatelessWidget {
  final List<GroupStat> stats;

  const GroupStatsGrid({super.key, required this.stats});

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    final labels = {
      'founded': str.groupStatFounded,
      'years': str.groupStatYears,
      'companies': str.groupStatCompanies,
      'businesses': str.groupStatBusinesses,
      'clients': str.groupStatClients,
    };
    return AdawyCountUpGrid(
      padding: EdgeInsets.zero,
      delegateBuilder: (constraints) => adawyGridDelegate(
        constraints.maxWidth,
        mobileColumns: 2,
        tabletColumns: 3,
        desktopColumns: 5,
        childAspectRatio: 1.5,
      ),
      stats: [
        for (final stat in stats)
          AdawyCountUpStat(
            target: stat.value,
            grouped: true,
            suffix: stat.plus ? '+' : '',
            label: labels[stat.id] ?? stat.label.en,
          ),
      ],
    );
  }
}
