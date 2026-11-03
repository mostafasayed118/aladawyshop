import 'package:adawy_l10n/app_strings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pack_app/app.dart';
import 'package:pack_app/features/builder/data/pack_repository.dart';
import 'package:pack_app/features/builder/presentation/cubit/bag_builder_cubit.dart';
import 'package:pack_app/features/builder/presentation/steps/builder_steps.dart';
import 'package:pack_app/features/catalog/presentation/widgets/product_card.dart';
import 'package:pack_app/shared/data/mock_data.dart';
import 'package:pack_app/shared/domain/pack_models.dart';

import 'test_helpers.dart';

class FakeRepo implements PackRepository {
  final QuoteResult result;
  FakeRepo(this.result);
  @override
  Future<QuoteResult> submitQuote(BuildSpec spec) async => result;
}

/// Walks the wizard forward through all option steps (cubit level).
void fillOptionSteps(BagBuilderCubit cubit) {
  cubit
    ..select('2') // two layers
    ..next()
    ..select('stand-up')
    ..next()
    ..select('250g')
    ..next()
    ..select('foil-barrier')
    ..next()
    ..select('matte')
    ..next()
    ..toggleExtra('zipper') // optional step
    ..next()
    ..select('10000')
    ..next();
}

void main() {
  group('BagBuilderCubit', () {
    test('initial: step 0, nothing selected, Next gated', () {
      final cubit = BagBuilderCubit();
      addTearDown(cubit.close);
      expect(cubit.state.step, 0);
      expect(cubit.state.canProceed, isFalse);
      expect(cubit.state.isDone, isFalse);
    });

    test('selection opens the gate and Next advances', () {
      final cubit = BagBuilderCubit();
      addTearDown(cubit.close);
      cubit.select('2');
      expect(cubit.state.canProceed, isTrue);
      expect(cubit.state.spec.layers, '2');
      cubit.next();
      expect(cubit.state.step, 1);
    });

    test('Next is blocked while the step is unanswered', () {
      final cubit = BagBuilderCubit();
      addTearDown(cubit.close);
      cubit.next();
      expect(cubit.state.step, 0);
    });

    test('back clamps at the first step', () {
      final cubit = BagBuilderCubit();
      addTearDown(cubit.close);
      cubit.back();
      expect(cubit.state.step, 0);
    });

    test('extras toggle on and off', () {
      final cubit = BagBuilderCubit();
      addTearDown(cubit.close);
      cubit.toggleExtra('zipper');
      expect(cubit.state.spec.extras, ['zipper']);
      cubit.toggleExtra('zipper');
      expect(cubit.state.spec.extras, isEmpty);
    });

    test('about step needs first + last name', () {
      final cubit = BagBuilderCubit();
      addTearDown(cubit.close);
      cubit.goTo(7);
      expect(cubit.state.canProceed, isFalse);
      cubit.updateSpec(
        cubit.state.spec.copyWith(firstName: 'أحمد', lastName: 'سيد'),
      );
      expect(cubit.state.canProceed, isTrue);
    });

    test('contact step needs email AND phone', () {
      final cubit = BagBuilderCubit();
      addTearDown(cubit.close);
      cubit.goTo(8);
      expect(cubit.state.canProceed, isFalse);
      cubit.updateSpec(cubit.state.spec.copyWith(email: 'a@b.com'));
      expect(cubit.state.canProceed, isFalse); // phone missing
      cubit.updateSpec(cubit.state.spec.copyWith(phone: '+201000996057'));
      expect(cubit.state.canProceed, isTrue);
    });

    test('submit success stores the reference', () async {
      final cubit = BagBuilderCubit(repo: FakeRepo(QuoteSuccess('PK-T-1')));
      addTearDown(cubit.close);
      cubit.goTo(8);
      cubit.updateSpec(
        cubit.state.spec.copyWith(
          email: 'a@b.com',
          phone: '01012345678',
        ), // SW-2 UNFREEZE 2026-10-16 owner-ratified (Egyptian phone rule)
      );
      await cubit.submit();
      expect(cubit.state.submittedRef, 'PK-T-1');
      expect(cubit.state.isDone, isTrue);
      expect(cubit.state.isSubmitting, isFalse);
    });

    test('submit is a no-op while the step is invalid', () async {
      final cubit = BagBuilderCubit(repo: FakeRepo(QuoteSuccess('PK-T-1')));
      addTearDown(cubit.close);
      await cubit.submit();
      expect(cubit.state.isDone, isFalse);
    });

    test('submit failure surfaces the typed failure', () async {
      final cubit = BagBuilderCubit(repo: FakeRepo(QuoteFailure()));
      addTearDown(cubit.close);
      cubit.goTo(8);
      cubit.updateSpec(
        cubit.state.spec.copyWith(
          email: 'a@b.com',
          phone: '01012345678',
        ), // SW-2 UNFREEZE 2026-10-16 owner-ratified (Egyptian phone rule)
      );
      await cubit.submit();
      expect(cubit.state.failure, isNotNull);
      expect(cubit.state.isDone, isFalse);
    });

    test('startNewQuote resets everything', () async {
      final cubit = BagBuilderCubit(repo: FakeRepo(QuoteSuccess('PK-T-1')));
      addTearDown(cubit.close);
      cubit.select('2');
      cubit.next();
      await cubit.submit();
      cubit.startNewQuote();
      expect(cubit.state.step, 0);
      expect(cubit.state.isDone, isFalse);
      expect(cubit.state.spec.layers, isNull);
    });
  });

  group('builder screen (widget)', () {
    final str = AppStrings('ar');

    // Viewport helper shared via test_helpers.dart (TEST-HYGIENE wave).
    Future<void> pumpBuilder(WidgetTester tester) async {
      useTallView(tester);
      await tester.pumpWidget(const PackApp());
      await tester.pump(const Duration(milliseconds: 100));
      // Tap the icon, not the label: the builder nav label text also
      // appears as a hero badge on the home page.
      await tester.tap(find.byIcon(Icons.tune_outlined));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 100));
    }

    // GOTCHA: a ticker starts counting at its FIRST frame  the pump right
    // after a tap only starts the page animation (t=0). Every animated
    // transition needs a second pump to actually advance past its duration.
    Future<void> pickAndNext(WidgetTester tester, String label) async {
      await tester.tap(find.text(label).first);
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(find.widgetWithText(FilledButton, str.packNext));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pump(const Duration(milliseconds: 300));
    }

    Future<void> nextOnly(WidgetTester tester) async {
      await tester.tap(find.widgetWithText(FilledButton, str.packNext));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pump(const Duration(milliseconds: 300));
    }

    /// Steps 0-6: layers, shape, size, material, finish, extras, quantity.
    Future<void> walkOptionSteps(WidgetTester tester) async {
      await pickAndNext(tester, 'طبقتان');
      await pickAndNext(tester, 'كيس واقف');
      await pickAndNext(tester, '250 جرام');
      await pickAndNext(tester, 'حاجز فويل');
      await pickAndNext(tester, 'مطفي');
      await nextOnly(tester); // extras are optional
      await pickAndNext(tester, '10,000');
    }

    Future<void> fillAboutAndContact(WidgetTester tester) async {
      // Scope to the step widget: PageView cache keeps other pages' fields
      // in the tree, so a bare byType would hit the wrong page.
      final aboutFields = find.descendant(
        of: find.byType(AboutStep),
        matching: find.byType(TextFormField),
      );
      // Pump after every enterText: the nav button's onPressed closure is
      // built from the stale state until a frame flushes the rebuild.
      await tester.enterText(aboutFields.at(0), 'أحمد');
      await tester.pump(const Duration(milliseconds: 100));
      await tester.enterText(aboutFields.at(1), 'سيد');
      await tester.pump(const Duration(milliseconds: 100));
      await nextOnly(tester);
      final contactFields = find.descendant(
        of: find.byType(ContactStep),
        matching: find.byType(TextFormField),
      );
      await tester.enterText(contactFields.at(0), 'ahmed@test.com');
      await tester.pump(const Duration(milliseconds: 100));
      await tester.enterText(
        contactFields.at(1),
        '01012345678',
      ); // SW-2 UNFREEZE 2026-10-16 owner-ratified (Egyptian phone rule)
      await tester.pump(const Duration(milliseconds: 100));
    }

    Future<void> submitAndAwait(WidgetTester tester) async {
      await tester.tap(find.widgetWithText(FilledButton, str.packSubmitCta));
      await tester.pump(const Duration(milliseconds: 700)); // mock latency
      await tester.pump(const Duration(milliseconds: 100));
    }

    testWidgets('opens at 01/09 with Next disabled', (tester) async {
      await pumpBuilder(tester);
      expect(find.text('01'), findsOneWidget);
      expect(find.text(str.packStepLayers), findsOneWidget);
      final next = tester.widget<FilledButton>(
        find.widgetWithText(FilledButton, str.packNext),
      );
      expect(next.onPressed, isNull);
    });

    testWidgets('selection enables Next and 02/09 follows', (tester) async {
      await pumpBuilder(tester);
      await tester.tap(find.text('طبقتان'));
      await tester.pump(const Duration(milliseconds: 100));
      final next = tester.widget<FilledButton>(
        find.widgetWithText(FilledButton, str.packNext),
      );
      expect(next.onPressed, isNotNull);
      await nextOnly(tester);
      expect(find.text('02'), findsOneWidget);
      expect(find.text(str.packStepShape), findsOneWidget);
      expect(find.text('كيس واقف'), findsOneWidget);
    });

    testWidgets('back returns to the previous step', (tester) async {
      await pumpBuilder(tester);
      await tester.tap(find.text('طبقتان'));
      await tester.pump(const Duration(milliseconds: 100));
      await nextOnly(tester);
      await tester.tap(find.widgetWithText(OutlinedButton, str.packBack));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('01'), findsOneWidget);
      expect(find.text(str.packStepLayers), findsOneWidget);
    });

    testWidgets('progress dots: completed dot jumps back, upcoming inert', (
      tester,
    ) async {
      await pumpBuilder(tester);
      // 9 dots rendered, keyed per step.
      for (var i = 0; i < 9; i++) {
        expect(find.byKey(ValueKey('builder-dot-$i')), findsOneWidget);
      }
      // An upcoming dot does NOT skip ahead (validation stays gated).
      await tester.tap(find.byKey(const ValueKey('builder-dot-5')));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('01'), findsOneWidget);

      // Answer step 1 and advance  dot 0 is now completed.
      await pickAndNext(tester, 'طبقتان');
      expect(find.text('02'), findsOneWidget);

      // Tapping the completed dot jumps back with the selection intact.
      await tester.tap(find.byKey(const ValueKey('builder-dot-0')));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('01'), findsOneWidget);
      expect(find.text(str.packStepLayers), findsOneWidget);
      final next = tester.widget<FilledButton>(
        find.widgetWithText(FilledButton, str.packNext),
      );
      expect(next.onPressed, isNotNull); // 'طبقتان' survived the jump
    });

    testWidgets(
      'validate on leave: empty required field errors, typing clears',
      (tester) async {
        await pumpBuilder(tester);
        await walkOptionSteps(tester); // -> step 8 (about you)

        final aboutFields = find.descendant(
          of: find.byType(AboutStep),
          matching: find.byType(TextFormField),
        );
        // Focus first name, then LEAVE it (untouched + required -> error).
        await tester.tap(aboutFields.at(0));
        await tester.pump(const Duration(milliseconds: 100));
        await tester.tap(aboutFields.at(1));
        await tester.pump(const Duration(milliseconds: 100));
        expect(find.text(str.packErrRequired), findsOneWidget);

        // While the error is showing, typing re-validates live: typing into
        // first name clears ITS error, but moves focus  so the now-left
        // empty last name takes over the single error slot (count stays 1).
        await tester.enterText(aboutFields.at(0), 'أحمد');
        await tester.pump(const Duration(milliseconds: 100));
        expect(find.text(str.packErrRequired), findsOneWidget);
        // Filling last name clears it too  both fields valid, no errors.
        await tester.enterText(aboutFields.at(1), 'سيد');
        await tester.pump(const Duration(milliseconds: 100));
        expect(find.text(str.packErrRequired), findsNothing);
      },
    );

    testWidgets(
      'validate on leave: bad email and short phone surface their own errors',
      (tester) async {
        await pumpBuilder(tester);
        await walkOptionSteps(tester);
        await tester.enterText(
          find
              .descendant(
                of: find.byType(AboutStep),
                matching: find.byType(TextFormField),
              )
              .at(0),
          'أحمد',
        );
        await tester.pump(const Duration(milliseconds: 100));
        await tester.enterText(
          find
              .descendant(
                of: find.byType(AboutStep),
                matching: find.byType(TextFormField),
              )
              .at(1),
          'سيد',
        );
        await tester.pump(const Duration(milliseconds: 100));
        await nextOnly(tester); // -> step 9 (contact)

        final contactFields = find.descendant(
          of: find.byType(ContactStep),
          matching: find.byType(TextFormField),
        );
        // Email without '@': leaving the field surfaces packErrEmail.
        await tester.enterText(contactFields.at(0), 'not-an-email');
        await tester.pump(const Duration(milliseconds: 100));
        await tester.enterText(contactFields.at(1), '123'); // leave email
        await tester.pump(const Duration(milliseconds: 100));
        expect(find.text(str.packErrEmail), findsOneWidget);
        expect(find.text(str.packErrRequired), findsNothing); // own message

        // Leaving the too-short phone surfaces packErrPhone.
        await tester.enterText(contactFields.at(2), ''); // leave phone
        await tester.pump(const Duration(milliseconds: 100));
        expect(find.text(str.packErrPhone), findsOneWidget);
        // Email error STAYS until the value is fixed...
        expect(find.text(str.packErrEmail), findsOneWidget);
        // ...and clears live once it is.
        await tester.enterText(contactFields.at(0), 'a@b.com');
        await tester.pump(const Duration(milliseconds: 100));
        expect(find.text(str.packErrEmail), findsNothing);
      },
    );

    testWidgets(
      'state retention: tab round-trip keeps step, gate and selection',
      (tester) async {
        // INVESTIGATION (PACK-R1 commit 3): the builder branch lives in a
        // StatefulShellRoute.indexedStack  branch Navigators stay mounted
        // (offstage) across tab switches, the route's BlocProvider creates
        // the cubit once per branch, and the shell holds the GoRouter in a
        // late final (locale/theme rebuilds never recreate it). Retention is
        // therefore structural, not incidental  this test pins it.
        await pumpBuilder(tester);
        await pickAndNext(tester, 'طبقتان');
        expect(find.text('02'), findsOneWidget);

        // Leave the builder tab and come back via the nav bar.
        await tester.tap(find.byIcon(Icons.home_outlined));
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pump(const Duration(milliseconds: 100));
        await tester.tap(find.byIcon(Icons.tune_outlined));
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pump(const Duration(milliseconds: 100));

        // Draft survived: same step, same title  and stepping BACK shows
        // the gate still open (the layers pick is intact; on the shape step
        // itself Next is correctly disabled until a shape is chosen).
        expect(find.text('02'), findsOneWidget);
        expect(find.text(str.packStepShape), findsOneWidget);
        await tester.tap(find.widgetWithText(OutlinedButton, str.packBack));
        await tester.pump(const Duration(milliseconds: 50));
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.text('01'), findsOneWidget);
        final next = tester.widget<FilledButton>(
          find.widgetWithText(FilledButton, str.packNext),
        );
        expect(next.onPressed, isNotNull);
      },
    );

    testWidgets('summary sheet: empty then reflects selections', (
      tester,
    ) async {
      await pumpBuilder(tester);

      await tester.tap(find.byIcon(Icons.list_alt_rounded));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text(str.packSummaryTitle), findsOneWidget);
      expect(find.text(str.packSummaryEmpty), findsOneWidget);
      await tester.tapAt(const Offset(20, 40)); // barrier dismiss
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 100));

      await tester.tap(find.text('طبقتان'));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(find.byIcon(Icons.list_alt_rounded));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('طبقتان'), findsWidgets); // card + sheet row
    });

    testWidgets('full walk: fill, submit, success screen with reference', (
      tester,
    ) async {
      await pumpBuilder(tester);
      await walkOptionSteps(tester);

      // Step 7: about you.
      expect(find.text(str.packStepAbout), findsOneWidget);
      await fillAboutAndContact(tester);

      // Step 8: contact + submit.
      expect(
        find.widgetWithText(FilledButton, str.packSubmitCta),
        findsOneWidget,
      );
      await submitAndAwait(tester);

      expect(find.text(str.packSuccessTitle), findsOneWidget);
      expect(find.textContaining('PK-'), findsOneWidget);
    });

    testWidgets('success: new quote returns to 01/09', (tester) async {
      await pumpBuilder(tester);
      await walkOptionSteps(tester);
      await fillAboutAndContact(tester);
      await submitAndAwait(tester);

      await tester.tap(
        find.widgetWithText(FilledButton, str.packSuccessNewQuote),
      );
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('01'), findsOneWidget);
      expect(find.text(str.packStepLayers), findsOneWidget);
    });

    testWidgets('success: home CTA switches to the home tab', (tester) async {
      await pumpBuilder(tester);
      await walkOptionSteps(tester);
      await fillAboutAndContact(tester);
      await submitAndAwait(tester);

      await tester.tap(find.widgetWithText(TextButton, str.packSuccessHome));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text(str.packHeroTitle), findsOneWidget);
    });

    testWidgets('product detail CTA hands the slug to the builder', (
      tester,
    ) async {
      // First-time open: home -> catalog -> detail -> CTA. The BlocProvider
      // only runs create once per branch, so a pre-visited builder tab would
      // never re-apply the ?from param (draft preservation is intentional).
      useTallView(tester);
      await tester.pumpWidget(const PackApp());
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(find.byIcon(Icons.inventory_2_outlined).last);
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 100));
      // The product name also matches a category chip label; tap the card.
      await tester.tap(
        find
            .descendant(
              of: find.byType(ProductCard),
              matching: find.text(products.first.nameAr),
            )
            .first,
      );
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(find.text(str.packCtaQuote));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 100));

      expect(
        find.text('${str.packBuilderFrom} ${products.first.slug}'),
        findsOneWidget,
      );
    });
  });
}
