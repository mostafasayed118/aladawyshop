import 'package:adawy_auth/adawy_auth.dart';
import 'package:adawy_core/adawy_core.dart';
import 'package:adawy_l10n/adawy_l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:shop_app/injection.dart';
import 'package:shop_app/features/account/presentation/pages/sign_up_page.dart';
import 'package:shop_app/shared/routing/router.dart';

import 'notifications_test_support.dart' show strTest;

/// AUTH-CYCLE G4 (Task D): self sign-up through the REAL [SignUpPage].
/// Client validation (name/email/length/match) blocks before the repository;
/// a fake [SupabaseAuthClient].signUp scripts both outcomes (auto-confirm
/// session / needsEmailConfirmation) — the session-persist behavior is the
/// real repository's.
///
/// The page is pumped DIRECTLY (no shell, no staggered grid — the pump class
/// that hung the FakeAsync zone in the full-router attempts). Only the
/// check-inbox CTA test uses a MINIMAL two-route router (Scaffold markers,
/// zero animation timers) to prove the /login target.

/// In-memory storage — SecureStorageService needs a platform channel.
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

class _FakeSignUpBackend extends SupabaseAuthClient {
  _FakeSignUpBackend(_Memory probeStore)
    : super(
        dio: DioFactory.create(
          company: CompanyConfig('supplies'),
          secureStorage: SecureStorageService(probeStore),
          enableLogging: false,
        ),
        supabaseUrl: 'https://fake.projects.supabase.co',
        anonKey: 'test-anon-key',
      );

  int signUpCalls = 0;
  bool fail = false;
  bool needsConfirmation = false;
  String? email;
  String? password;
  String? displayName;

  @override
  Future<SupabaseSignUpResult> signUp({
    required String email,
    required String password,
    Map<String, Object?> userData = const {},
  }) async {
    signUpCalls++;
    this.email = email;
    this.password = password;
    displayName = userData['display_name'] as String?;
    if (fail) {
      throw const SupabaseAuthException('auth.signup_failed', 400);
    }
    if (needsConfirmation) {
      return const SupabaseSignUpResult(
        session: null,
        needsEmailConfirmation: true,
      );
    }
    return const SupabaseSignUpResult(
      session: SupabaseSession(
        accessToken: 'signup-access-token',
        refreshToken: 'signup-refresh',
        userId: 'u1',
        email: 'new@adawy.com',
        expiresIn: 3600,
      ),
      needsEmailConfirmation: false,
    );
  }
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

  Future<({AuthCubit cubit, _FakeSignUpBackend backend, _Memory mem})>
  pumpPage(WidgetTester t, {bool fail = false}) async {
    final mem = _Memory();
    final store = SecureStorageService(mem);
    final backend = _FakeSignUpBackend(mem)..fail = fail;
    final repo = AuthRepository(store, _config, null, backend);
    sl.registerSingleton<AuthRepository>(repo);
    final cubit = AuthCubit(repo, store);
    // A MINIMAL router (two stub routes, zero animation timers) — the page's
    // AdawyAppBar reads GoRouter via context.canPop(). No refreshListenable:
    // redirect coverage is the (separately unit-tested) gateRedirect.
    final router = GoRouter(
      initialLocation: '/test',
      routes: [
        GoRoute(
          path: '/test',
          builder: (_, _) => BlocProvider.value(
            value: cubit,
            child: const SignUpPage(),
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

  /// Small-step clock flush + unmount. SignUpPage carries no periodic timer
  /// (only the snackbar auto-dismiss) — the unmount is belt-and-braces.
  Future<void> finish(WidgetTester t) async {
    for (var i = 0; i < 250; i++) {
      await t.pump(const Duration(milliseconds: 20));
    }
    await t.pumpWidget(const SizedBox.shrink());
    await t.pump();
  }

  /// Fills every field VALID except [badField] (set to null to skip it).
  Future<void> fillForm(
    WidgetTester t,
    AppStrings str, {
    String? badField,
    String? confirm,
  }) async {
    if (badField != 'name') {
      await t.enterText(find.widgetWithText(TextField, str.displayName), 'مصطفى');
    }
    if (badField != 'email') {
      await t.enterText(
        find.widgetWithText(TextField, str.email),
        'new@adawy.com',
      );
    } else {
      await t.enterText(find.widgetWithText(TextField, str.email), 'no-shape');
    }
    if (badField != 'pass') {
      await t.enterText(
        find.widgetWithText(TextField, str.groupAuthPasswordLabel),
        'secret7',
      );
    } else {
      await t.enterText(
        find.widgetWithText(TextField, str.groupAuthPasswordLabel),
        '123',
      );
    }
    await t.enterText(
      find.widgetWithText(TextField, str.confirmPassword),
      confirm ?? (badField == 'pass' ? '123' : 'secret7'),
    );
    await t.pump();
    await t.tap(find.widgetWithText(FilledButton, str.signUpAction));
    await t.pump();
    await t.pump();
  }

  String? errorOf(WidgetTester t, Finder field) =>
      t.widget<TextField>(field).decoration?.errorText;

  final str = strTest('ar');

  testWidgets('validation: an empty name blocks submit with fieldRequired', (
    t,
  ) async {
    final h = await pumpPage(t);
    await fillForm(t, str, badField: 'name');

    expect(
      errorOf(t, find.widgetWithText(TextField, str.displayName)),
      str.fieldRequired,
    );
    expect(h.backend.signUpCalls, 0);
    await finish(t);
  });

  testWidgets('validation: a malformed email blocks submit with invalidEmail', (
    t,
  ) async {
    final h = await pumpPage(t);
    await fillForm(t, str, badField: 'email');

    expect(
      errorOf(t, find.widgetWithText(TextField, str.email)),
      str.invalidEmail,
    );
    expect(h.backend.signUpCalls, 0);
    await finish(t);
  });

  testWidgets('validation: a short password blocks submit with passwordTooShort', (
    t,
  ) async {
    final h = await pumpPage(t);
    await fillForm(t, str, badField: 'pass');

    expect(
      errorOf(
        t,
        find.widgetWithText(TextField, str.groupAuthPasswordLabel),
      ),
      str.passwordTooShort,
    );
    expect(h.backend.signUpCalls, 0);
    await finish(t);
  });

  testWidgets('validation: a mismatched confirm blocks submit with passwordMismatch', (
    t,
  ) async {
    final h = await pumpPage(t);
    await fillForm(t, str, confirm: 'different');

    expect(
      errorOf(t, find.widgetWithText(TextField, str.confirmPassword)),
      str.passwordMismatch,
    );
    expect(h.backend.signUpCalls, 0);
    await finish(t);
  });

  testWidgets('success: signUp called once → session persisted → authenticated', (
    t,
  ) async {
    final h = await pumpPage(t);
    await fillForm(t, str);

    expect(h.backend.signUpCalls, 1);
    expect(h.backend.email, 'new@adawy.com');
    expect(h.backend.displayName, 'مصطفى');
    expect(h.backend.password, 'secret7');
    // The repository persisted the auto-confirm session; the page re-ran
    // AuthCubit.restore() → authenticated (the G1 redirect, unit-tested
    // separately, takes it from /sign-up to /home).
    expect(await SecureStorageService(h.mem).isSupabaseSession(), isTrue);
    expect(h.cubit.state.status, AuthStatus.authenticated);
    await finish(t);
  });

  testWidgets('needsEmailConfirmation: check-inbox state + CTA routes /login', (
    t,
  ) async {
    final mem = _Memory();
    final store = SecureStorageService(mem);
    final backend = _FakeSignUpBackend(mem)..needsConfirmation = true;
    final repo = AuthRepository(store, _config, null, backend);
    sl.registerSingleton<AuthRepository>(repo);
    final cubit = AuthCubit(repo, store);
    final router = GoRouter(
      initialLocation: '/sign-up',
      refreshListenable: GoRouterRefreshStream(cubit.stream),
      routes: [
        GoRoute(
          path: '/sign-up',
          builder: (_, _) => BlocProvider.value(
            value: cubit,
            child: const SignUpPage(),
          ),
        ),
        GoRoute(
          path: '/login',
          builder: (_, _) => const Scaffold(body: Text('LOGIN-MARKER')),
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
    await fillForm(t, str);

    expect(backend.signUpCalls, 1);
    // NOTHING persisted — no session to restore.
    expect(await store.isSupabaseSession(), isFalse);
    expect(cubit.state.status, AuthStatus.initial);
    expect(find.text(str.signUpCheckInbox), findsOneWidget);

    // The sign-in CTA go()es /login (public while signed out → stays).
    await t.tap(find.widgetWithText(FilledButton, str.groupAuthLoginCta));
    await t.pump();
    await t.pump();
    expect(
      router.routerDelegate.currentConfiguration.uri.path,
      '/login',
    );
    expect(find.text('LOGIN-MARKER'), findsOneWidget);

    for (var i = 0; i < 50; i++) {
      await t.pump(const Duration(milliseconds: 20));
    }
    await t.pumpWidget(const SizedBox.shrink());
    await t.pump();
    await cubit.close();
  });

  testWidgets('signUp failure → localized signupFailed snackbar, form stays', (
    t,
  ) async {
    await pumpPage(t, fail: true);
    await fillForm(t, str);

    expect(
      find.text(str.authError(AuthErrorCode.signupFailed)),
      findsOneWidget,
    );
    // No session, still on the form (the CTA is the only signUpAction-filled
    // button — its presence = the form view, not the check-inbox state).
    expect(
      find.widgetWithText(FilledButton, str.signUpAction),
      findsOneWidget,
    );
    await finish(t);
  });
}
