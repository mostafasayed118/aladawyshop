import 'package:adawy_auth/adawy_auth.dart';
import 'package:adawy_core/adawy_core.dart';
import 'package:adawy_l10n/adawy_l10n.dart';
import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:shop_app/injection.dart';
import 'package:shop_app/shared/data/onboarding_version_store.dart';
import 'package:shop_app/shared/routing/router.dart';

/// SPLASH-FIX WAVE C6 (additive): the router's ONBOARDING gate  the
/// `onboardingArmed` branch of buildShopRouter's redirect, which no existing
/// test covers (auth_gate_test.dart covers the PURE gateRedirect only; the
/// armed branch lives in the closure var and had no seam).
///
/// Harness = router_error_test.dart's pattern (MaterialApp.router over the
/// PRODUCTION factory) + the two documented FakeAsync disciplines: bounded
/// 20 ms pumps only (the onboarding page runs flutter_animate one-shots;
/// pumpAndSettle hung the zone before  auth_gate_test.dart's close-out),
/// and the AuthCubit is NEVER closed (the refreshListenable close-order
/// deadlock lesson  the router's dispose cancels the subscription).
void main() {
  setUp(() async {
    await sl.reset();
    SharedPreferences.setMockInitialValues({});
    // The /login builder resolves the prefill config from the composition
    // root; empty autofill = the stock define-less posture.
    sl.registerSingleton<AuthConfig>(
      const AuthConfig(demoEmail: '', demoPassword: '', demoOtp: ''),
    );
  });

  tearDown(() async {
    await sl.reset();
  });

  testWidgets(
    'armed cold entry is held at /onboarding; onDone disarms + writes',
    (tester) async {
      // A real cubit at its boot seed (restoring: true)  the armed branch
      // returns BEFORE gateRedirect reads any state, and restore() is never
      // driven, so the gate's post-disarm decision stays the restoring hold.
      final auth = AuthCubit(
        AuthRepository(
          SecureStorageService(),
          const AuthConfig(demoEmail: '', demoPassword: '', demoOtp: ''),
        ),
        SecureStorageService(),
      );
      final router = buildShopRouter(auth, onboardingPending: true);

      await tester.pumpWidget(
        // BlocProvider.value (NOT create): app.dart provides the SAME cubit
        // above MaterialApp (LoginPage.initState reads it); .value never closes
        // it on unmount  the documented close-order deadlock lesson.
        BlocProvider<AuthCubit>.value(
          value: auth,
          child: MaterialApp.router(
            routerConfig: router,
            locale: const Locale('en'),
            supportedLocales: const [Locale('ar'), Locale('en')],
            localizationsDelegates: const [
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 20));
      await tester.pump(const Duration(milliseconds: 20));

      // Armed: the boot entry is held at /onboarding.
      expect(find.byType(AdawyOnboardingPage), findsOneWidget);

      // Skip -> onDone: write the seen-version, disarm, go('/login').
      await tester.tap(find.text(const AppStrings('en').skip));
      await tester.pump(const Duration(milliseconds: 20));
      await tester.pump(const Duration(milliseconds: 20));

      // Disarm proof: /login renders and STAYS (an armed redirect would
      // bounce straight back to /onboarding; the restoring hold keeps /login).
      expect(find.byType(AdawyOnboardingPage), findsNothing);
      expect(find.byType(LoginPage), findsOneWidget);

      // The write landed (the boot predicate reads null -> pending before it).
      final seen = await const SharedPrefsOnboardingVersionStore().read();
      expect(seen, kOnboardingVersion);

      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byType(AdawyOnboardingPage), findsNothing);
      expect(find.byType(LoginPage), findsOneWidget);
    },
  );
}
