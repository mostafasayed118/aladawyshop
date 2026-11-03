import 'package:adawy_auth/adawy_auth.dart';
import 'package:adawy_core/adawy_core.dart';
import 'package:adawy_l10n/l10n_x.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

/// AUTH-CYCLE Task C/D: the login page's ADDITIVE self-service links
/// (onForgotPassword / onSignUp  null default). Contract: non-null renders
/// the two TextButtons and tapping invokes the callbacks; null (every legacy
/// composition, the frozen harnesses) renders NOTHING.
///
/// Lives in shop_app (not adawy_auth): the AR assertions need
/// flutter_localizations delegates, which adawy_auth deliberately does NOT
/// depend on (frozen passkey_login_page_test.dart posture)  shop_app does.

const _testConfig = AuthConfig(
  demoEmail: 'test@adawy.test',
  demoPassword: 'Test#1234',
  demoOtp: '654321',
);

AuthCubit makeLinksCubit() {
  final repo = AuthRepository(SecureStorageService(), _testConfig);
  return AuthCubit(repo, SecureStorageService());
}

Future<void> pumpLogin(
  WidgetTester t, {
  VoidCallback? onForgotPassword,
  VoidCallback? onSignUp,
}) => t.pumpWidget(
  MaterialApp(
    locale: const Locale('ar'),
    supportedLocales: const [Locale('ar'), Locale('en')],
    localizationsDelegates: const [
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    home: BlocProvider.value(
      value: makeLinksCubit(),
      child: LoginPage(
        onOtpRequired: () {},
        onForgotPassword: onForgotPassword,
        onSignUp: onSignUp,
      ),
    ),
  ),
);

void main() {
  final str = AppStrings('ar');

  testWidgets(
    'non-null callbacks: both links render and tapping invokes them',
    (t) async {
      var forgotTaps = 0;
      var signUpTaps = 0;
      await pumpLogin(
        t,
        onForgotPassword: () => forgotTaps++,
        onSignUp: () => signUpTaps++,
      );
      await t.pumpAndSettle();

      expect(find.text(str.forgotPassword), findsOneWidget);
      expect(find.text(str.groupAuthCreateAccountCta), findsOneWidget);

      await t.tap(find.text(str.forgotPassword));
      await t.pump();
      expect(forgotTaps, 1);
      expect(signUpTaps, 0);

      await t.tap(find.text(str.groupAuthCreateAccountCta));
      await t.pump();
      expect(signUpTaps, 1);
      for (var i = 0; i < 10; i++) {
        await t.pump(const Duration(milliseconds: 20));
      }
    },
  );

  testWidgets('null callbacks (default contract): the links are ABSENT', (
    t,
  ) async {
    await pumpLogin(t);
    await t.pumpAndSettle();

    expect(find.text(str.forgotPassword), findsNothing);
    expect(find.text(str.groupAuthCreateAccountCta), findsNothing);
    for (var i = 0; i < 10; i++) {
      await t.pump(const Duration(milliseconds: 20));
    }
  });
}
