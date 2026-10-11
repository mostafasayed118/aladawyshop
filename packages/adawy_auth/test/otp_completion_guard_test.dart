import 'dart:async';

import 'package:adawy_auth/adawy_auth.dart';
import 'package:adawy_core/adawy_core.dart';
import 'package:dartz/dartz.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:pinput/pinput.dart';

import 'helpers/auth_test_helpers.dart';

/// E3 regression: Pinput onCompleted must be ignored while a verification
/// is already loading; failures surface as a localized error snackbar.
/// (No OTP-page test file existed before this fix.)
class _CountingOtpRepo extends AuthRepository {
  int verifyCalls = 0;
  Completer<Either<AuthFailure, bool>> gate = Completer();

  _CountingOtpRepo(super.store, super.config);

  @override
  Future<Either<AuthFailure, bool>> verifyOtp(String code) async {
    verifyCalls++;
    return gate.future;
  }
}

void main() {
  Future<({AuthCubit cubit, _CountingOtpRepo repo})> pumpOtp(
    WidgetTester t,
  ) async {
    final mem = TestMemoryStorage();
    final store = SecureStorageService(mem);
    final repo = _CountingOtpRepo(store, testAuthConfig);
    final cubit = AuthCubit(repo, store);
    addTearDown(cubit.close);
    // OtpPage's AdawyAppBar reads GoRouter via context.canPop(): a MINIMAL
    // router (one stub route, house pattern from forgot_password_page_test).
    final router = GoRouter(
      initialLocation: '/test',
      routes: [
        GoRoute(
          path: '/test',
          builder: (_, _) => BlocProvider.value(
            value: cubit,
            child: OtpPage(
              onPatternSetup: () {},
              onPatternRequired: () {},
            ),
          ),
        ),
      ],
    );
    await t.pumpWidget(MaterialApp.router(routerConfig: router));
    await t.pump();
    await t.pump();
    return (cubit: cubit, repo: repo);
  }

  void complete(WidgetTester t, String code) {
    t.widget<Pinput>(find.byType(Pinput)).onCompleted?.call(code);
  }

  /// Flush rule (forgot_password_page_test lesson): small 20ms steps only,
  /// every test ends unmounted so the page's one-shot animate timers and
  /// the snackbar auto-dismiss never outlive the tree.
  Future<void> finish(WidgetTester t) async {
    for (var i = 0; i < 25; i++) {
      await t.pump(const Duration(milliseconds: 20));
    }
    await t.pumpWidget(const SizedBox.shrink());
    await t.pump();
  }

  testWidgets('E3: completions while loading are ignored', (t) async {
    final h = await pumpOtp(t);

    complete(t, '111111');
    await t.pump();
    expect(h.repo.verifyCalls, 1);
    expect(h.cubit.state.status, AuthStatus.loading);

    // Double-paste / auto-fill echo during the in-flight verify: swallowed.
    complete(t, '222222');
    await t.pump();
    complete(t, '333333');
    await t.pump();
    expect(h.repo.verifyCalls, 1);

    h.repo.gate.complete(const Right(true));
    await t.pump();
    await t.pump();
    expect(h.repo.verifyCalls, 1);
    await finish(t);
  });

  testWidgets('E3: a failed verify shows the error snackbar', (t) async {
    final h = await pumpOtp(t);

    complete(t, '000000');
    await t.pump();
    h.repo.gate.complete(
      const Left(AuthFailure('auth.otp_wrong', code: AuthErrorCode.otpWrong)),
    );
    await t.pump();
    await t.pump();

    expect(h.cubit.state.status, AuthStatus.error);
    expect(find.byType(SnackBar), findsOneWidget);
    await finish(t);
  });
}
