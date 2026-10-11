import 'package:adawy_l10n/l10n_x.dart';
import 'package:flutter/material.dart';

/// Custom 3x3 pattern lock  no extra dependency, animated.
/// Theme-aware dots so it stays visible in light & dark modes.
class PatternLock extends StatefulWidget {
  final ValueChanged<List<int>> onCompleted;
  const PatternLock({super.key, required this.onCompleted});

  @override
  State<PatternLock> createState() => _PatternLockState();
}

class _PatternLockState extends State<PatternLock> {
  final List<int> _path = [];
  final Set<int> _set = {};

  void _add(Offset local, double size) {
    final cell = size / 3;
    final col = (local.dx / cell).floor().clamp(0, 2);
    final row = (local.dy / cell).floor().clamp(0, 2);
    final idx = row * 3 + col;
    if (!_set.contains(idx)) {
      setState(() {
        _set.add(idx);
        _path.add(idx);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    return LayoutBuilder(
      builder: (_, c) {
        final size = c.maxWidth.clamp(240.0, 320.0);
        return Column(
          children: [
            GestureDetector(
              onPanStart: (d) => _add(d.localPosition, size),
              onPanUpdate: (d) => _add(d.localPosition, size),
              onPanEnd: (_) {
                widget.onCompleted(List.of(_path));
                setState(() {
                  _path.clear();
                  _set.clear();
                });
              },
              child: CustomPaint(
                size: Size(size, size),
                // E1: the painter must see a NEW list identity per build —
                // [_path] is mutated in place (add/clear) and
                // [shouldRepaint] compares by identity, so passing the live
                // list meant the trail never repainted. A per-build copy
                // makes every stroke produce a repaint.
                painter: _PatternPainter(
                  List.of(_path),
                  scheme.secondary,
                  scheme.outline,
                ),
              ),
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: scheme.surfaceContainerHighest.withValues(alpha: 0.5),
                borderRadius: BorderRadius.circular(99),
              ),
              child: Text(
                '${context.str.patternDots}: ${_path.isEmpty ? '···' : _path.join(' → ')}',
                style: tt.labelMedium?.copyWith(color: scheme.onSurfaceVariant),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _PatternPainter extends CustomPainter {
  final List<int> path;
  final Color activeColor;
  final Color idleColor;
  _PatternPainter(this.path, this.activeColor, this.idleColor);

  Offset _pos(int i, double s) {
    final cell = s / 3;
    return Offset((i % 3) * cell + cell / 2, (i ~/ 3) * cell + cell / 2);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final dot = Paint()..color = idleColor;
    final active = Paint()..color = activeColor;
    for (var i = 0; i < 9; i++) {
      canvas.drawCircle(
        _pos(i, size.width),
        path.contains(i) ? 16 : 10,
        path.contains(i) ? active : dot,
      );
    }
    if (path.length > 1) {
      final p = Path();
      p.moveTo(
        _pos(path.first, size.width).dx,
        _pos(path.first, size.width).dy,
      );
      for (var i = 1; i < path.length; i++) {
        p.lineTo(_pos(path[i], size.width).dx, _pos(path[i], size.width).dy);
      }
      canvas.drawPath(
        p,
        Paint()
          ..color = activeColor
          ..strokeWidth = 4
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _PatternPainter old) => old.path != path;
}
