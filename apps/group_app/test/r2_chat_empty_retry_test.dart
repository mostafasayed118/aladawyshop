import 'package:adawy_auth/adawy_auth.dart';
import 'package:adawy_l10n/adawy_l10n.dart';
import 'package:adawy_l10n/app_strings_group.dart';
import 'package:adawy_ui/adawy_ui.dart';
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
import 'package:group_app/features/chat/presentation/cubit/chat_session_controller.dart';
import 'package:group_app/features/chat/presentation/pages/chat_page.dart';
import 'package:group_app/features/chat/presentation/widgets/conversation_tile.dart';
import 'package:group_app/injection.dart';

/// R2 wiring gates (UI-KIT-R1 adoption) for the chat page's inbox section:
/// the cache-read failure surface carries the shared AdawyErrorRetryRow
/// with the cubit's diagnostic code (retry re-enters the honest load()),
/// and the empty inbox carries the shared AdawyEmptyState whose CTA routes
/// the home tab.
void main() {
  late ChatDatabase db;
  late ChatCache cache;
  final str = AppStrings('ar');

  const identity = ChatIdentity(
    userId: 'u-1',
    email: 'customer@test.dev',
    displayName: 'Mustafa',
  );

  ConversationEntity conversation({String id = 'c1'}) => ConversationEntity(
    id: id,
    companyId: 'group',
    customerId: 'cust-1',
    status: 'queued',
    mode: 'ai',
    createdAt: 1000,
    updatedAt: 1000,
  );

  setUp(() async {
    await sl.reset();
    db = ChatDatabase(NativeDatabase.memory());
    cache = ChatCache(db);
    sl.registerSingleton<ChatDatabase>(db);
    sl.registerSingleton<ChatCache>(cache);
    final auth = ChatAuthCubit(_FakeGateway(restoreResult: identity));
    await auth.bootstrap(); // signed-in BEFORE the page subscribes
    sl.registerSingleton<ChatAuthCubit>(auth);
    sl.registerSingleton<StaffDirectoryCubit>(
      StaffDirectoryCubit(_FakeStaffRepo()),
    );
    // Token-less boundary: startForCustomer returns before the realtime
    // service ever starts (chat is exercised through the cache only).
    sl.registerSingleton<ChatSessionController>(
      ChatSessionController(
        service: ChatRealtimeService(socket: _NoopSocket(), cache: cache),
        boundary: _NullTokenBoundary(),
        auth: sl<ChatAuthCubit>(),
        staffDirectory: sl<StaffDirectoryCubit>(),
      ),
    );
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

  testWidgets(
    'inbox failure renders ErrorRetryRow with the diagnostic code; '
    'retry re-enters load()',
    (t) async {
      final flaky = _FlakyChatCache(db);
      await flaky.upsertConversation(conversation());
      sl.unregister<ChatCache>();
      sl.registerSingleton<ChatCache>(flaky);

      await t.pumpWidget(wrap(const GroupChatPage()));
      await t.pump(const Duration(milliseconds: 100));
      await t.pump(const Duration(milliseconds: 100));
      await t.pump(const Duration(milliseconds: 100));

      final row = t.widget<AdawyErrorRetryRow>(
        find.byType(AdawyErrorRetryRow),
      );
      expect(row.message, str.groupLoadError);
      expect(row.actionLabel, str.commonRetry);
      expect(row.diagnosticCode, 'chat.inbox_load_failed');
      // Debug builds render the code for field reports.
      expect(find.text('[chat.inbox_load_failed]'), findsOneWidget);

      await t.tap(find.text(str.commonRetry));
      await t.pump(const Duration(milliseconds: 100));
      await t.pump(const Duration(milliseconds: 200));

      expect(flaky.conversationCalls, 2);
      expect(find.byType(AdawyErrorRetryRow), findsNothing);
      expect(find.byType(ConversationTile), findsOneWidget);
    },
  );

  testWidgets('empty inbox renders EmptyState; CTA routes the home tab', (
    t,
  ) async {
    await t.pumpWidget(wrap(const GroupChatPage()));
    await t.pump(const Duration(milliseconds: 100));
    await t.pump(const Duration(milliseconds: 100));
    await t.pump(const Duration(milliseconds: 100));

    expect(find.byType(AdawyEmptyState), findsOneWidget);
    expect(find.text(str.groupChatInboxEmpty), findsOneWidget);
    expect(find.text(str.commonEmptyCta), findsOneWidget);

    await t.tap(find.text(str.commonEmptyCta));
    await t.pump(const Duration(milliseconds: 100));
    await t.pump(const Duration(milliseconds: 100));

    expect(find.text('HOME-PROBE'), findsOneWidget);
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

/// The session controller only needs a NULL token to stay dormant.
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

/// Minimal socket double — the realtime service is constructed but never
/// started (the token-less boundary stops startForCustomer first).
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

/// Throws on the FIRST conversations() read, then delegates — the harness
/// behind "retry re-enters load()".
class _FlakyChatCache extends ChatCache {
  _FlakyChatCache(super.db);

  int conversationCalls = 0;

  @override
  Future<List<ChatConversation>> conversations() async {
    conversationCalls++;
    if (conversationCalls == 1) throw Exception('cache sealed');
    return super.conversations();
  }
}
