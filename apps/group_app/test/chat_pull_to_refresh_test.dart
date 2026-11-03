import 'package:adawy_auth/adawy_auth.dart';
import 'package:adawy_ui/adawy_ui.dart';
import 'package:dartz/dartz.dart';
import 'package:drift/native.dart';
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
import 'package:group_app/features/chat/data/chat_models.dart';
import 'package:group_app/features/chat/presentation/widgets/conversation_tile.dart';
import 'package:group_app/injection.dart';
import 'package:group_app/features/notifications/data/notifications_cache.dart';

import 'fakes/fake_unread_chat_cache.dart';
import 'test_supabase_config.dart';

/// R1 pull-to-refresh on the remote-backed chat lists (inbox + staff queue
///  both read ChatInboxState): a pull goes through the honest
/// [ChatInboxCubit.refresh] path, so rows written to the cache AFTER the
/// initial load (the realtime service's write path) surface without
/// leaving the tab. Bundled/static screens skip the affordance (shop
/// skip-rule)  covered implicitly by their suites (no RefreshIndicator).
///
/// Harness mirrors auth_flow_ui_test: real GetIt graph + fakes, secure
/// storage channel mocked (the real channel never completes under
/// FakeAsync), the DI chat DB overridden with an in-memory Drift instance.
class _FakeGateway implements ChatAuthGateway {
  final ChatIdentity? restoreResult;

  _FakeGateway({required this.restoreResult});

  @override
  Future<Either<AuthFailure, ChatIdentity?>> login({
    required String email,
    required String password,
  }) async => const Left(AuthFailure('auth.invalid_credentials'));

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

ConversationEntity _conversation({required String id}) => ConversationEntity(
  id: id,
  companyId: 'group',
  customerId: 'cust-1',
  status: 'queued',
  mode: 'ai',
  createdAt: id == 'c1' ? 1000 : 2000,
  updatedAt: id == 'c1' ? 1000 : 2000,
);

const _identity = ChatIdentity(
  userId: 'u-1',
  email: 'customer@test.dev',
  displayName: 'Mustafa',
);

void main() {
  late ChatDatabase db;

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
    // The file DB (restart-survival) is the production registration; this
    // suite needs an isolated in-memory cache  override BEFORE anything
    // resolves ChatDatabase.
    sl.unregister<ChatDatabase>();
    db = ChatDatabase(NativeDatabase.memory());
    sl.registerSingleton<ChatDatabase>(db);
    sl
      ..unregister<ChatAuthCubit>()
      ..registerSingleton<ChatAuthCubit>(
        ChatAuthCubit(_FakeGateway(restoreResult: _identity)),
      )
      ..unregister<StaffDirectoryCubit>()
      ..registerSingleton<StaffDirectoryCubit>(
        StaffDirectoryCubit(_FakeStaffRepo()),
      );
  });

  tearDownAll(() => db.close());

  testWidgets(
    'pull-to-refresh re-reads the inbox  a row cached after load surfaces',
    (tester) async {
      tester.view.physicalSize = const Size(1170, 2532);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.reset);

      await sl<ChatCache>().upsertConversation(_conversation(id: 'c1'));

      await tester.pumpWidget(const GroupApp());
      await tester.pump(const Duration(milliseconds: 1800));
      // AR is the default  flip to EN so finders use EN strings.
      await tester.tap(find.text('EN'));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 100));

      await tester.tap(
        find.descendant(
          of: find.byType(AdawyBottomNav),
          matching: find.byIcon(Icons.chat_bubble_outline_rounded),
        ),
      );
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(milliseconds: 200));

      // Signed-in view with the initial load: c1 only. UX3b: the tile no
      // longer renders the raw UUID  row identity is read widget-level.
      expect(find.text('Mustafa'), findsOneWidget);
      final tileIds = tester
          .widgetList<ConversationTile>(find.byType(ConversationTile))
          .map((t) => t.conversation.id);
      expect(tileIds, contains('c1'));
      expect(tileIds, isNot(contains('c2')));

      // A row lands in the cache AFTER the load (the realtime service's
      // write path)  invisible until a refresh.
      await sl<ChatCache>().upsertConversation(_conversation(id: 'c2'));

      // Pull down on the signed-in list → RefreshIndicator → refresh().
      await tester.drag(find.byType(ListView).first, const Offset(0, 300));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pump(const Duration(milliseconds: 600));

      expect(
        tester
            .widgetList<ConversationTile>(find.byType(ConversationTile))
            .map((t) => t.conversation.id),
        contains('c2'),
      );
    },
  );
}
