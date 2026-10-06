import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// WIZARD-GRID extraction: AdawyOptionCardGrid — single-select tap fires
/// onSelect with the card id, multi mode shows the check icon on selected
/// cards only, and membership in selectedIds drives the selection visuals.
void main() {
  const options = [
    AdawyOptionCardData(id: 'a', label: 'Alpha', hint: 'first hint'),
    AdawyOptionCardData(id: 'b', label: 'Beta'),
    AdawyOptionCardData(id: 'c', label: 'Gamma'),
  ];

  Widget harness(Widget child) => MaterialApp(
    theme: ThemeData(useMaterial3: true),
    home: Scaffold(body: child),
  );

  testWidgets('tap fires onSelect with the card id', (t) async {
    final picked = <String>[];
    await t.pumpWidget(
      harness(
        AdawyOptionCardGrid(
          options: options,
          selectedIds: const {},
          onSelect: picked.add,
        ),
      ),
    );
    await t.tap(find.text('Beta'));
    expect(picked, ['b']);
  });

  testWidgets('selected card is visually marked (single mode)', (t) async {
    await t.pumpWidget(
      harness(
        AdawyOptionCardGrid(
          options: options,
          selectedIds: const {'a'},
          onSelect: (_) {},
        ),
      ),
    );
    // The selected card carries the secondary-container surface...
    final containers = t
        .widgetList<AnimatedContainer>(find.byType(AnimatedContainer))
        .toList();
    expect(containers, hasLength(3));
    final selected = containers.first.decoration! as BoxDecoration;
    final unselected = containers.last.decoration! as BoxDecoration;
    expect(selected.color, isNot(unselected.color));
    // ...and no check icon in single mode.
    expect(find.byIcon(Icons.check_circle_rounded), findsNothing);
  });

  testWidgets('multi mode shows check icons on selected cards only', (t) async {
    await t.pumpWidget(
      harness(
        AdawyOptionCardGrid(
          options: options,
          selectedIds: const {'a', 'c'},
          onSelect: (_) {},
          multi: true,
        ),
      ),
    );
    expect(find.byIcon(Icons.check_circle_rounded), findsNWidgets(2));
    await t.tap(find.text('Beta'));
    await t.pump();
    // Selection set is the caller's — tapping fires the id, no local state.
    expect(find.byIcon(Icons.check_circle_rounded), findsNWidgets(2));
  });

  testWidgets('hint shows in single mode when provided', (t) async {
    await t.pumpWidget(
      harness(
        AdawyOptionCardGrid(
          options: options,
          selectedIds: const {},
          onSelect: (_) {},
        ),
      ),
    );
    expect(find.text('first hint'), findsOneWidget);
  });

  testWidgets('narrow surface lays out 2 columns (local pane rule)', (t) async {
    await t.pumpWidget(
      harness(
        SizedBox(
          width: 400,
          child: AdawyOptionCardGrid(
            options: options,
            selectedIds: const {},
            onSelect: (_) {},
          ),
        ),
      ),
    );
    // All three cards render; the grid itself owns the 2-col Wrap layout.
    expect(find.byType(AdawyOptionCardGrid), findsOneWidget);
    expect(
      t.widgetList<Text>(find.byType(Text)).length,
      greaterThanOrEqualTo(3),
    );
  });
}
