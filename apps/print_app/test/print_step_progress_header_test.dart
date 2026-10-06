import 'dart:typed_data';

import 'package:adawy_l10n/app_strings.dart';
import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:print_app/features/builder/presentation/widgets/print_step_progress_header.dart';

/// TASK PRINT-R1 commit 1 — step progress header: "step x of 5" counter +
/// one filled segment per elapsed step (replaces the continuous bar).
void main() {
  setUpAll(() {
    final base = (goldenFileComparator as LocalFileComparator).basedir;
    goldenFileComparator = _TolerantGoldenComparator(
      base.resolve('print_step_progress_header_test.dart'),
    );
  });

  group('PrintStepProgressHeader', () {
    final str = AppStrings('ar');

    Widget harness(int step, int stepCount) => MaterialApp(
      theme: AppTheme.light(),
      home: Directionality(
        textDirection: TextDirection.rtl,
        // Dep-free AR locale (flutter_localizations is not a print dep):
        // a nested Localizations resolves context.str to AppStrings('ar').
        child: Localizations(
          locale: const Locale('ar'),
          delegates: const [
            DefaultMaterialLocalizations.delegate,
            DefaultWidgetsLocalizations.delegate,
          ],
          child: Scaffold(
            body: Padding(
              padding: const EdgeInsets.all(16),
              child: PrintStepProgressHeader(step: step, stepCount: stepCount),
            ),
          ),
        ),
      ),
    );

    Color segmentFill(WidgetTester tester, int i) {
      final container = tester.widget<AnimatedContainer>(
        find.byKey(Key('printProgressSegment$i')),
      );
      return (container.decoration as BoxDecoration).color!;
    }

    testWidgets('renders the step counter (x of N) with N segments', (
      tester,
    ) async {
      await tester.pumpWidget(harness(0, 5));
      expect(find.text('01'), findsOneWidget);
      expect(find.textContaining(str.printStepOf), findsOneWidget);
      expect(
        find.byKey(ValueKey(0)),
        findsOneWidget,
        reason: 'counter text carries a per-step ValueKey (AnimatedSwitcher)',
      );
      for (var i = 0; i < 5; i++) {
        expect(find.byKey(Key('printProgressSegment$i')), findsOneWidget);
      }
    });

    testWidgets('segments 0..step are filled, the rest are unfilled', (
      tester,
    ) async {
      await tester.pumpWidget(harness(2, 5));
      final scheme = Theme.of(
        tester.element(find.byType(Scaffold)),
      ).colorScheme;
      expect(segmentFill(tester, 0), scheme.secondary);
      expect(segmentFill(tester, 1), scheme.secondary);
      expect(segmentFill(tester, 2), scheme.secondary);
      expect(segmentFill(tester, 3), scheme.surfaceContainerHighest);
      expect(segmentFill(tester, 4), scheme.surfaceContainerHighest);
    });

    testWidgets('last step: every segment is filled', (tester) async {
      await tester.pumpWidget(harness(4, 5));
      final scheme = Theme.of(
        tester.element(find.byType(Scaffold)),
      ).colorScheme;
      for (var i = 0; i < 5; i++) {
        expect(segmentFill(tester, i), scheme.secondary);
      }
    });

    testWidgets('golden: header at step 1 of 5 (AR)', (tester) async {
      await tester.pumpWidget(harness(1, 5));
      await expectLater(
        find.byType(PrintStepProgressHeader),
        matchesGoldenFile('goldens/print_step_progress_header_ar.png'),
      );
    });
  });
}

/// Cross-OS pixel tolerance for goldens (GOLDEN-CI-FIX): goldens are authored
/// on Windows while CI runs Linux — font rasterization differs, so
/// byte-identical pixels were never achievable on CI. These goldens guard
/// LAYOUT/overflow regressions, not pixel identity: failures above the 2%
/// pixel-diff tolerance stay loud and print the actual diff rate.
class _TolerantGoldenComparator extends LocalFileComparator {
  _TolerantGoldenComparator(super.testFile);

  static const double _maxDiffRate = 0.02;

  @override
  Future<bool> compare(Uint8List imageBytes, Uri golden) async {
    final result = await GoldenFileComparator.compareLists(
      imageBytes,
      await getGoldenBytes(golden),
    );
    if (result.passed || result.diffPercent <= _maxDiffRate) {
      return true;
    }
    final error =
        'Golden "$golden" diff rate '
        '${(result.diffPercent * 100).toStringAsFixed(4)}% exceeds the '
        '${_maxDiffRate * 100}% cross-OS rasterization tolerance '
        '(GOLDEN-CI-FIX) — layout regression, inspect the failure diff.\n'
        '${await generateFailureOutput(result, golden, basedir)}';
    result.dispose();
    throw FlutterError(error);
  }
}
