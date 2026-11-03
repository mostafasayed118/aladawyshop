import 'dart:ui' show Tristate;

import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// NAV-TEST session: coverage for the kit's glass-morph bottom navigation.
/// The widget doc (widgets/adawy_bottom_nav.dart) is the adopted contract:
/// active capsule = primaryContainer beside-icon label, badge = error pill
/// over the icon's top-end via PositionedDirectional (never shifts the
/// icon), taps fire AdawyHaptics.selection then onTap, plain Row mirrors
/// in RTL, 48px tap areas, Semantics(button+selected+label) per destination.
void main() {
  const destinations = [
    AdawyNavDestination(
      icon: Icons.home_outlined,
      selectedIcon: Icons.home,
      label: 'Home',
    ),
    AdawyNavDestination(
      icon: Icons.search_outlined,
      selectedIcon: Icons.search,
      label: 'Search',
    ),
    AdawyNavDestination(icon: Icons.person_outlined, label: 'Profile'),
  ];

  /// Stateful host shell  the real usage shape: the host owns
  /// [AdawyBottomNav.currentIndex] and rebuilds it from onTap.
  Future<void> pumpNav(
    WidgetTester tester, {
    required List<AdawyNavDestination> destinations,
    int currentIndex = 0,
    TextDirection textDirection = TextDirection.ltr,
    ValueChanged<int>? onTap,
  }) async {
    await tester.pumpWidget(
      _NavShell(
        destinations: destinations,
        currentIndex: currentIndex,
        textDirection: textDirection,
        onTap: onTap,
      ),
    );
    await tester.pump();
  }

  /// A capsule/pill is an inner [Container] built by the widget's
  /// [AnimatedContainer]/badge [Container]  matched by its exact
  /// decoration color (no colorScheme hardcoding: read at runtime).
  Finder containersWithColor(Color color) => find.byWidgetPredicate(
    (widget) =>
        widget is Container &&
        widget.decoration is BoxDecoration &&
        (widget.decoration! as BoxDecoration).color == color,
  );

  ColorScheme schemeOf(WidgetTester tester) =>
      Theme.of(tester.element(find.byType(AdawyBottomNav))).colorScheme;

  testWidgets('tapping a destination morphs the filled capsule onto it and '
      'deactivates the old one', (tester) async {
    await pumpNav(tester, destinations: destinations, currentIndex: 0);
    final scheme = schemeOf(tester);

    // Initial: Home holds the single primaryContainer capsule with its
    // filled selectedIcon + label; Search is icon-only.
    final capsules = containersWithColor(scheme.primaryContainer);
    expect(capsules, findsOneWidget);
    expect(
      find.descendant(of: capsules, matching: find.byIcon(Icons.home)),
      findsOneWidget,
    );
    expect(find.byIcon(Icons.home_outlined), findsNothing);
    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Search'), findsNothing);
    // One AnimatedSwitcher per destination drives the 250ms cross-fade.
    expect(
      find.byType(AnimatedSwitcher),
      findsAtLeastNWidgets(destinations.length),
    );

    await tester.tap(find.byIcon(Icons.search_outlined));
    // Double-pump past the 250ms transitions (no pumpAndSettle).
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    // The morph: exactly one capsule again, now wrapping Search.
    final newCapsules = containersWithColor(scheme.primaryContainer);
    expect(newCapsules, findsOneWidget);
    expect(
      find.descendant(of: newCapsules, matching: find.byIcon(Icons.search)),
      findsOneWidget,
    );
    // The old destination deactivated: filled Home icon gone, outlined
    // back, Home label gone, Search label beside the icon now.
    expect(find.byIcon(Icons.home), findsNothing);
    expect(find.byIcon(Icons.home_outlined), findsOneWidget);
    expect(find.text('Home'), findsNothing);
    expect(find.text('Search'), findsOneWidget);
  });

  testWidgets('badges render 3 and 99+ pills; a null badge renders nothing', (
    tester,
  ) async {
    final badgeDestinations = [
      const AdawyNavDestination(
        icon: Icons.home_outlined,
        label: 'Home',
        badge: 3,
      ),
      const AdawyNavDestination(icon: Icons.search_outlined, label: 'Search'),
      const AdawyNavDestination(
        icon: Icons.person_outlined,
        label: 'Profile',
        badge: 150,
      ),
    ];
    await pumpNav(tester, destinations: badgeDestinations, currentIndex: 0);
    final scheme = schemeOf(tester);

    expect(find.text('3'), findsOneWidget);
    // 150 clamps to the 99+ overflow pill.
    expect(find.text('99+'), findsOneWidget);
    expect(find.text('150'), findsNothing);
    // Exactly two error pills  the null-badge destination renders none.
    expect(containersWithColor(scheme.error), findsNWidgets(2));
  });

  testWidgets('a badge never shifts the icon position', (tester) async {
    final unbadged = [
      destinations[0],
      destinations[1],
      const AdawyNavDestination(icon: Icons.person_outlined, label: 'Profile'),
    ];
    final badged = [
      destinations[0],
      destinations[1],
      const AdawyNavDestination(
        icon: Icons.person_outlined,
        label: 'Profile',
        badge: 3,
      ),
    ];

    await pumpNav(tester, destinations: unbadged, currentIndex: 2);
    final rectWithoutBadge = tester.getRect(find.byIcon(Icons.person_outlined));

    await pumpNav(tester, destinations: badged, currentIndex: 2);
    final rectWithBadge = tester.getRect(find.byIcon(Icons.person_outlined));

    // Stack+PositionedDirectional overhang: identical icon rect.
    expect(rectWithBadge, rectWithoutBadge);
  });

  testWidgets(
    'one tap fires exactly one selection haptic and reports the index',
    (tester) async {
      final hapticCalls = <(String, Object?)>[];
      final tapped = <int>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (call) async {
            if (call.method.startsWith('HapticFeedback')) {
              hapticCalls.add((call.method, call.arguments));
            }
            return null;
          });
      addTearDown(
        () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, null),
      );

      await pumpNav(
        tester,
        destinations: destinations,
        currentIndex: 0,
        onTap: tapped.add,
      );

      await tester.tap(find.byIcon(Icons.search_outlined));
      await tester.pump();

      // Exactly ONE selection click on the kit channel contract.
      expect(hapticCalls, [
        ('HapticFeedback.vibrate', 'HapticFeedbackType.selectionClick'),
      ]);
      expect(tapped, [1]);
    },
  );

  testWidgets('rtl mirrors the destination order and the badge side', (
    tester,
  ) async {
    final badgeDestinations = [
      const AdawyNavDestination(
        icon: Icons.home_outlined,
        label: 'Home',
        badge: 3,
      ),
      destinations[1],
      destinations[2],
    ];
    await pumpNav(
      tester,
      destinations: badgeDestinations,
      currentIndex: 0,
      textDirection: TextDirection.rtl,
    );
    final scheme = schemeOf(tester);

    // First destination renders on the mirrored (right) side.
    final homeRect = tester.getRect(find.byIcon(Icons.home_outlined));
    final searchRect = tester.getRect(find.byIcon(Icons.search_outlined));
    expect(homeRect.left, greaterThan(searchRect.left));

    // The directional-end badge lands left of the icon in RTL.
    final pills = containersWithColor(scheme.error);
    expect(pills, findsOneWidget);
    expect(tester.getRect(pills).center.dx, lessThan(homeRect.center.dx));
  });

  testWidgets('every destination tap area is at least 48 logical px tall', (
    tester,
  ) async {
    await pumpNav(tester, destinations: destinations, currentIndex: 0);

    // The destination GestureDetector is the only opaque one (Tooltip's
    // inner gesture detector is deferToChild).
    final finder = find.byWidgetPredicate(
      (widget) =>
          widget is GestureDetector &&
          widget.behavior == HitTestBehavior.opaque,
    );
    final rects = tester
        .widgetList<GestureDetector>(finder)
        .map((widget) => tester.getRect(find.byWidget(widget)))
        .toList();
    expect(rects.length, destinations.length);
    for (final rect in rects) {
      expect(rect.height, greaterThanOrEqualTo(48));
      expect(rect.width, greaterThan(0));
    }
  });

  testWidgets('each destination exposes button/selected semantics + label', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await pumpNav(tester, destinations: destinations, currentIndex: 0);

    void assertDestination(IconData icon, String label, bool selected) {
      // Authored contract: the destination's own Semantics configuration.
      final own = tester
          .widgetList<Semantics>(
            find.ancestor(
              of: find.byIcon(icon),
              matching: find.byWidgetPredicate((w) => w is Semantics),
            ),
          )
          .singleWhere((s) => s.properties.button == true);
      expect(own.properties.label, label);
      expect(own.properties.selected, selected);

      // Live node: the flags survive the merge. (The node label is
      // non-atomic for active destinations  the capsule's Text merges a
      // second label contribution in  so it is pinned widget-level above.)
      final node = tester.getSemantics(find.byIcon(icon));
      expect(node.flagsCollection.isButton, isTrue);
      expect(
        node.flagsCollection.isSelected,
        selected ? Tristate.isTrue : Tristate.isFalse,
      );
    }

    assertDestination(Icons.home, 'Home', true);
    assertDestination(Icons.search_outlined, 'Search', false);
    assertDestination(Icons.person_outlined, 'Profile', false);
    semantics.dispose();
  });
}

/// Host shell: owns the active index and rebuilds the bar on tap —
/// mirrors how a Scaffold host consumes [AdawyBottomNav.onTap].
class _NavShell extends StatefulWidget {
  const _NavShell({
    required this.destinations,
    required this.currentIndex,
    this.textDirection = TextDirection.ltr,
    this.onTap,
  });

  final List<AdawyNavDestination> destinations;
  final int currentIndex;
  final TextDirection textDirection;
  final ValueChanged<int>? onTap;

  @override
  State<_NavShell> createState() => _NavShellState();
}

class _NavShellState extends State<_NavShell> {
  late int _currentIndex = widget.currentIndex;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      home: Directionality(
        textDirection: widget.textDirection,
        child: Scaffold(
          body: const SizedBox.shrink(),
          bottomNavigationBar: AdawyBottomNav(
            currentIndex: _currentIndex,
            onTap: (index) {
              setState(() => _currentIndex = index);
              widget.onTap?.call(index);
            },
            destinations: widget.destinations,
          ),
        ),
      ),
    );
  }
}
