import 'package:adawy_l10n/adawy_l10n.dart';
import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

/// TASK T1 gate: AdawyCoachMark — first build shows the bubble, "Don't show
/// again" persists through the faked [CoachMarkStore], the second build stays stays
/// hidden, the ✕ hides without persisting, and store failures fail closed.
void main() {
  const anchor = SizedBox(
    height: 44,
    child: Center(child: Text('ANCHOR ROW')),
  );

  Widget harness(Widget child, {ThemeData? theme, Locale? locale}) =>
      MaterialApp(
        theme: theme,
        locale: locale,
        supportedLocales: const [Locale('en'), Locale('ar')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: Scaffold(body: child),
      );

  /// Swaps the element out so the next pump builds a brand-new state —
  /// the "second app build" shape.
  Future<void> rebuildFresh(WidgetTester t, Widget child) async {
    await t.pumpWidget(const SizedBox());
    await t.pumpWidget(harness(child));
    await t.pump();
  }

  testWidgets('first build shows the bubble above the anchor', (t) async {
    final store = _FakeStore();
    await t.pumpWidget(
      harness(
        AdawyCoachMark(
          markId: 'test.mark',
          message: 'Hint text',
          store: store,
          child: anchor,
        ),
      ),
    );
    // The store read is a microtask — one pump resolves it.
    await t.pump();

    expect(find.text('Hint text'), findsOneWidget);
    expect(
      find.text(const AppStrings('en').coachDontShowAgain),
      findsOneWidget,
    );
    expect(find.byTooltip(const AppStrings('en').coachDismiss), findsOneWidget);
    // The anchor stays on screen under the bubble.
    expect(find.text('ANCHOR ROW'), findsOneWidget);
  });

  testWidgets("'Don't show again' persists — second build stays hidden", (
    t,
  ) async {
    final store = _FakeStore();
    Widget mark() => AdawyCoachMark(
          markId: 'test.mark',
          message: 'Hint text',
          store: store,
          child: anchor,
        );
    await t.pumpWidget(harness(mark()));
    await t.pump();
    expect(find.text('Hint text'), findsOneWidget);

    await t.tap(find.text(const AppStrings('en').coachDontShowAgain));
    await t.pump();
    expect(find.text('Hint text'), findsNothing);
    expect(store.isDismissedSync('test.mark'), isTrue);

    // Second build, same store: hidden — the mark shows once.
    await rebuildFresh(t, mark());
    expect(find.text('Hint text'), findsNothing);
    expect(find.text('ANCHOR ROW'), findsOneWidget);
  });

  testWidgets('✕ dismisses the current build only — store untouched', (
    t,
  ) async {
    final store = _FakeStore();
    Widget mark() => AdawyCoachMark(
          markId: 'test.mark',
          message: 'Hint text',
          store: store,
          child: anchor,
        );
    await t.pumpWidget(harness(mark()));
    await t.pump();

    await t.tap(find.byTooltip(const AppStrings('en').coachDismiss));
    await t.pump();
    expect(find.text('Hint text'), findsNothing);
    expect(store.isDismissedSync('test.mark'), isFalse);

    // Next build shows the mark again — only "Don't show again" persists.
    await rebuildFresh(t, mark());
    expect(find.text('Hint text'), findsOneWidget);
  });

  testWidgets('pre-dismissed store hides from the start', (t) async {
    final store = _FakeStore()..dismissSync('test.mark');
    await t.pumpWidget(
      harness(
        AdawyCoachMark(
          markId: 'test.mark',
          message: 'Hint text',
          store: store,
          child: anchor,
        ),
      ),
    );
    await t.pump();

    expect(find.text('Hint text'), findsNothing);
    expect(find.text('ANCHOR ROW'), findsOneWidget);
  });

  testWidgets('store failure fails closed — no bubble, no crash', (t) async {
    await t.pumpWidget(
      harness(
        AdawyCoachMark(
          markId: 'test.mark',
          message: 'Hint text',
          store: const _BrokenStore(),
          child: anchor,
        ),
      ),
    );
    await t.pump();

    expect(find.text('Hint text'), findsNothing);
    expect(find.text('ANCHOR ROW'), findsOneWidget);
  });

  testWidgets('bubble follows the dark colorScheme + AR chrome', (t) async {
    final store = _FakeStore();
    final dark = ThemeData.dark();
    await t.pumpWidget(
      harness(
        AdawyCoachMark(
          markId: 'test.mark',
          message: 'تلميح',
          store: store,
          child: anchor,
        ),
        theme: dark,
        locale: const Locale('ar'),
      ),
    );
    await t.pump();

    // Surface comes from colorScheme (inverseSurface), never hardcoded.
    final material = t.widget<Material>(
      find.ancestor(of: find.text('تلميح'), matching: find.byType(Material)).first,
    );
    expect(material.color, dark.colorScheme.inverseSurface);
    expect(find.text(const AppStrings('ar').coachDontShowAgain), findsOneWidget);
    expect(find.byTooltip(const AppStrings('ar').coachDismiss), findsOneWidget);
  });
}

/// Minimal in-memory [CoachMarkStore] fake.
class _FakeStore implements CoachMarkStore {
  final _dismissed = <String>{};

  void dismissSync(String markId) => _dismissed.add(markId);
  bool isDismissedSync(String markId) => _dismissed.contains(markId);

  @override
  Future<bool> isDismissed(String markId) async =>
      _dismissed.contains(markId);

  @override
  Future<void> dismiss(String markId) async => _dismissed.add(markId);
}

/// A store whose every call throws — models an unavailable plugin.
class _BrokenStore implements CoachMarkStore {
  const _BrokenStore();

  @override
  Future<bool> isDismissed(String markId) async =>
      throw StateError('store unavailable');

  @override
  Future<void> dismiss(String markId) async =>
      throw StateError('store unavailable');
}
