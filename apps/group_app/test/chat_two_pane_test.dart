import 'package:adawy_auth/adawy_auth.dart';
import 'package:adawy_l10n/adawy_l10n.dart';
import 'package:dartz/dartz.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:group_app/features/auth/data/chat_auth_boundary.dart';
import 'package:group_app/features/auth/data/chat_auth_gateway.dart';
import 'package:group_app/features/auth/data/staff_directory_repository.dart';
import 'package:group_app/features/auth/presentation/cubit/chat_auth_cubit.dart';
import 'package:group_app/features/auth/presentation/cubit/staff_directory_cubit.dart';
import 'package:group_app/features/chat/data/chat_cache.dart';
import 'package:group_app/features/chat/data/chat_database.dart';
import 'package:group_app/features/chat/data/chat_models.dart';
import 'package:group_app/features/chat/data/realtime/chat_realtime_service.dart';
import 'package:group_app/features/chat/data/realtime/chat_realtime_socket.dart';
import 'package:group_app/features/chat/domain/chat_send_gateway.dart';
import 'package:group_app/features/chat/presentation/cubit/chat_session_controller.dart';
import 'package:group_app/features/chat/presentation/pages/chat_page.dart';
import 'package:group_app/features/chat/presentation/widgets/chat_thread_view.dart';
import 'package:group_app/features/chat/presentation/widgets/conversation_tile.dart';
import 'package:group_app/injection.dart';

import 'fakes/mock_chat_send_gateway.dart';

/// RESPONSIVE (2026-11-06) gate for the chat tab's two-pane layout:
/// mobile keeps the historical push-a-route flow; tablet/desktop shows the
/// inbox list + the thread side by side and a tap SELECTS instead of
/// pushing. Signed-in harness mirrors r2_chat_empty_retry_test.dart.
void main() {
  late ChatDatabase db;
  late ChatCache cache;
  final str = AppStrings('ar');

  const identity = ChatIdentity(
    userId: 'u-1',
    email: 'customer@test.dev',
    displayName: 'Mustafa',
  );

  ConversationEntity conversation({required String id, int createdAt = 1000}) =>
      ConversationEntity(
        id: id,
        companyId: 'group',
        customerId: 'cust-1',
        status: 'queued',
        mode: 'ai',
        createdAt: createdAt,
        updatedAt: createdAt,
      );

  setUp(() async {
    await sl.reset();
    db = ChatDatabase(NativeDatabase.memory());
    cache = ChatCache(db);
    sl.registerSingleton<ChatDatabase>(db);
    sl.registerSingleton<ChatCache>(cache);
    final auth = ChatAuthCubit(_FakeGateway(restoreResult: identity));
    await auth.bootstrap();
    sl.registerSingleton<ChatAuthCubit>(auth);
    sl.registerSingleton<StaffDirectoryCubit>(
      StaffDirectoryCubit(_FakeStaffRepo()),
    );
    sl.registerSingleton<ChatSessionController>(
      ChatSessionController(
        service: ChatRealtimeService(socket: _NoopSocket(), cache: cache),
        boundary: _NullTokenBoundary(),
        auth: sl<ChatAuthCubit>(),
        staffDirectory: sl<StaffDirectoryCubit>(),
      ),
    );
    sl.registerLazySingleton<ChatSendGateway>(() => MockChatSendGateway());
  });

  tearDown(() async {
    await sl.reset();
    await db.close();
  });

  Widget wrap(Widget child) => MaterialApp.router(
    routerConfig: GoRouter(
      initialLocation: '/chat',
      routes: [
        GoRoute(path: '/chat', builder: (_, _) => child),
        GoRoute(
          path: '/chat/thread/:id',
          builder: (_, state) => Scaffold(
            body: Text('THREAD-ROUTE-${state.pathParameters['id']}'),
          ),
        ),
        GoRoute(
          path: '/home',
          builder: (_, _) => const Scaffold(body: Text('HOME-PROBE')),
        ),
      ],
    ),
    locale: const Locale('ar'),
    supportedLocales: const [Locale('ar'), Locale('en')],
    localizationsDelegates: const [
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
  );

  Future<void> pumpAt(WidgetTester t, Size size) async {
    t.view.physicalSize = size;
    t.view.devicePixelRatio = 1.0;
    addTearDown(t.view.reset);
    await t.pumpWidget(wrap(const GroupChatPage()));
    await t.pump(const Duration(milliseconds: 100));
    await t.pump(const Duration(milliseconds: 100));
    await t.pump(const Duration(milliseconds: 100));
  }

  testWidgets('tablet 810: two panes  pick prompt, then tap selects in place', (
    t,
  ) async {
    await cache.upsertConversation(conversation(id: 'c1'));
    await cache.upsertConversation(conversation(id: 'c2', createdAt: 2000));
    await pumpAt(t, const Size(810, 1080));

    // Both panes exist: list rows on the left, pick prompt on the right.
    expect(find.byType(ConversationTile), findsNWidgets(2));
    expect(find.text(str.groupChatPickConversation), findsOneWidget);
    expect(find.byType(ChatThreadView), findsNothing);

    await t.tap(find.byType(ConversationTile).first);
    await t.pump(const Duration(milliseconds: 100));
    await t.pump(const Duration(milliseconds: 200));

    // The thread opened AS A PANE: no pushed route, list still visible.
    expect(find.byType(ChatThreadView), findsOneWidget);
    expect(find.text(str.groupChatPickConversation), findsNothing);
    expect(find.byType(ConversationTile), findsNWidgets(2));
    expect(find.textContaining('THREAD-ROUTE-'), findsNothing);
  });

  testWidgets('mobile 390: a tap still PUSHES the thread route', (t) async {
    await cache.upsertConversation(conversation(id: 'c1'));
    await pumpAt(t, const Size(390, 844));

    // Single column: no pane prompt, no inline thread.
    expect(find.text(str.groupChatPickConversation), findsNothing);
    expect(find.byType(ChatThreadView), findsNothing);

    await t.tap(find.byType(ConversationTile).first);
    await t.pump(const Duration(milliseconds: 100));
    await t.pump(const Duration(milliseconds: 300));

    expect(find.text('THREAD-ROUTE-c1'), findsOneWidget);
  });
}

class _FakeGateway implements ChatAuthGateway {
  final ChatIdentity? restoreResult;

  _FakeGateway({this.restoreResult});

  @override
  Future<Either<AuthFailure, ChatIdentity?>> login({
    required String email,
    required String password,
  }) async => const Right(null);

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
  Future<String?> accessToken() async => 'fake-jwt';
}

class _NullTokenBoundary implements ChatAuthBoundary {
  @override
  Future<ChatIdentity?> restore() async => null;

  @override
  Future<void> signOut() async {}

  @override
  Future<String?> accessToken() async => null;

  @override
  Future<ChatIdentity?> identity() async => null;
}

class _FakeStaffRepo implements StaffDirectoryRepository {
  @override
  Future<bool> isStaff() async => false;

  @override
  Future<GroupRole?> roleForGroup() async => null;
}

class _NoopSocket implements ChatRealtimeSocket {
  @override
  Future<void> setAuth(String? token) async {}

  @override
  ChatRealtimeSubscription subscribeMessages({
    required String conversationId,
    required void Function(Map<String, dynamic> newRow) onChange,
  }) => _NoopSub();

  @override
  ChatRealtimeSubscription subscribeCustomerConversations({
    required String customerId,
    required void Function(Map<String, dynamic> newRow) onChange,
  }) => _NoopSub();

  @override
  ChatRealtimeSubscription subscribeStaffConversations({
    required void Function(Map<String, dynamic> newRow) onChange,
  }) => _NoopSub();

  @override
  Future<void> close() async {}
}

class _NoopSub implements ChatRealtimeSubscription {
  @override
  Future<void> cancel() async {}
}
