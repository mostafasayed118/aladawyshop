import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pack_app/features/contact/data/contact_repository.dart';
import 'package:pack_app/features/contact/data/remote_contact_repository.dart';
import 'package:pack_app/features/contact/presentation/cubit/contact_cubit.dart';
import 'package:pack_app/shared/domain/contact_models.dart';

import 'test_supabase_config.dart';

class FakeContactRepo implements ContactRepository {
  final ContactResult result;
  FakeContactRepo(this.result);
  @override
  Future<ContactResult> submitContact(ContactMessage message) async => result;
}

/// Fake client for the remote-default error-mapping test: throws like a
/// transport failure would  no Dio, no socket, zero live calls. Config is
/// injected explicitly (fail-closed contract: stock test has no defines).
class ThrowingContactClient extends PackContactApiClient {
  ThrowingContactClient()
    : super(
        dio: Dio(BaseOptions(baseUrl: 'https://test.functions/v1')),
        config: testSupabase,
      );
  @override
  Future<String> submitContact(Map<String, dynamic> payload) async =>
      throw Exception('transport down');
}

void main() {
  group('ContactCubit', () {
    test('initial: empty message, submit gated', () {
      final cubit = ContactCubit(repo: MockContactRepository());
      addTearDown(cubit.close);
      expect(cubit.state.canSubmit, isFalse);
      expect(cubit.state.isDone, isFalse);
      expect(cubit.state.isSubmitting, isFalse);
    });

    test('name alone does not open the gate', () {
      final cubit = ContactCubit(repo: MockContactRepository())
        ..updateName('أحمد');
      addTearDown(cubit.close);
      expect(cubit.state.canSubmit, isFalse);
    });

    test('whitespace-only name does not open the gate', () {
      final cubit = ContactCubit(repo: MockContactRepository())
        ..updateName('   ')
        ..updateEmail('ahmed@test.com')
        ..updatePhone('123456');
      addTearDown(cubit.close);
      expect(cubit.state.canSubmit, isFalse);
    });

    test('email must contain @ (quote client rule)', () {
      final cubit = ContactCubit(repo: MockContactRepository())
        ..updateName('أحمد')
        ..updateEmail('ahmed-at-test')
        ..updatePhone(
          '01012345678',
        ); // SW-2 UNFREEZE 2026-10-16 owner-ratified (Egyptian phone rule)
      addTearDown(cubit.close);
      expect(cubit.state.canSubmit, isFalse);
      cubit.updateEmail('ahmed@test.com');
      expect(cubit.state.canSubmit, isTrue);
    });

    test('phone needs at least 6 chars (quote client rule)', () {
      final cubit = ContactCubit(repo: MockContactRepository())
        ..updateName('أحمد')
        ..updateEmail('ahmed@test.com')
        ..updatePhone('12345');
      addTearDown(cubit.close);
      expect(cubit.state.canSubmit, isFalse);
      cubit.updatePhone(
        '01012345678',
      ); // SW-2 UNFREEZE 2026-10-16 owner-ratified (Egyptian phone rule)
      expect(cubit.state.canSubmit, isTrue);
    });

    // SW-2 UNFREEZE 2026-10-16 owner-ratified (Egyptian phone rule) —
    // ADDITIVE negative pin: the old-friendly feed 123456 no longer opens
    // the gate; a +20-prefixed Egyptian mobile does. Both arms in one test.
    test('phone must be a valid Egyptian mobile (SW-2 additive pin)', () {
      final cubit = ContactCubit(repo: MockContactRepository())
        ..updateName('أحمد')
        ..updateEmail('ahmed@test.com')
        ..updatePhone('123456');
      addTearDown(cubit.close);
      expect(cubit.state.canSubmit, isFalse);
      cubit.updatePhone('+201012345678');
      expect(cubit.state.canSubmit, isTrue);
    });

    test('message body is optional', () {
      final cubit = ContactCubit(repo: MockContactRepository())
        ..updateName('أحمد')
        ..updateEmail('ahmed@test.com')
        ..updatePhone(
          '01012345678',
        ); // SW-2 UNFREEZE 2026-10-16 owner-ratified (Egyptian phone rule)
      addTearDown(cubit.close);
      expect(cubit.state.canSubmit, isTrue);
    });

    test('submit success stores the reference', () async {
      final cubit = ContactCubit(
        repo: FakeContactRepo(ContactSuccess('CT-T-1')),
      );
      addTearDown(cubit.close);
      cubit
        ..updateName('أحمد')
        ..updateEmail('ahmed@test.com')
        ..updatePhone(
          '01012345678',
        ); // SW-2 UNFREEZE 2026-10-16 owner-ratified (Egyptian phone rule)
      await cubit.submit();
      expect(cubit.state.submittedRef, 'CT-T-1');
      expect(cubit.state.isDone, isTrue);
      expect(cubit.state.isSubmitting, isFalse);
    });

    test('submit is a no-op while the form is invalid', () async {
      final cubit = ContactCubit(
        repo: FakeContactRepo(ContactSuccess('CT-T-1')),
      );
      addTearDown(cubit.close);
      await cubit.submit();
      expect(cubit.state.isDone, isFalse);
    });

    test('submit failure surfaces the typed failure', () async {
      final cubit = ContactCubit(repo: FakeContactRepo(ContactFailure()));
      addTearDown(cubit.close);
      cubit
        ..updateName('أحمد')
        ..updateEmail('ahmed@test.com')
        ..updatePhone(
          '01012345678',
        ); // SW-2 UNFREEZE 2026-10-16 owner-ratified (Egyptian phone rule)
      await cubit.submit();
      expect(cubit.state.failure, isNotNull);
      expect(cubit.state.isDone, isFalse);
    });

    test('startNewMessage resets everything', () async {
      final cubit = ContactCubit(
        repo: FakeContactRepo(ContactSuccess('CT-T-1')),
      );
      addTearDown(cubit.close);
      cubit
        ..updateName('أحمد')
        ..updateEmail('ahmed@test.com')
        ..updatePhone('123456');
      await cubit.submit();
      cubit.startNewMessage();
      expect(cubit.state.isDone, isFalse);
      expect(cubit.state.canSubmit, isFalse);
      expect(cubit.state.message.name, isEmpty);
    });
  });

  group('MockContactRepository', () {
    test('returns CT-<year>-<seq> after the 600ms round-trip', () async {
      final repo = MockContactRepository();
      final r1 = await repo.submitContact(
        const ContactMessage(
          name: 'أحمد',
          email: 'ahmed@test.com',
          phone: '123456',
        ),
      );
      expect(r1, isA<ContactSuccess>());
      final ref1 = (r1 as ContactSuccess).reference;
      expect(ref1, startsWith('CT-${DateTime.now().year}-'));
      final r2 = await repo.submitContact(const ContactMessage());
      final ref2 = (r2 as ContactSuccess).reference;
      expect(
        int.parse(ref2.split('-').last),
        int.parse(ref1.split('-').last) + 1,
      );
    });
  });

  group('Remote-first defaults (PACK-API-DEFAULT)', () {
    test('bare cubit wires the remote composition (fail-closed)', () {
      // The default repo IS the remote composition: under stock `flutter
      // test` (no dart-defines) constructing it now throws from
      // SupabaseConfig.resolve() (CORE-HARDEN C1 fail-closed contract) —
      // a Mock repo would never throw, so the throw itself proves the
      // default is remote.
      expect(() => ContactCubit(), throwsStateError);
    });

    test('transport throw collapses to the cubit failure state', () async {
      final cubit = ContactCubit(
        repo: RemoteContactRepository(ThrowingContactClient()),
      );
      addTearDown(cubit.close);
      cubit
        ..updateName('أحمد')
        ..updateEmail('ahmed@test.com')
        ..updatePhone(
          '01012345678',
        ); // SW-2 UNFREEZE 2026-10-16 owner-ratified (Egyptian phone rule)
      await cubit.submit();
      expect(cubit.state.failure, isNotNull);
      expect(cubit.state.isDone, isFalse);
      expect(cubit.state.isSubmitting, isFalse);
    });
  });
}
