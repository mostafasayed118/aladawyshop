import 'package:flutter_test/flutter_test.dart';
import 'package:group_app/features/home/presentation/widgets/timeline_section.dart';

/// G2 gate: the timeline explode factor must ALWAYS clamp to 0..1 — no
/// scroll position, no viewport size may push it out of range (the
/// laminate-exploder lesson: sized/clamped so no frame can overflow).
void main() {
  group('timelineExplodeFactor clamps 0..1', () {
    test('section far below the fold → fully collapsed (0)', () {
      expect(timelineExplodeFactor(20000, 600), 0.0);
      expect(timelineExplodeFactor(600 * 2, 600), 0.0);
    });

    test('section far above (scrolled past) → fully exploded (1)', () {
      expect(timelineExplodeFactor(-10000, 600), 1.0);
      expect(timelineExplodeFactor(600 * 0.45, 600), 1.0);
    });

    test('monotone: e falls 1→0 as the section sinks below the fold', () {
      final values = [
        for (var dy = -500.0; dy <= 1500; dy += 5)
          timelineExplodeFactor(dy, 600),
      ];
      // dy rises → the section sinks → the explode factor must never rise.
      for (var i = 1; i < values.length; i++) {
        expect(values[i], lessThanOrEqualTo(values[i - 1]));
      }
      expect(values.first, 1.0);
      expect(values.last, 0.0);
    });

    test('every sampled position stays within 0..1 (no NaN, no >1, no <0)',
        () {
      for (var dy = -100000.0; dy <= 100000; dy += 137.0) {
        final e = timelineExplodeFactor(dy, 812);
        expect(e, inInclusiveRange(0.0, 1.0));
      }
    });

    test('degenerate viewports never explode (guard against 0-division)',
        () {
      expect(timelineExplodeFactor(0, 0), 0.0);
      expect(timelineExplodeFactor(100, 0), 0.0);
      expect(timelineExplodeFactor(100, -50), 0.0);
    });
  });
}
