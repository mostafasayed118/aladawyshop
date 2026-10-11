import 'package:adawy_auth/adawy_auth.dart';
import 'package:adawy_core/adawy_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:shop_app/features/account/presentation/pages/forgot_password_page.dart';
import 'package:shop_app/injection.dart';

import 'notifications_test_support.dart' show strTest;

/// E7 regression: with NO [AuthRepository] registered, the forgot-password
/// actions must surface the existing localized fallback instead of
/// returning silently.
///
/// NOTE: [_repo] resolves once in initState, so a null repo pins the page
/// on the email step — only the send path is UI-reachable; the verify /
/// complete guards are symmetric defensive cover for the same seam.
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

void main() {
  setUp(() async {
    await sl.reset();
  });

  tearDown(() async {
    await sl.reset();
  });

  Future<AuthCubit> pumpNoRepo(WidgetTester t) async {
    // Deliberately NO sl.registerSingleton<AuthRepository> here.
    final store = SecureStorageService(_Memory());
    final cubit = AuthCubit(
      AuthRepository(
        store,
        const AuthConfig(
          demoEmail: 'demo@adawygroup.com',
          demoPassword: 'demo-pass',
          demoOtp: '123456',
        ),
      ),
      store,
    );
    addTearDown(cubit.close);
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
    return cubit;
  }

  final str = strTest('ar');

  testWidgets('E7: send with no repo shows otpSendFailed (no silent return)', (
    t,
  ) async {
    await pumpNoRepo(t);
    await t.enterText(
      find.widgetWithText(TextField, str.email),
      'mustafa@adawy.com',
    );
    await t.pump();
    await t.tap(find.widgetWithText(FilledButton, str.sendCode));
    await t.pump();
    await t.pump();

    expect(
      find.text(str.authError(AuthErrorCode.otpSendFailed)),
      findsOneWidget,
    );
    // Still on the email step — nothing advanced, nothing sent.
    expect(find.widgetWithText(TextField, str.email), findsOneWidget);

    for (var i = 0; i < 250; i++) {
      await t.pump(const Duration(milliseconds: 20));
    }
    await t.pumpWidget(const SizedBox.shrink());
    await t.pump();
  });
}
