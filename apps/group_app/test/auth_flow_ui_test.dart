import 'package:adawy_auth/adawy_auth.dart';
import 'package:adawy_ui/adawy_ui.dart';
import 'package:dartz/dartz.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:group_app/app.dart';
import 'package:group_app/features/auth/data/chat_auth_boundary.dart';
import 'package:group_app/features/auth/data/chat_auth_gateway.dart';
import 'package:group_app/features/auth/data/staff_directory_repository.dart';
import 'package:group_app/features/auth/presentation/cubit/chat_auth_cubit.dart';
import 'package:group_app/features/auth/presentation/cubit/staff_directory_cubit.dart';
import 'package:group_app/features/chat/data/chat_cache.dart';
import 'package:group_app/features/chat/data/chat_database.dart';
import 'package:group_app/injection.dart';
import 'package:group_app/features/notifications/data/notifications_cache.dart';

import 'fakes/fake_unread_chat_cache.dart';
import 'test_supabase_config.dart';

/// G4a scope 3 UI gate: the chat tab's account flow end-to-end with fakes in
/// the real GetIt graph (smoke-test style, no network).
///
/// Channel-mock lesson (see group_smoke_test): in a widget test the real
/// flutter_secure_storage channel never completes under FakeAsync  mock it
/// or bootstrap() hangs forever.
class _FakeGateway implements ChatAuthGateway {
  final ChatIdentity? restoreResult;
  final Either<AuthFailure, ChatIdentity?> loginResult;

  _FakeGateway({this.restoreResult, required this.loginResult});

  @override
  Future<Either<AuthFailure, ChatIdentity?>> login({
    required String email,
    required String password,
  }) async => loginResult;

  @override
  Future<Either<AuthFailure, SignUpOutcome>> signUp({
    required String email,
    required String password,
    required String displayName,
  }) async =>
      const Right(SignUpOutcome(needsEmailConfirmation: false, signedIn: true));

  @override
  Future<ChatIdentity?> restore() async => restoreResult;

  @override
  Future<void> signOut() async {}

  @override
  Future<String?> accessToken() async => null;
}

class _FakeStaffRepo implements StaffDirectoryRepository {
  @override
  Future<bool> isStaff() async => false;

  @override
  Future<GroupRole?> roleForGroup() async => null;
}

const _identity = ChatIdentity(
  userId: 'u-1',
  email: 'customer@test.dev',
  displayName: 'Mustafa',
);

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.it_nomads.com/flutter_secure_storage'),
          (call) async => null,
        );
    await initDI(supabaseOverride: testSupabase);
    if (sl.isRegistered<ChatCache>()) sl.unregister<ChatCache>();
    sl.registerLazySingleton<ChatCache>(
      () => FakeUnreadChatCache(sl<ChatDatabase>()),
    );
    if (sl.isRegistered<NotificationsCache>()) {
      sl.unregister<NotificationsCache>();
    }
    sl.registerLazySingleton<NotificationsCache>(
      () => FakeUnreadNotificationsCache(sl<ChatDatabase>()),
    );
  });

  void installFakes({
    ChatIdentity? restoreResult,
    Either<AuthFailure, ChatIdentity?> loginResult = const Right(_identity),
  }) {
    sl.unregister<ChatAuthCubit>();
    sl.unregister<StaffDirectoryCubit>();
    sl.registerSingleton<ChatAuthCubit>(
      ChatAuthCubit(
        _FakeGateway(restoreResult: restoreResult, loginResult: loginResult),
      ),
    );
    sl.registerSingleton<StaffDirectoryCubit>(
      StaffDirectoryCubit(_FakeStaffRepo()),
    );
  }

  // AdawyBottomNav renders the label only on the ACTIVE capsule  tap by
  // the destination's icon, scoped to the bar.
  Finder chatTab() => find.descendant(
    of: find.byType(AdawyBottomNav),
    matching: find.byIcon(Icons.chat_bubble_outline_rounded),
  );

  testWidgets('chat tab signed-out: sheet → login page → signed-in view', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    installFakes(restoreResult: null);

    await tester.pumpWidget(const GroupApp());
    await tester.pump(const Duration(milliseconds: 1800));
    // AR is the default  flip to EN so finders use EN strings.
    await tester.tap(find.text('EN'));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 100));

    // Open the chat tab → sheet (shell tap handler).
    await tester.tap(chatTab());
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.byType(BottomSheet), findsOneWidget);

    // Sheet's login CTA → pops the sheet, pushes the login page.
    final sheetCta = find.descendant(
      of: find.byType(BottomSheet),
      matching: find.text('Sign in'),
    );
    expect(sheetCta, findsOneWidget);
    await tester.tap(sheetCta);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(BottomSheet), findsNothing);
    // Login page form is on screen (email + password fields).
    expect(find.byType(TextField), findsNWidgets(2));

    // Fill + submit (pump before tap  stale-closure lesson).
    await tester.enterText(find.byType(TextField).first, 'customer@test.dev');
    await tester.enterText(find.byType(TextField).last, 'secret123');
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));

    // Login page pops on success; the chat tab shows the signed-in view.
    expect(find.text('Mustafa'), findsOneWidget);
    expect(find.text('customer@test.dev'), findsOneWidget);
  });

  testWidgets('login failure renders the localized authError text (G-4: no '
      'raw failure text in the UI)', (tester) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    installFakes(
      restoreResult: null,
      loginResult: const Left(
        AuthFailure(
          'auth.invalid_credentials',
          code: AuthErrorCode.invalidCredentials,
        ),
      ),
    );

    await tester.pumpWidget(const GroupApp());
    await tester.pump(const Duration(milliseconds: 1800));
    await tester.tap(find.text('EN'));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 100));

    await tester.tap(chatTab());
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 200));
    final sheetCta = find.descendant(
      of: find.byType(BottomSheet),
      matching: find.text('Sign in'),
    );
    expect(sheetCta, findsOneWidget);
    await tester.tap(sheetCta);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));

    await tester.enterText(find.byType(TextField).first, 'customer@test.dev');
    await tester.enterText(find.byType(TextField).last, 'wrong');
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));

    // The S-7 code renders localized  the gateway's diagnostic token and
    // any raw failure text never reach the screen.
    expect(find.text('Wrong email or password  try again'), findsOneWidget);
    expect(find.text('auth.invalid_credentials'), findsNothing);
  });

  testWidgets('sign-out from the chat page re-opens the auth sheet', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    installFakes(restoreResult: _identity);

    await tester.pumpWidget(const GroupApp());
    await tester.pump(const Duration(milliseconds: 1800));
    await tester.tap(find.text('EN'));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 100));

    // Restore landed signed-in before the first chat visit.
    await tester.tap(chatTab());
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 200));

    // Signed-in view (no sheet  the tap handler sees signedIn).
    expect(find.byType(BottomSheet), findsNothing);
    expect(find.text('Mustafa'), findsOneWidget);

    await tester.tap(find.text('Sign out'));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.byType(BottomSheet), findsOneWidget);
  });
}
