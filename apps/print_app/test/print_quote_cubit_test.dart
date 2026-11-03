import 'package:flutter_test/flutter_test.dart';
import 'package:print_app/features/builder/data/print_quote_repository.dart';
import 'package:print_app/features/builder/presentation/cubit/print_quote_cubit.dart';
import 'package:print_app/shared/domain/print_models.dart';

class FakeRepo implements PrintQuoteRepository {
  final PrintQuoteResult result;
  FakeRepo(this.result);
  @override
  Future<PrintQuoteResult> submitQuote(PrintQuoteSpec spec) async => result;
}

/// Walks the wizard forward through all option steps (cubit level).
void fillOptionSteps(PrintQuoteCubit cubit) => cubit
  ..select('coated300')
  ..next()
  ..select('a5')
  ..next()
  ..select('matte')
  ..next()
  ..select('q500')
  ..next();

void main() {
  group('PrintQuoteCubit', () {
    test('initial: step 0 (paper), nothing selected, Next gated', () {
      final cubit = PrintQuoteCubit();
      addTearDown(cubit.close);
      expect(cubit.state.step, 0);
      expect(PrintQuoteState.stepIdAt(0), 'paper');
      expect(cubit.state.canProceed, isFalse);
      expect(cubit.state.isDone, isFalse);
    });

    test('paper group: selection opens the gate and Next advances', () {
      final cubit = PrintQuoteCubit();
      addTearDown(cubit.close);
      cubit.select('coated300');
      expect(cubit.state.canProceed, isTrue);
      expect(cubit.state.spec.paper, 'coated300');
      cubit.next();
      expect(cubit.state.step, 1);
      expect(PrintQuoteState.stepIdAt(1), 'size');
    });

    test('gate-per-step  size group blocks until a size is picked', () {
      final cubit = PrintQuoteCubit();
      addTearDown(cubit.close);
      cubit.goTo(1);
      expect(cubit.state.canProceed, isFalse);
      cubit.next();
      expect(
        cubit.state.step,
        1,
        reason: 'gate blocks next() while size unanswered',
      ); // blocked
      cubit.select('a4');
      expect(cubit.state.canProceed, isTrue);
      cubit.next();
      expect(cubit.state.step, 2);
    });

    test('gate-per-step  finish group blocks until a finish is picked', () {
      final cubit = PrintQuoteCubit();
      addTearDown(cubit.close);
      cubit.goTo(2);
      expect(cubit.state.canProceed, isFalse);
      cubit.next();
      expect(
        cubit.state.step,
        2,
        reason: 'gate blocks next() while finish unanswered',
      ); // blocked
      cubit.select('gloss');
      expect(cubit.state.canProceed, isTrue);
      cubit.next();
      expect(cubit.state.step, 3);
    });

    test('gate-per-step  quantity group blocks until a quantity is picked', () {
      final cubit = PrintQuoteCubit();
      addTearDown(cubit.close);
      cubit.goTo(3);
      expect(cubit.state.canProceed, isFalse);
      cubit.next();
      expect(cubit.state.step, 3); // blocked
      cubit.select('q1000');
      expect(cubit.state.canProceed, isTrue);
      cubit.next();
      expect(cubit.state.step, 4);
      expect(PrintQuoteState.stepIdAt(4), 'contact');
    });

    test('custom size: follow-up text is REQUIRED before the gate opens', () {
      final cubit = PrintQuoteCubit();
      addTearDown(cubit.close);
      cubit.goTo(1);
      cubit.select('custom');
      expect(cubit.state.spec.size, 'custom');
      expect(cubit.state.canProceed, isFalse); // follow-up empty
      cubit.next();
      expect(cubit.state.step, 1); // blocked
      cubit.setCustomSizeText('   ');
      expect(cubit.state.canProceed, isFalse); // whitespace only
      cubit.setCustomSizeText('30×40 سم');
      expect(cubit.state.canProceed, isTrue);
      cubit.next();
      expect(cubit.state.step, 2);
    });

    test('standard size needs NO follow-up text (custom-only requirement)', () {
      final cubit = PrintQuoteCubit();
      addTearDown(cubit.close);
      cubit.goTo(1);
      cubit.select('a3');
      expect(cubit.state.canProceed, isTrue);
    });

    test('contact gate: name AND email(@) AND phone length', () {
      final cubit = PrintQuoteCubit();
      addTearDown(cubit.close);
      cubit.goTo(4);
      expect(cubit.state.canProceed, isFalse);
      cubit.updateSpec(
        cubit.state.spec.copyWith(firstName: 'أحمد', lastName: 'سيد'),
      );
      expect(cubit.state.canProceed, isFalse); // email missing
      cubit.updateSpec(cubit.state.spec.copyWith(email: 'ahmed(at)test.com'));
      expect(cubit.state.canProceed, isFalse); // not an address  no '@'
      cubit.updateSpec(cubit.state.spec.copyWith(email: 'ahmed@test.com'));
      expect(cubit.state.canProceed, isFalse); // phone missing
      cubit.updateSpec(cubit.state.spec.copyWith(phone: '+2010'));
      expect(cubit.state.canProceed, isFalse); // phone too short (< 6)
      cubit.updateSpec(cubit.state.spec.copyWith(phone: '+201000996057'));
      expect(cubit.state.canProceed, isTrue); // company stays optional
    });

    // SW-2 UNFREEZE 2026-10-16 owner-ratified (Egyptian phone rule) —
    // ADDITIVE negative pin: the old-friendly feed 123456 no longer opens
    // the gate; a +20-prefixed Egyptian mobile does. Both arms in one test.
    test('phone must be a valid Egyptian mobile (SW-2 additive pin)', () {
      final cubit = PrintQuoteCubit();
      addTearDown(cubit.close);
      cubit.goTo(4);
      cubit.updateSpec(
        cubit.state.spec.copyWith(
          firstName: 'أحمد',
          lastName: 'سيد',
          email: 'a@b.com',
          phone: '123456',
        ),
      );
      expect(cubit.state.canProceed, isFalse);
      cubit.updateSpec(cubit.state.spec.copyWith(phone: '+201012345678'));
      expect(cubit.state.canProceed, isTrue);
    });

    test('next is blocked while the step is unanswered', () {
      final cubit = PrintQuoteCubit();
      addTearDown(cubit.close);
      cubit.next();
      expect(cubit.state.step, 0);
    });

    test('back returns one step and clamps at the first step', () {
      final cubit = PrintQuoteCubit();
      addTearDown(cubit.close);
      cubit.back();
      expect(cubit.state.step, 0); // clamp
      fillOptionSteps(cubit);
      expect(cubit.state.step, 4);
      cubit.back();
      expect(cubit.state.step, 3);
      expect(PrintQuoteState.stepIdAt(3), 'quantity');
    });

    test('goTo jumps WITHOUT validation (summary edit hand-off)', () {
      final cubit = PrintQuoteCubit();
      addTearDown(cubit.close);
      cubit.goTo(4);
      expect(cubit.state.step, 4);
      expect(cubit.state.canProceed, isFalse); // jump is free, gate is not
      cubit.goTo(99);
      expect(cubit.state.step, PrintQuoteState.stepCount - 1); // clamp
      cubit.goTo(-1);
      expect(cubit.state.step, 0);
    });

    test('submit success stores the reference', () async {
      final cubit = PrintQuoteCubit(
        repo: FakeRepo(const PrintQuoteSuccess('PT-T-1')),
      );
      addTearDown(cubit.close);
      cubit.goTo(4);
      cubit.updateSpec(
        cubit.state.spec.copyWith(
          firstName: 'أحمد',
          lastName: 'سيد',
          email: 'a@b.com',
          phone:
              '01012345678', // SW-2 UNFREEZE 2026-10-16 owner-ratified (Egyptian phone rule)
        ),
      );
      await cubit.submit();
      expect(cubit.state.submittedRef, 'PT-T-1');
      expect(cubit.state.isDone, isTrue);
      expect(cubit.state.isSubmitting, isFalse);
      expect(cubit.state.failure, isNull);
    });

    test('submit is a no-op while the step is invalid', () async {
      final cubit = PrintQuoteCubit(
        repo: FakeRepo(const PrintQuoteSuccess('PT-T-1')),
      );
      addTearDown(cubit.close);
      await cubit.submit();
      expect(cubit.state.isDone, isFalse);
      expect(cubit.state.isSubmitting, isFalse);
    });

    test('submit failure surfaces the typed failure (single state)', () async {
      final cubit = PrintQuoteCubit(
        repo: FakeRepo(const PrintQuoteFailure('boom')),
      );
      addTearDown(cubit.close);
      cubit.goTo(4);
      cubit.updateSpec(
        cubit.state.spec.copyWith(
          firstName: 'أحمد',
          lastName: 'سيد',
          email: 'a@b.com',
          phone:
              '01012345678', // SW-2 UNFREEZE 2026-10-16 owner-ratified (Egyptian phone rule)
        ),
      );
      await cubit.submit();
      expect(cubit.state.failure, isNotNull);
      expect(cubit.state.isDone, isFalse);
      expect(cubit.state.isSubmitting, isFalse);
    });

    test('startNewQuote resets everything', () async {
      final cubit = PrintQuoteCubit(
        repo: FakeRepo(const PrintQuoteSuccess('PT-T-1')),
      );
      addTearDown(cubit.close);
      fillOptionSteps(cubit);
      cubit.updateSpec(
        cubit.state.spec.copyWith(
          firstName: 'أ',
          lastName: 'س',
          email: 'a@b.com',
          phone:
              '01012345678', // SW-2 UNFREEZE 2026-10-16 owner-ratified (Egyptian phone rule)
        ),
      );
      await cubit.submit();
      expect(cubit.state.isDone, isTrue);
      cubit.startNewQuote();
      expect(cubit.state.step, 0);
      expect(cubit.state.isDone, isFalse);
      expect(cubit.state.spec.paper, isNull);
      expect(cubit.state.spec.customSizeText, isNull);
    });

    test('applyProduct sets the hand-off slug; empty/null is a no-op', () {
      final cubit = PrintQuoteCubit();
      addTearDown(cubit.close);
      cubit.applyProduct('business-cards');
      expect(cubit.state.spec.fromProduct, 'business-cards');
      cubit.applyProduct(null);
      expect(cubit.state.spec.fromProduct, 'business-cards');
      cubit.applyProduct('');
      expect(cubit.state.spec.fromProduct, 'business-cards');
    });
  });
}
