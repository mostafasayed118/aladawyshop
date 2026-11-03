import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:adawy_auth/adawy_auth.dart';
import 'package:adawy_core/adawy_core.dart';
import 'package:adawy_l10n/adawy_l10n.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:shop_app/injection.dart';
import 'package:shop_app/features/account/presentation/pages/forgot_password_page.dart';

import 'notifications_test_support.dart' show strTest;

/// AUTH-CYCLE G3 (Task D): the forgot-password flow  email → 6-digit code →
/// new password  through the REAL [ForgotPasswordPage] pumped DIRECTLY
/// (no router, no shell: the page needs only `sl<AuthRepository>` + an
/// AuthCubit provider). The repository is the REAL [AuthRepository] composed
/// with a fake [SupabaseAuthClient] so the session-persist-at-verify behavior
/// is exercised for real.
///
/// Flush rule (probed 2026-10-08): small 20ms steps only  a single big elapse
/// hangs the zone; every test ends unmounted (dispose cancels the page-local
/// resend periodic).

/// In-memory storage  SecureStorageService needs a platform channel.
class _Memory extends FlutterSecureStorage {
  final Map<String, String> map = <String, String>{};
  @override
  Future<String?> read({
    required String key,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async => map[key];
  @override
  Future<void> write({
    required String key,
    required String? value,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    if (value == null) {
      map.remove(key);
    } else {
      map[key] = value;
    }
  }

  @override
  Future<void> deleteAll({
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async => map.clear();
}

class _FakeResetBackend extends SupabaseAuthClient {
  _FakeResetBackend(_Memory probeStore)
    : super(
        dio: DioFactory.create(
          company: CompanyConfig('supplies'),
          secureStorage: SecureStorageService(probeStore),
          enableLogging: false,
        ),
        supabaseUrl: 'https://fake.projects.supabase.co',
        anonKey: 'test-anon-key',
      ) {
    // The account PUT is short-circuited at the HTTP-ADAPTER layer
    // (in-memory, microtask-level, pump-driven).
    dio.httpClientAdapter = _AccountPutAdapter(this);
  }

  static const correctCode = '654321';

  int sendCalls = 0;
  int verifyCalls = 0;
  int updateCalls = 0;
  String? sentEmail;
  String? verifiedCode;
  String? newPassword;

  @override
  Future<void> sendEmailOtp({required String email}) async {
    sendCalls++;
    sentEmail = email;
  }

  @override
  Future<SupabaseSession> verifyEmailOtp({
    required String email,
    required String code,
  }) async {
    verifyCalls++;
    verifiedCode = code;
    if (code != correctCode) {
      throw const SupabaseAuthException('auth.gotrue_otp_invalid', 403);
    }
    return const SupabaseSession(
      accessToken: 'reset-access-token',
      refreshToken: 'reset-refresh',
      userId: 'u1',
      email: 'mustafa@adawy.com',
      expiresIn: 3600,
    );
  }
}

/// In-memory HTTP adapter for the account PUT (PUT /auth/v1/user).
class _AccountPutAdapter implements HttpClientAdapter {
  final _FakeResetBackend backend;
  _AccountPutAdapter(this.backend);

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    if (options.method == 'PUT' && options.path.contains('/auth/v1/user')) {
      backend.updateCalls++;
      backend.newPassword =
          (options.data as Map<String, Object?>?)?['password'] as String?;
      return ResponseBody.fromString(
        jsonEncode(<String, Object?>{
          'id': 'u9',
          'email': 'mustafa@adawy.com',
          'user_metadata': <String, Object?>{'display_name': 'مصطفى'},
        }),
        200,
        headers: const {
          Headers.contentTypeHeader: [Headers.jsonContentType],
        },
      );
    }
    throw StateError('unexpected ${options.method} ${options.path}');
  }

  @override
  void close({bool force = false}) {}
}

const _config = AuthConfig(
  demoEmail: 'demo@adawygroup.com',
  demoPassword: 'demo-pass',
  demoOtp: '123456',
);

void main() {
  setUp(() async {
    await sl.reset();
  });

  tearDown(() async {
    await sl.reset();
  });

  Future<({AuthCubit cubit, _FakeResetBackend backend, _Memory mem})> pumpFlow(
    WidgetTester t,
  ) async {
    final mem = _Memory();
    final store = SecureStorageService(mem);
    final backend = _FakeResetBackend(mem);
    final repo = AuthRepository(store, _config, null, backend);
    sl.registerSingleton<AuthRepository>(repo);
    final cubit = AuthCubit(repo, store);
    // A MINIMAL router (two stub routes, zero animation timers)  the pages'
    // AdawyAppBar reads GoRouter via context.canPop(). No refreshListenable:
    // redirect coverage is the (separately unit-tested) gateRedirect.
    final router = GoRouter(
      initialLocation: '/test',
      routes: [
        GoRoute(
          path: '/test',
          builder: (_, _) => BlocProvider.value(
            value: cubit,
            child: const ForgotPasswordPage(),
          ),
        ),
      ],
    );
    await t.pumpWidget(
      MaterialApp.router(
        routerConfig: router,
        locale: const Locale('ar'),
        supportedLocales: const [Locale('ar'), Locale('en')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
      ),
    );
    await t.pump();
    await t.pump();
    return (cubit: cubit, backend: backend, mem: mem);
  }

  /// Small-step clock flush + unmount (kills the resend periodic via dispose).
  Future<void> finish(WidgetTester t) async {
    for (var i = 0; i < 250; i++) {
      await t.pump(const Duration(milliseconds: 20));
    }
    await t.pumpWidget(const SizedBox.shrink());
    await t.pump();
  }

  Future<void> driveToCodeStep(WidgetTester t, AppStrings str) async {
    await t.enterText(
      find.widgetWithText(TextField, str.email),
      'mustafa@adawy.com',
    );
    await t.pump(); // flush the rebuild before tapping (stale-onPressed lesson)
    await t.tap(find.widgetWithText(FilledButton, str.sendCode));
    await t.pump();
    await t.pump();
  }

  Future<void> driveToPasswordStep(WidgetTester t, AppStrings str) async {
    await driveToCodeStep(t, str);
    await t.enterText(
      find.widgetWithText(TextField, str.resetCodeHint),
      _FakeResetBackend.correctCode,
    );
    await t.pump();
    await t.tap(find.widgetWithText(FilledButton, str.verifyCode));
    await t.pump();
    await t.pump();
  }

  final str = strTest('ar');

  testWidgets('email step: a malformed email blocks the send', (t) async {
    final h = await pumpFlow(t);
    await t.enterText(
      find.widgetWithText(TextField, str.email),
      'not-an-email',
    );
    await t.pump();
    await t.tap(find.widgetWithText(FilledButton, str.sendCode));
    await t.pump();
    await t.pump();

    expect(find.text(str.invalidEmail), findsOneWidget);
    expect(h.backend.sendCalls, 0);
    // Still on the email step (the field is there, no code field appeared).
    expect(find.widgetWithText(TextField, str.email), findsOneWidget);
    expect(find.widgetWithText(TextField, str.resetCodeHint), findsNothing);
    await finish(t);
  });

  testWidgets('email step: a valid email sends the OTP and advances', (
    t,
  ) async {
    final h = await pumpFlow(t);
    await driveToCodeStep(t, str);

    expect(h.backend.sendCalls, 1);
    expect(h.backend.sentEmail, 'mustafa@adawy.com');
    expect(find.widgetWithText(TextField, str.resetCodeHint), findsOneWidget);
    expect(find.widgetWithText(TextField, str.email), findsNothing);
    await finish(t);
  });

  testWidgets('code step: a wrong code shows the localized otpInvalid error', (
    t,
  ) async {
    final h = await pumpFlow(t);
    await driveToCodeStep(t, str);
    await t.enterText(
      find.widgetWithText(TextField, str.resetCodeHint),
      '000000',
    );
    await t.pump();
    await t.tap(find.widgetWithText(FilledButton, str.verifyCode));
    await t.pump();
    await t.pump();

    expect(find.text(str.authError(AuthErrorCode.otpInvalid)), findsOneWidget);
    expect(h.backend.verifyCalls, 1);
    // Still on the code step  and NOTHING was persisted.
    expect(find.widgetWithText(TextField, str.resetCodeHint), findsOneWidget);
    expect(await SecureStorageService(h.mem).isSupabaseSession(), isFalse);
    await finish(t);
  });

  testWidgets('code step: the correct code persists the session and advances', (
    t,
  ) async {
    final h = await pumpFlow(t);
    await driveToPasswordStep(t, str);

    expect(h.backend.verifiedCode, _FakeResetBackend.correctCode);
    // The verified code IS server auth  the session landed persisted.
    expect(await SecureStorageService(h.mem).isSupabaseSession(), isTrue);
    expect(find.widgetWithText(TextField, str.newPassword), findsOneWidget);
    await finish(t);
  });

  testWidgets('password step: short + mismatched passwords block the change', (
    t,
  ) async {
    final h = await pumpFlow(t);
    await driveToPasswordStep(t, str);

    // Too short.
    await t.enterText(find.widgetWithText(TextField, str.newPassword), '123');
    await t.pump();
    await t.enterText(
      find.widgetWithText(TextField, str.confirmPassword),
      '123',
    );
    await t.pump();
    await t.tap(find.widgetWithText(FilledButton, str.changePasswordSave));
    await t.pump();
    await t.pump();
    expect(find.text(str.passwordTooShort), findsOneWidget);
    expect(h.backend.updateCalls, 0);

    // Snackbars QUEUE (the new one waits out the previous one)  retire the
    // first before the second attempt. Small steps only: a single pump(4s)
    // elapse MISSES the auto-dismiss timer due exactly at its boundary.
    for (var i = 0; i < 250; i++) {
      await t.pump(const Duration(milliseconds: 20));
    }

    // Mismatch.
    await t.enterText(
      find.widgetWithText(TextField, str.newPassword),
      'abcdef',
    );
    await t.pump();
    await t.enterText(
      find.widgetWithText(TextField, str.confirmPassword),
      'abcdefg',
    );
    await t.pump();
    await t.tap(find.widgetWithText(FilledButton, str.changePasswordSave));
    await t.pump();
    await t.pump();
    expect(find.text(str.passwordMismatch), findsOneWidget);
    expect(h.backend.updateCalls, 0);
    await finish(t);
  });

  testWidgets('password step: success signs the user in', (t) async {
    final h = await pumpFlow(t);
    await driveToPasswordStep(t, str);

    await t.enterText(
      find.widgetWithText(TextField, str.newPassword),
      'newPass1',
    );
    await t.pump();
    await t.enterText(
      find.widgetWithText(TextField, str.confirmPassword),
      'newPass1',
    );
    await t.pump();
    await t.tap(find.widgetWithText(FilledButton, str.changePasswordSave));
    // The account PUT rides the factory dio  its pipeline advances on
    // real-duration pumps, so give the fake clock real time here.
    await t.pump(const Duration(milliseconds: 300));
    await t.pump(const Duration(milliseconds: 300));
    await t.pump();
    await t.pump();

    expect(h.backend.updateCalls, 1);
    expect(h.backend.newPassword, 'newPass1');
    expect(find.text(str.changePasswordSuccess), findsOneWidget);
    // The page re-runs AuthCubit.restore() off the persisted session: the
    // cubit emits authenticated; the (separately unit-tested) G1 redirect
    // takes it from /forgot-password to /home.
    expect(h.cubit.state.status, AuthStatus.authenticated);
    await finish(t);
  });

  testWidgets('resend throttle: 60s countdown, pump re-arms, resend restarts', (
    t,
  ) async {
    final h = await pumpFlow(t);
    await driveToCodeStep(t, str);
    expect(h.backend.sendCalls, 1);

    expect(find.widgetWithText(TextButton, str.resendIn(60)), findsOneWidget);
    expect(
      t
          .widget<TextButton>(find.widgetWithText(TextButton, str.resendIn(60)))
          .onPressed,
      isNull,
    );

    // Drive the page-local Timer.periodic through the fake clock.
    await t.pump(const Duration(seconds: 10));
    expect(find.widgetWithText(TextButton, str.resendIn(50)), findsOneWidget);

    await t.pump(const Duration(seconds: 50));
    final resend = find.widgetWithText(TextButton, str.resendCode);
    expect(resend, findsOneWidget);
    expect(t.widget<TextButton>(resend).onPressed, isNotNull);

    // A second successful send restarts the whole window.
    await t.tap(resend);
    await t.pump();
    await t.pump();
    expect(h.backend.sendCalls, 2);
    expect(find.widgetWithText(TextButton, str.resendIn(60)), findsOneWidget);
    expect(
      t
          .widget<TextButton>(find.widgetWithText(TextButton, str.resendIn(60)))
          .onPressed,
      isNull,
    );

    // No pending timer at test end: unmount while the window runs.
    await t.pumpWidget(const SizedBox.shrink());
    await t.pump();
  });
}
