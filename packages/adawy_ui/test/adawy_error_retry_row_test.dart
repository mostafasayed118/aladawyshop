import 'dart:typed_data';

import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUpAll(() {
    final base = (goldenFileComparator as LocalFileComparator).basedir;
    goldenFileComparator = _TolerantGoldenComparator(
      base.resolve('adawy_error_retry_row_test.dart'),
    );
  });

  Widget host(Widget child) => MaterialApp(
    home: Scaffold(body: Center(child: child)),
  );

  tearDown(() {
    AdawyErrorRetryRow.showDiagnosticCodes = true; // kDebugMode default
  });

  testWidgets('renders icon + message + retry button; tap fires onRetry', (
    tester,
  ) async {
    var taps = 0;
    await tester.pumpWidget(
      host(
        AdawyErrorRetryRow(
          message: 'Something went wrong',
          actionLabel: 'Retry',
          onRetry: () => taps++,
          diagnosticCode: 'networkFallback',
        ),
      ),
    );
    expect(find.byIcon(Icons.error_outline_rounded), findsOneWidget);
    expect(find.text('Something went wrong'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
    // Debug test env: the diagnostic code is visible.
    expect(find.text('[networkFallback]'), findsOneWidget);
    await tester.tap(find.text('Retry'));
    expect(taps, 1);
  });

  testWidgets('no actionLabel renders no button and no diagnostic code', (
    tester,
  ) async {
    await tester.pumpWidget(
      host(const AdawyErrorRetryRow(message: 'Sync failed')),
    );
    expect(find.byType(FilledButton), findsNothing);
    expect(find.byIcon(Icons.error_outline_rounded), findsOneWidget);
    expect(find.text('Sync failed'), findsOneWidget);
  });

  testWidgets('release build (static seam off) hides the diagnostic code', (
    tester,
  ) async {
    AdawyErrorRetryRow.showDiagnosticCodes = false;
    await tester.pumpWidget(
      host(
        const AdawyErrorRetryRow(
          message: 'Something went wrong',
          diagnosticCode: 'networkFallback',
        ),
      ),
    );
    expect(find.text('[networkFallback]'), findsNothing);
    expect(find.textContaining('networkFallback'), findsNothing);
  });

  testWidgets('narrow surface does not overflow (AHEM wrap-starvation)', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 120);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      host(
        const AdawyErrorRetryRow(
          message: 'No server connection — check your internet and try again',
          actionLabel: 'Retry',
          diagnosticCode: 'networkFallback',
        ),
      ),
    );
    expect(tester.takeException(), isNull);
  });

  group('goldens', () {
    Future<void> pumpGolden(
      WidgetTester tester,
      Widget child,
      Size size,
    ) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: Center(child: child)),
        ),
      );
    }

    testWidgets('debug row with diagnostic code', (tester) async {
      await pumpGolden(
        tester,
        const AdawyErrorRetryRow(
          message: 'Something went wrong',
          actionLabel: 'Retry',
          diagnosticCode: 'networkFallback',
        ),
        const Size(480, 140),
      );
      await expectLater(
        find.byType(AdawyErrorRetryRow),
        matchesGoldenFile('goldens/adawy_error_retry_row_debug.png'),
      );
    });

    testWidgets('compact row without code or button', (tester) async {
      await pumpGolden(
        tester,
        const AdawyErrorRetryRow(message: 'Sync failed'),
        const Size(480, 140),
      );
      await expectLater(
        find.byType(AdawyErrorRetryRow),
        matchesGoldenFile('goldens/adawy_error_retry_row_compact.png'),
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
