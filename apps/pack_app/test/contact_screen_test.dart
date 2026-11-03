import 'package:adawy_l10n/app_strings.dart';
import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pack_app/app.dart';
import 'package:pack_app/features/contact/data/contact_repository.dart';
import 'package:pack_app/features/contact/presentation/pages/contact_screen.dart';
import 'package:pack_app/injection.dart';

void main() {
  final str = AppStrings('ar');

  // PACK-API-DEFAULT: the cubit default is now the LIVE remote repo. The
  // router prefers a registered ContactRepository  seed the mock so these
  // full-flow submit tests stay offline (zero live calls).
  setUp(() {
    sl.registerLazySingleton<ContactRepository>(() => MockContactRepository());
  });
  tearDown(() {
    sl.reset();
  });

  void useTallView(WidgetTester tester) {
    tester.view.physicalSize = const Size(1170, 6300);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
  }

  // The builder tab's wizard fields share label texts with the contact form
  // (email/phone) and stay built inside the shell IndexedStack  every
  // finder is scoped to ContactScreen.
  Finder field(String label) => find.descendant(
    of: find.byType(ContactScreen),
    matching: find.widgetWithText(TextFormField, label),
  );

  Finder screenButton(String text, {Type widget = FilledButton}) =>
      find.descendant(
        of: find.byType(ContactScreen),
        matching: find.widgetWithText(widget, text),
      );

  Future<void> pumpContact(WidgetTester tester) async {
    useTallView(tester);
    await tester.pumpWidget(const PackApp());
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.byIcon(Icons.mail_outline_rounded).last);
    // Never pumpAndSettle (marquee ticker)  double-pump the tab transition.
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 100));
  }

  // Pump after every enterText: the submit button's onPressed closure is
  // built from stale state until a frame flushes the rebuild (tap on a
  // disabled button is a silent no-op).
  Future<void> fillValid(WidgetTester tester) async {
    await tester.enterText(field(str.packContactFieldName), 'أحمد سيد');
    await tester.pump(const Duration(milliseconds: 100));
    await tester.enterText(field(str.packContactFieldEmail), 'ahmed@test.com');
    await tester.pump(const Duration(milliseconds: 100));
    await tester.enterText(
      field(str.packContactFieldPhone),
      '01012345678',
    ); // SW-2 UNFREEZE 2026-10-16 owner-ratified (Egyptian phone rule)
    await tester.pump(const Duration(milliseconds: 100));
  }

  Future<void> submitAndAwait(WidgetTester tester) async {
    await tester.tap(screenButton(str.packContactSendCta));
    await tester.pump(const Duration(milliseconds: 700)); // mock latency
    await tester.pump(const Duration(milliseconds: 100));
  }

  testWidgets('contact tab: 5 destinations, heading, 4 fields, gated submit', (
    tester,
  ) async {
    await pumpContact(tester);
    // One Tooltip per destination = 5 destinations (icon count is NOT
    // stable: the capsule's AnimatedSwitcher keeps outgoing children for
    // the 250ms transition, which outlives the test's pumps).
    expect(
      find.descendant(
        of: find.byType(AdawyBottomNav),
        matching: find.byType(Tooltip),
      ),
      findsNWidgets(5),
    );
    expect(find.text(str.packContactHeading), findsOneWidget);
    expect(field(str.packContactFieldName), findsOneWidget);
    expect(field(str.packContactFieldEmail), findsOneWidget);
    expect(field(str.packContactFieldPhone), findsOneWidget);
    expect(field(str.packContactFieldMessage), findsOneWidget);
    final submit = tester.widget<FilledButton>(
      screenButton(str.packContactSendCta),
    );
    expect(submit.onPressed, isNull);
  });

  testWidgets('typing a valid message enables submit', (tester) async {
    await pumpContact(tester);
    await fillValid(tester);
    final submit = tester.widget<FilledButton>(
      screenButton(str.packContactSendCta),
    );
    expect(submit.onPressed, isNotNull);
  });

  testWidgets(
    'full flow: submit swaps to the success view with a CT reference',
    (tester) async {
      await pumpContact(tester);
      await fillValid(tester);
      await submitAndAwait(tester);

      expect(find.text(str.packContactSuccessTitle), findsOneWidget);
      expect(find.textContaining('CT-'), findsOneWidget);
      // View swap, not a pushed route: same ContactScreen, form gone.
      expect(find.byType(ContactScreen), findsOneWidget);
      expect(field(str.packContactFieldName), findsNothing);
    },
  );

  testWidgets('success: send another returns a blank gated form', (
    tester,
  ) async {
    await pumpContact(tester);
    await fillValid(tester);
    await submitAndAwait(tester);

    await tester.tap(screenButton(str.packContactSuccessNew));
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text(str.packContactHeading), findsOneWidget);
    final submit = tester.widget<FilledButton>(
      screenButton(str.packContactSendCta),
    );
    expect(submit.onPressed, isNull);
  });

  testWidgets('success: home CTA switches to the home tab', (tester) async {
    await pumpContact(tester);
    await fillValid(tester);
    await submitAndAwait(tester);

    await tester.tap(
      screenButton(str.packContactSuccessHome, widget: TextButton),
    );
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 100));
    // Home destination active: its filled icon renders in the nav capsule.
    expect(find.byIcon(Icons.home_rounded), findsOneWidget);
  });
}
