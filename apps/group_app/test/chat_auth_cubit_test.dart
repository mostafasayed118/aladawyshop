import 'package:adawy_auth/adawy_auth.dart';
import 'package:adawy_core/adawy_core.dart';
import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:group_app/features/auth/data/chat_auth_boundary.dart';
import 'package:group_app/features/auth/data/chat_auth_gateway.dart';
import 'package:group_app/features/auth/presentation/cubit/chat_auth_cubit.dart';

class _FakeGateway implements ChatAuthGateway {
  final ChatIdentity? restoreResult;
  final Either<AuthFailure, ChatIdentity?> Function()? loginHandler;
  final Either<AuthFailure, SignUpOutcome> Function()? signUpHandler;
  int signOutCalls = 0;

  _FakeGateway({this.restoreResult, this.loginHandler, this.signUpHandler});

  @override
  Future<Either<AuthFailure, ChatIdentity?>> login({
    required String email,
    required String password,
  }) async => loginHandler?.call() ?? Right(restoreResult);

  @override
  Future<Either<AuthFailure, SignUpOutcome>> signUp({
    required String email,
    required String password,
    required String displayName,
  }) async =>
      signUpHandler?.call() ??
      const Right(SignUpOutcome(needsEmailConfirmation: false, signedIn: true));

  @override
  Future<ChatIdentity?> restore() async => restoreResult;

  @override
  Future<void> signOut() async => signOutCalls++;

  @override
  Future<String?> accessToken() async => null;
}

const _identity = ChatIdentity(
  userId: 'u-1',
  email: 'c@test.dev',
  displayName: 'Mustafa',
);

void main() {
  group('ChatAuthCubit', () {
    test('bootstrap: no stored session → signedOut', () async {
      final cubit = ChatAuthCubit(_FakeGateway(restoreResult: null));
      await cubit.bootstrap();
      expect(cubit.state.status, ChatAuthStatus.signedOut);
    });

    test('bootstrap: stored session → signedIn with identity', () async {
      final cubit = ChatAuthCubit(_FakeGateway(restoreResult: _identity));
      await cubit.bootstrap();
      expect(cubit.state.status, ChatAuthStatus.signedIn);
      expect(cubit.state.identity, _identity);
    });

    test('bootstrap is idempotent (no re-emit after first run)', () async {
      final gateway = _FakeGateway(restoreResult: null);
      final cubit = ChatAuthCubit(gateway);
      await cubit.bootstrap();
      await cubit.bootstrap();
      expect(cubit.state.status, ChatAuthStatus.signedOut);
    });

    test('signIn success → signedIn', () async {
      final cubit = ChatAuthCubit(
        _FakeGateway(
          restoreResult: _identity,
          loginHandler: () => const Right(_identity),
        ),
      );
      await cubit.signIn('c@test.dev', 'pw');
      expect(cubit.state.status, ChatAuthStatus.signedIn);
      expect(cubit.state.identity, _identity);
    });

    test(
      'signIn failure → failure carries the failure CODE (no text)',
      () async {
        final cubit = ChatAuthCubit(
          _FakeGateway(
            loginHandler: () => const Left(
              AuthFailure(
                'auth.invalid_credentials',
                code: AuthErrorCode.invalidCredentials,
              ),
            ),
          ),
        );
        await cubit.signIn('c@test.dev', 'bad');
        expect(cubit.state.status, ChatAuthStatus.failure);
        expect(cubit.state.code, AuthErrorCode.invalidCredentials);
        expect(cubit.state.identity, isNull);
      },
    );

    test('signIn demo-fallback null identity → networkFallback code', () async {
      final cubit = ChatAuthCubit(
        _FakeGateway(loginHandler: () => const Right(null)),
      );
      await cubit.signIn('x@y.z', 'pw');
      expect(cubit.state.status, ChatAuthStatus.failure);
      expect(cubit.state.code, AuthErrorCode.networkFallback);
    });

    test(
      'signUp needing confirmation → verifyEmail with pending email',
      () async {
        final cubit = ChatAuthCubit(
          _FakeGateway(
            signUpHandler: () => const Right(
              SignUpOutcome(needsEmailConfirmation: true, signedIn: false),
            ),
          ),
        );
        await cubit.createAccount('c@test.dev', 'pw', 'Mustafa');
        expect(cubit.state.status, ChatAuthStatus.verifyEmail);
        expect(cubit.state.pendingEmail, 'c@test.dev');
      },
    );

    test(
      'signUp auto-confirm (project default) → signedIn via restore',
      () async {
        final gateway = _FakeGateway(
          restoreResult: _identity,
          signUpHandler: () => const Right(
            SignUpOutcome(needsEmailConfirmation: false, signedIn: true),
          ),
        );
        final cubit = ChatAuthCubit(gateway);
        await cubit.createAccount('c@test.dev', 'pw', 'Mustafa');
        expect(cubit.state.status, ChatAuthStatus.signedIn);
        expect(cubit.state.identity, _identity);
      },
    );

    test('signUp failure → failure carries the failure CODE', () async {
      final cubit = ChatAuthCubit(
        _FakeGateway(
          signUpHandler: () => const Left(
            AuthFailure(
              'User already registered',
              code: AuthErrorCode.signupUnavailable,
            ),
          ),
        ),
      );
      await cubit.createAccount('c@test.dev', 'pw', 'Mustafa');
      expect(cubit.state.status, ChatAuthStatus.failure);
      expect(cubit.state.code, AuthErrorCode.signupUnavailable);
    });

    test('signOut → signedOut and the gateway was called', () async {
      final gateway = _FakeGateway(restoreResult: _identity);
      final cubit = ChatAuthCubit(gateway);
      await cubit.bootstrap();
      await cubit.signOut();
      expect(cubit.state.status, ChatAuthStatus.signedOut);
      expect(cubit.state.identity, isNull);
      expect(gateway.signOutCalls, 1);
    });
  });

  group('AuthRepositoryChatAuthGateway (demo-fallback mapping)', () {
    test(
      'networkFallback CODE → the networkFallback code (typed demo-gate)',
      () async {
        final gateway = AuthRepositoryChatAuthGateway(
          sharedRepository: _FakeAuthRepository(
            loginResult: const Left(
              AuthFailure(
                'auth.network_fallback',
                code: AuthErrorCode.networkFallback,
              ),
            ),
          ),
          sessionBoundary: _FakeBoundary(null),
        );
        final result = await gateway.login(email: 'c@test.dev', password: 'pw');
        expect(
          result.fold((f) => f.code, (_) => null),
          AuthErrorCode.networkFallback,
        );
      },
    );

    test(
      'invalidCredentials code passes through (NOT a network error)',
      () async {
        final gateway = AuthRepositoryChatAuthGateway(
          sharedRepository: _FakeAuthRepository(
            loginResult: const Left(
              AuthFailure(
                'auth.invalid_credentials',
                code: AuthErrorCode.invalidCredentials,
              ),
            ),
          ),
          sessionBoundary: _FakeBoundary(null),
        );
        final result = await gateway.login(
          email: 'c@test.dev',
          password: 'bad',
        );
        expect(
          result.fold((f) => f.message, (_) => ''),
          'auth.invalid_credentials',
        );
      },
    );

    test('legacy demo-email MESSAGE without the code passes through', () async {
      // Guards the S-7 switch: string matching is gone — only f.code maps.
      const demoEmail = 'demo@adawygroup.com';
      final gateway = AuthRepositoryChatAuthGateway(
        sharedRepository: _FakeAuthRepository(
          loginResult: const Left(
            AuthFailure('offline — try demo@$demoEmail instead'),
          ),
        ),
        sessionBoundary: _FakeBoundary(null),
      );
      final result = await gateway.login(email: 'x@y.z', password: 'pw');
      expect(result.fold((f) => f.message, (_) => ''), contains(demoEmail));
    });

    test('login success without a real session → network error', () async {
      final gateway = AuthRepositoryChatAuthGateway(
        sharedRepository: _FakeAuthRepository(
          loginResult: const Right('otp_required'),
        ),
        sessionBoundary: _FakeBoundary(null),
      );
      final result = await gateway.login(email: 'c@test.dev', password: 'pw');
      expect(
        result.fold((f) => f.code, (_) => null),
        AuthErrorCode.networkFallback,
      );
    });

    test('login success WITH a real session → identity', () async {
      final gateway = AuthRepositoryChatAuthGateway(
        sharedRepository: _FakeAuthRepository(
          loginResult: const Right('otp_required'),
          realSession: true,
        ),
        sessionBoundary: _FakeBoundary(_identity),
      );
      final result = await gateway.login(email: 'c@test.dev', password: 'pw');
      expect(result.fold((_) => null, (id) => id), _identity);
    });

    // OBSERVE-SEED (audit 2026-10-04b #3): both gateway failure branches
    // speak through the single diagnostic channel (codes only, warning).
    group('diagnostic channel', () {
      late List<AdawyLogEntry> captured;

      setUp(() {
        captured = <AdawyLogEntry>[];
        AdawyLog.sink = _CaptureSink(captured);
      });

      tearDown(() => AdawyLog.sink = const DeveloperLogSink());

      test(
        'networkFallback failure → warning logged + UNREWRAPPED pass-through',
        () async {
          final gateway = AuthRepositoryChatAuthGateway(
            sharedRepository: _FakeAuthRepository(
              loginResult: const Left(
                AuthFailure(
                  'auth.network_fallback',
                  code: AuthErrorCode.networkFallback,
                ),
              ),
            ),
            sessionBoundary: _FakeBoundary(null),
          );
          final result = await gateway.login(
            email: 'c@test.dev',
            password: 'pw',
          );
          expect(
            result.fold((f) => f.message, (_) => ''),
            'auth.network_fallback',
          );
          expect(captured.single.level, AdawyLogLevel.warning);
          expect(captured.single.context, 'group.chat_auth_gateway');
          expect(
            captured.single.message,
            contains('code=${AuthErrorCode.networkFallback.name}'),
          );
        },
      );

      test('demo-gate branch (no real session) → warning logged', () async {
        final gateway = AuthRepositoryChatAuthGateway(
          sharedRepository: _FakeAuthRepository(
            loginResult: const Right('otp_required'),
            realSession: false,
          ),
          sessionBoundary: _FakeBoundary(null),
        );
        final result = await gateway.login(email: 'c@test.dev', password: 'pw');
        expect(
          result.fold((f) => f.code, (_) => null),
          AuthErrorCode.networkFallback,
        );
        expect(captured.single.level, AdawyLogLevel.warning);
        expect(captured.single.context, 'group.chat_auth_gateway');
      });

      test('credential failure → NO log (not a diagnostic anomaly)', () async {
        final gateway = AuthRepositoryChatAuthGateway(
          sharedRepository: _FakeAuthRepository(
            loginResult: const Left(
              AuthFailure(
                'auth.invalid_credentials',
                code: AuthErrorCode.invalidCredentials,
              ),
            ),
          ),
          sessionBoundary: _FakeBoundary(null),
        );
        await gateway.login(email: 'c@test.dev', password: 'bad');
        expect(captured, isEmpty);
      });
    });
  });
}

class _CaptureSink implements AdawyLogSink {
  final List<AdawyLogEntry> entries;
  _CaptureSink(this.entries);

  @override
  void emit(AdawyLogEntry entry) => entries.add(entry);
}

/// Dio-free AuthRepository fake: overrides the two touchpoints the gateway
/// uses (login + hasRealSession) so no network or platform channel runs.
class _FakeAuthRepository extends AuthRepository {
  final Either<AuthFailure, String> loginResult;
  final bool realSession;

  _FakeAuthRepository({required this.loginResult, this.realSession = false})
    : super(
        SecureStorageService(),
        const AuthConfig(
          demoEmail: 'demo@adawygroup.com',
          demoPassword: '',
          demoOtp: '',
        ),
      );

  @override
  Future<Either<AuthFailure, String>> login(String email, String pass) async =>
      loginResult;

  @override
  Future<bool> hasRealSession() async => realSession;
}

class _FakeBoundary implements ChatAuthBoundary {
  final ChatIdentity? id;
  _FakeBoundary(this.id);

  @override
  Future<ChatIdentity?> restore() async => id;

  @override
  Future<void> signOut() async {}

  @override
  Future<String?> accessToken() async => null;

  @override
  Future<ChatIdentity?> identity() async => id;
}
