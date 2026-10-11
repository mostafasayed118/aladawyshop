import 'package:adawy_l10n/adawy_l10n.dart';
import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

/// CORE-SERVER batch gate: AdawyCouponField  label + apply hand-off
/// (button, done action), caller-driven status line (invalid in the
/// colorScheme error color, applied in primary), empty input never
/// fires, disabled state, and AR locale.
void main() {
  const en = AppStrings('en');
  const ar = AppStrings('ar');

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
        home: Scaffold(
          body: Padding(padding: const EdgeInsets.all(16), child: child),
        ),
      );

  final codes = <String>[];

  Widget field(
    TextEditingController controller, {
    CouponFieldStatus status = CouponFieldStatus.none,
    bool enabled = true,
  }) => AdawyCouponField(
    controller: controller,
    onSubmitted: (code) => codes.add(code),
    status: status,
    enabled: enabled,
  );

  setUp(codes.clear);

  testWidgets('renders the couponCode label; empty apply never fires', (
    t,
  ) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    await t.pumpWidget(harness(field(controller)));
    expect(find.text(en.couponCode), findsOneWidget);

    await t.tap(find.byIcon(Icons.check_rounded));
    await t.pump();
    expect(codes, isEmpty);
  });

  testWidgets('apply button hands the TRIMMED current text to onSubmitted', (
    t,
  ) async {
    final controller = TextEditingController(text: '  WELCOME10 ');
    addTearDown(controller.dispose);
    await t.pumpWidget(harness(field(controller)));

    await t.tap(find.byIcon(Icons.check_rounded));
    await t.pump();
    expect(codes, ['WELCOME10']);
  });

  testWidgets('keyboard done action submits too', (t) async {
    final controller = TextEditingController(text: 'SAVE5');
    addTearDown(controller.dispose);
    await t.pumpWidget(harness(field(controller)));

    // The done action targets the FOCUSED editable  focus the field first.
    await t.tap(find.byType(TextField));
    await t.pump();
    await t.testTextInput.receiveAction(TextInputAction.done);
    await t.pump();
    expect(codes, ['SAVE5']);
  });

  testWidgets('invalid status shows couponInvalid in scheme.error', (t) async {
    final scheme = ThemeData.light().colorScheme;
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    await t.pumpWidget(
      harness(
        field(controller, status: CouponFieldStatus.invalid),
        theme: ThemeData.light(),
      ),
    );

    expect(find.text(en.couponInvalid), findsOneWidget);
    expect(find.text(en.couponApplied), findsNothing);
    final line = t.widget<Text>(find.text(en.couponInvalid));
    expect(line.style?.color, scheme.error);
  });

  testWidgets('applied status shows couponApplied in scheme.primary', (
    t,
  ) async {
    final scheme = ThemeData.light().colorScheme;
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    await t.pumpWidget(
      harness(
        field(controller, status: CouponFieldStatus.applied),
        theme: ThemeData.light(),
      ),
    );

    expect(find.text(en.couponApplied), findsOneWidget);
    expect(find.text(en.couponInvalid), findsNothing);
    final line = t.widget<Text>(find.text(en.couponApplied));
    expect(line.style?.color, scheme.primary);
  });

  testWidgets('status none shows neither feedback line', (t) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    await t.pumpWidget(harness(field(controller)));
    expect(find.text(en.couponApplied), findsNothing);
    expect(find.text(en.couponInvalid), findsNothing);
  });

  testWidgets('disabled field neither fires nor applies', (t) async {
    final controller = TextEditingController(text: 'WELCOME10');
    addTearDown(controller.dispose);
    await t.pumpWidget(harness(field(controller, enabled: false)));

    // Disabled = the apply IconButton is structurally off (IgnorePointer
    // makes a tap a silent no-op  assert the cause, not the silence).
    final apply = t.widget<IconButton>(find.byType(IconButton));
    expect(apply.onPressed, isNull);
    expect(codes, isEmpty);
  });

  testWidgets('AR locale renders the AR strings', (t) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    await t.pumpWidget(
      harness(
        field(controller, status: CouponFieldStatus.applied),
        locale: const Locale('ar'),
      ),
    );

    expect(find.text(ar.couponCode), findsOneWidget);
    expect(find.text(ar.couponApplied), findsOneWidget);
  });
}
