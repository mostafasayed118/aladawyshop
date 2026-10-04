import 'package:adawy_l10n/l10n_x.dart';
import 'package:flutter/material.dart';

/// TASK PRINT-R1: step progress header — "step x of N" counter (LTR
/// numeral, RTL-safe) over a row of N segments, one filled per elapsed
/// step. Replaces the continuous LinearProgressIndicator: filled segments
/// read as discrete steps at a glance. Reads only the cubit state fields
/// the wizard already carries ([step] / [stepCount]).
class PrintStepProgressHeader extends StatelessWidget {
  final int step;
  final int stepCount;

  const PrintStepProgressHeader({
    super.key,
    required this.step,
    required this.stepCount,
  });

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    final tt = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 250),
              child: Text(
                '0${step + 1}',
                key: ValueKey(step),
                style: tt.titleLarge?.copyWith(color: scheme.secondary),
                // RTL lesson: the step counter stays LTR in Arabic.
                textDirection: TextDirection.ltr,
              ),
            ),
            Text(
              ' ${str.printStepOf} 0$stepCount',
              style: tt.labelLarge?.copyWith(color: scheme.onSurfaceVariant),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            for (var i = 0; i < stepCount; i++) ...[
              if (i > 0) const SizedBox(width: 4),
              Expanded(
                child: AnimatedContainer(
                  key: Key('printProgressSegment$i'),
                  height: 4,
                  duration: const Duration(milliseconds: 250),
                  curve: Curves.easeOutCubic,
                  decoration: BoxDecoration(
                    color: i <= step
                        ? scheme.secondary
                        : scheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }
}
