import 'package:adawy_auth/adawy_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// E1 regression: the pattern trail must repaint as the stroke grows.
///
/// Root cause: [_path] was mutated in place and handed to the painter by
/// identity while `shouldRepaint` compared by identity — every build looked
/// "unchanged" and the trail never repainted. The fix passes a per-build
/// copy, so consecutive painters carry different list identities with
/// growing contents and `shouldRepaint` fires.
void main() {
  Future<void> pumpLock(
    WidgetTester t, {
    required void Function(List<int> path) onCompleted,
  }) => t.pumpWidget(
    // context.str only reads the locale; MaterialApp's built-in
    // DefaultMaterialLocalizations suffice (house pattern from
    // passkey_login_page_test: no flutter_localizations dep in adawy_auth).
    MaterialApp(
      home: Scaffold(
        body: Center(
          child: SizedBox(
            width: 320,
            child: PatternLock(onCompleted: onCompleted),
          ),
        ),
      ),
    ),
  );

  Finder boardPaint() => find.descendant(
    of: find.byType(PatternLock),
    matching: find.byType(CustomPaint),
  );

  // Dot centers for the 320px board (cell = 320/3).
  Offset dot(WidgetTester t, int idx) {
    const cell = 320.0 / 3;
    final topLeft = t.getTopLeft(boardPaint());
    return topLeft +
        Offset((idx % 3) * cell + cell / 2, (idx ~/ 3) * cell + cell / 2);
  }

  dynamic painterOf(WidgetTester t) =>
      t.widget<CustomPaint>(boardPaint()).painter;

  testWidgets('E1: stroke growth yields new painter data + repaint', (t) async {
    var completed = <int>[];
    await pumpLock(t, onCompleted: (p) => completed = p);
    await t.pump();

    final gesture = await t.startGesture(dot(t, 0));
    await gesture.moveTo(dot(t, 1));
    await t.pump();
    final first = painterOf(t);
    expect(List<int>.from(first.path as List), [0, 1]);

    await gesture.moveTo(dot(t, 2));
    await t.pump();
    final second = painterOf(t);
    expect(List<int>.from(second.path as List), [0, 1, 2]);

    // The per-build copy: different list identities, so the framework
    // repaints (the pre-fix code handed the same identity twice → false).
    expect(identical(first.path, second.path), isFalse);
    expect(second.shouldRepaint(first), isTrue);

    await gesture.up();
    await t.pump();
    expect(completed, [0, 1, 2]);
  });
}
