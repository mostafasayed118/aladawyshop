import 'dart:async';

import 'package:adawy_auth/adawy_auth.dart';
import 'package:adawy_core/adawy_core.dart';
import 'package:dartz/dartz.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/auth_test_helpers.dart';

/// E2 regression: keyboard Done must route through the SAME guarded submit
/// as the CTA — while a login is loading (or a passkey ceremony is in
/// flight) a second submit is impossible.
class _CountingRepo extends AuthRepository {
  int loginCalls = 0;
  Completer<Either<AuthFailure, String>> gate = Completer();

  _CountingRepo(super.store, super.config);

  @override
  Future<Either<AuthFailure, String>> login(String email, String pass) async {
    loginCalls++;
    return gate.future;
  }
}

void main() {
  Future<({AuthCubit cubit, _CountingRepo repo})> pumpLogin(
    WidgetTester t,
  ) async {
    final mem = TestMemoryStorage();
    final store = SecureStorageService(mem);
    final repo = _CountingRepo(store, testAuthConfig);
    final cubit = AuthCubit(repo, store);
    addTearDown(cubit.close);
    await t.pumpWidget(
      // House pattern (passkey_login_page_test): plain MaterialApp, no
      // flutter_localizations dep in adawy_auth.
      MaterialApp(
        home: BlocProvider.value(
          value: cubit,
          child: LoginPage(onOtpRequired: () {}),
        ),
      ),
    );
    await t.pump();
    await t.pump();
    return (cubit: cubit, repo: repo);
  }

  testWidgets('E2: double submit while loading issues ONE login', (t) async {
    final h = await pumpLogin(t);
    await t.enterText(find.byType(TextField).at(0), 'test@adawy.test');
    await t.enterText(find.byType(TextField).at(1), 'Test#1234');
    await t.pump();

    // First submit via the CTA.
    await t.tap(find.byType(FilledButton));
    await t.pump();
    expect(h.repo.loginCalls, 1);
    expect(h.cubit.state.status, AuthStatus.loading);

    // CTA is disabled while loading AND keyboard Done is swallowed.
    expect(
      t.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNull,
    );
    await t.tap(find.byType(TextField).at(1));
    await t.pump();
    await t.testTextInput.receiveAction(TextInputAction.done);
    await t.pump();
    await t.tap(find.byType(FilledButton));
    await t.pump();
    expect(h.repo.loginCalls, 1);

    // Release the gate: the single login completes.
    h.repo.gate.complete(const Right('otp_required'));
    await t.pump();
    await t.pump();
    expect(h.cubit.state.status, AuthStatus.otpRequired);
    expect(h.repo.loginCalls, 1);
  });

  testWidgets('E2: Done during a passkey ceremony is swallowed', (t) async {
    final h = await pumpLogin(t);
    await t.enterText(find.byType(TextField).at(0), 'test@adawy.test');
    await t.enterText(find.byType(TextField).at(1), 'Test#1234');
    await t.pump();

    h.cubit.emit(h.cubit.state.copyWith(passkeyInFlight: true));
    await t.pump();

    await t.tap(find.byType(TextField).at(1));
    await t.pump();
    await t.testTextInput.receiveAction(TextInputAction.done);
    await t.pump();
    expect(h.repo.loginCalls, 0);
  });
}
