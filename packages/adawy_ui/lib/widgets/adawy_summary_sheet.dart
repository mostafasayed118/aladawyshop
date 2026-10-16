import 'package:flutter/material.dart';

/// The builder summary bottom-sheet scaffold (W6a): a capped-height sheet
/// with a titleLarge heading and the rows below.
///
/// Extracted from the byte-identical pack `BuilderSummarySheet` and print
/// `PrintBuilderSummarySheet` scaffolds. The apps keep their row
/// COMPUTATION and pass the rendered rows as [child]; the kit owns the
/// SafeArea / 75% height cap / padding / title scaffold, capped at 75% of
/// the viewport height.
class AdawySummarySheet extends StatelessWidget {
  final String title;

  /// The rows widget below the title.
  final Widget child;

  const AdawySummarySheet({
    super.key,
    required this.title,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.75,
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(title, style: tt.titleLarge),
              const SizedBox(height: 16),
              child,
            ],
          ),
        ),
      ),
    );
  }
}
