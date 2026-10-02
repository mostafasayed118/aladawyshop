import 'package:adawy_auth/adawy_auth.dart';
import 'package:adawy_core/adawy_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

/// TASK 34-S19: login surface ergonomics — password obscure toggle +
/// focus traversal (email --next--> password). Surface usage only:
/// the page/cubit come from the adawy_auth public API and nothing is
/// submitted, so no platform plugin is ever touched.
void main() {
  late AuthCubit cubit;

  setUp(() {
    final repo = AuthRepository(
      SecureStorageService(),
      const AuthConfig(
        demoEmail: 'demo@adawygroup.com',
        demoPassword: 'demo-pass',
        demoOtp: '123456',
      ),
    );
    cubit = AuthCubit(repo, SecureStorageService());
  });

  tearDown(() async {
    await cubit.close();
  });

  Future<void> pumpLogin(WidgetTester t, {required VoidCallback onOtp}) =>
      t.pumpWidget(
        MaterialApp(
          locale: const Locale('ar'),
          supportedLocales: const [Locale('ar'), Locale('en')],
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: BlocProvider.value(
            value: cubit,
            child: LoginPage(onOtpRequired: onOtp),
          ),
        ),
      );

  TextField passwordField(WidgetTester t) =>
      t.widget<TextField>(find.byType(TextField).at(1));

  testWidgets('TASK 34-S19: obscure toggle flips the password visibility', (
    t,
  ) async {
    await pumpLogin(t, onOtp: () {});
    await t.pumpAndSettle();

    // Starts masked with the "reveal" eye.
    expect(passwordField(t).obscureText, isTrue);
    expect(find.byIcon(Icons.visibility_rounded), findsOneWidget);

    await t.tap(find.byIcon(Icons.visibility_rounded));
    await t.pump();
    expect(passwordField(t).obscureText, isFalse);
    expect(find.byIcon(Icons.visibility_off_rounded), findsOneWidget);

    await t.tap(find.byIcon(Icons.visibility_off_rounded));
    await t.pump();
    expect(passwordField(t).obscureText, isTrue);
    expect(find.byIcon(Icons.visibility_rounded), findsOneWidget);
  });

  testWidgets(
    'TASK 34-S19: email --next--> moves focus to the password field',
    (t) async {
      await pumpLogin(t, onOtp: () {});
      await t.pumpAndSettle();

      // The nodes live on the EditableTexts the TextFields build internally —
      // Focus.of() from the field's own element sees no Focus ancestor.
      final emailNode = t
          .widget<EditableText>(find.byType(EditableText).at(0))
          .focusNode;
      final passNode = t
          .widget<EditableText>(find.byType(EditableText).at(1))
          .focusNode;

      await t.tap(find.byType(TextField).at(0));
      await t.pump();
      expect(FocusManager.instance.primaryFocus, emailNode);

      // The email field declares TextInputAction.next and the framework moves
      // focus itself (editable_text.dart: nextFocus) — no page code needed.
      await t.testTextInput.receiveAction(TextInputAction.next);
      await t.pump();
      expect(FocusManager.instance.primaryFocus, passNode);
    },
  );
}
