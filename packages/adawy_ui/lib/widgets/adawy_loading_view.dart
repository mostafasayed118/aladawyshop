import 'package:flutter/material.dart';

/// Centered indeterminate progress spinner (TASK REUSE-W3): the shared
/// replacement for the hand-rolled `Center(child: CircularProgressIndicator())`
/// idiom used as a page/section loading state across the apps.
///
/// Use when a whole surface (page body, sliver section, conditional branch)
/// is waiting on data. For legacy skeleton placeholders that simulate the
/// content layout while it loads, keep [AdawySkeleton] instead — a spinner
/// says "waiting", a skeleton says "shaped content is coming".
///
/// HARD RULE 2: it carries NO parameters (size/color/message) on purpose —
/// the spinner inherits the ambient [ThemeData.colorScheme], so light/dark
/// theming stays correct for free. Sites needing a custom variant (determinate
/// value, inline strokeWidth 2, fixed size) are deliberately NOT adoptable and
/// keep their local expression.
class AdawyLoadingView extends StatelessWidget {
  const AdawyLoadingView({super.key});

  @override
  Widget build(BuildContext context) {
    return const Center(child: CircularProgressIndicator());
  }
}
