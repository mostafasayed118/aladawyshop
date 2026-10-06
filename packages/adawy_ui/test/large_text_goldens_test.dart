import 'dart:typed_data';

import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// R3 c1 regression proof (TASK UI-KIT-R3, test session): the four widgets
/// that received text-scaling resilience (pill maxLines+ellipsis, retry-row
/// ConstrainedBox clamp, not-found + empty-state maxLines) must survive
/// textScale 2.0 with ZERO overflow on a narrow surface — captured as
/// goldens so the truncation behavior is visually reviewed, not just
/// exception-free.
///
/// Touch floors (R3 c2): every CTA/button in these widgets keeps a >= 48dp
/// hit target at DEFAULT scale (where the M3 defaults would fall short).
void main() {
  setUpAll(() {
    final base = (goldenFileComparator as LocalFileComparator).basedir;
    goldenFileComparator = _TolerantGoldenComparator(
      base.resolve('large_text_goldens_test.dart'),
    );
  });

  Widget host(
    WidgetTester tester,
    Widget child, {
    double textScale = 1.0,
    Size size = const Size(480, 400),
  }) {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    return MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
        child: Scaffold(body: Center(child: child)),
      ),
    );
  }

  group('large-text goldens (textScale 2.0, no overflow)', () {
    testWidgets('AdawyPill long label truncates inside a narrow slot', (
      tester,
    ) async {
      await tester.pumpWidget(
        host(
          tester,
          SizedBox(
            width: 160,
            child: AdawyPill(
              label: 'Best seller this week only',
              color: const Color(0xFF6750A4),
              onColor: Colors.white,
            ),
          ),
          size: const Size(320, 120),
        ),
      );
      expect(tester.takeException(), isNull);
      await expectLater(
        find.byType(AdawyPill),
        matchesGoldenFile('goldens/adawy_pill_longlabel_scale2.png'),
      );
    });

    testWidgets('AdawyErrorRetryRow message + clamped button survive 2.0', (
      tester,
    ) async {
      await tester.pumpWidget(
        host(
          tester,
          const AdawyErrorRetryRow(
            message: 'No server connection — check your internet and try again',
            actionLabel: 'Retry',
            diagnosticCode: 'networkFallback',
          ),
          size: const Size(480, 220),
        ),
      );
      expect(tester.takeException(), isNull);
      await expectLater(
        find.byType(AdawyErrorRetryRow),
        matchesGoldenFile('goldens/adawy_error_retry_row_scale2.png'),
      );
    });

    testWidgets('AdawyNotFoundView message + code + CTA survive 2.0', (
      tester,
    ) async {
      await tester.pumpWidget(
        host(
          tester,
          const AdawyNotFoundView(
            message: 'No product matches this code on the whole shelf',
            code: 'SHOP-NOPE-1',
            actionLabel: 'Go home',
            onAction: _noop,
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      await expectLater(
        find.byType(AdawyNotFoundView),
        matchesGoldenFile('goldens/adawy_not_found_scale2.png'),
      );
    });

    testWidgets('AdawyEmptyState title + CTA survive 2.0', (tester) async {
      await tester.pumpWidget(
        host(
          tester,
          const AdawyEmptyState(
            title: 'Nothing queued yet — start your first order below',
            actionLabel: 'Browse catalogue',
            onAction: _noop,
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      await expectLater(
        find.byType(AdawyEmptyState),
        matchesGoldenFile('goldens/adawy_empty_state_scale2.png'),
      );
    });
  });

  group('48dp touch floors (default scale, R3 c2)', () {
    Future<Size> buttonSize(WidgetTester tester, Finder finder) async {
      final box = tester.renderObject<RenderBox>(finder);
      return box.size;
    }

    testWidgets('retry-row button keeps a 48x48 floor', (tester) async {
      await tester.pumpWidget(
        host(
          tester,
          const AdawyErrorRetryRow(
            message: 'Something went wrong',
            actionLabel: 'Retry',
            onRetry: _noop,
          ),
          size: const Size(480, 140),
        ),
      );
      final size = await buttonSize(tester, find.byType(FilledButton));
      expect(size.width, greaterThanOrEqualTo(48));
      expect(size.height, greaterThanOrEqualTo(48));
    });

    testWidgets('not-found CTA keeps a 48x48 floor', (tester) async {
      await tester.pumpWidget(
        host(
          tester,
          const AdawyNotFoundView(
            message: 'Nothing here',
            actionLabel: 'Go home',
            onAction: _noop,
          ),
        ),
      );
      final size = await buttonSize(tester, find.byType(FilledButton));
      expect(size.width, greaterThanOrEqualTo(48));
      expect(size.height, greaterThanOrEqualTo(48));
    });

    testWidgets('empty-state CTA keeps a 48x48 floor', (tester) async {
      await tester.pumpWidget(
        host(
          tester,
          const AdawyEmptyState(
            title: 'Nothing here',
            actionLabel: 'Browse',
            onAction: _noop,
          ),
        ),
      );
      final size = await buttonSize(tester, find.byType(FilledButton));
      expect(size.width, greaterThanOrEqualTo(48));
      expect(size.height, greaterThanOrEqualTo(48));
    });

    testWidgets('section-header action keeps a 48dp height floor', (
      tester,
    ) async {
      await tester.pumpWidget(
        host(
          tester,
          const SectionHeader(
            title: 'Catalogue',
            action: 'See all',
            onAction: _noop,
          ),
          size: const Size(480, 120),
        ),
      );
      // flutter_animate stagger (400ms) must finish or its timer pends.
      await tester.pump(const Duration(milliseconds: 500));
      final size = await buttonSize(tester, find.byType(TextButton));
      expect(size.height, greaterThanOrEqualTo(48));
    });
  });
}

void _noop() {}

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
