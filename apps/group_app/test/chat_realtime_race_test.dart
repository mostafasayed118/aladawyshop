import 'dart:async';

import 'package:adawy_auth/adawy_auth.dart' show AuthFailure, SignUpOutcome;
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
import 'package:group_app/features/chat/data/realtime/chat_realtime_service.dart';
import 'package:group_app/features/chat/data/realtime/chat_realtime_socket.dart';
import 'package:group_app/features/chat/presentation/cubit/chat_session_controller.dart';
import 'package:group_app/features/chat/presentation/pages/chat_page.dart';
import 'package:group_app/injection.dart';

/// PACK-GROUP-VERIFY regression: the realtime start paths in GroupChatPage
/// await the access token — a sign-out landing mid-fetch must never
/// resurrect a subscription on a stale JWT after the sign-out listener
/// already tore the service down.
const _identity = ChatIdentity(
  userId: 'cust-1',
  email: 'cust@adawy.com',
  displayName: 'Cust',
);

void main() {
  late _FakeSocket socket;

  setUp(() => sl.reset());

  Future<_GatedBoundary> pumpHarness(
    WidgetTester tester, {
    GroupRole? staffRole,
  }) async {
    final boundary = _GatedBoundary();
    socket = _FakeSocket();
    final db = ChatDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    sl
      ..registerSingleton(ChatAuthCubit(_StubGateway(_identity)))
      ..registerSingleton(StaffDirectoryCubit(_StaffRepo(staffRole)))
      ..registerSingleton(ChatCache(db))
      ..registerSingleton(
        ChatRealtimeService(socket: socket, cache: ChatCache(db)),
      )
      ..registerSingleton<ChatAuthBoundary>(boundary)
      ..registerSingleton(
        // G4-HARDEN: the page no longer drives the service directly — the
        // lifecycle intent owner joins the harness.
        ChatSessionController(
          service: sl<ChatRealtimeService>(),
          boundary: boundary,
          auth: sl<ChatAuthCubit>(),
          staffDirectory: sl<StaffDirectoryCubit>(),
        ),
      );
    final router = GoRouter(
      initialLocation: '/chat',
      routes: [
        GoRoute(
          path: '/chat',
          builder: (_, _) => const GroupChatPage(),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      MaterialApp.router(
        locale: const Locale('ar'),
        supportedLocales: const [Locale('ar'), Locale('en')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        routerConfig: router,
      ),
    );
    // Frame 1: build + postFrame bootstrap; frame 2: bootstrap resolves →
    // signedIn → the realtime start parks on the boundary's token gate.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    return boundary;
  }

  testWidgets('sign-out mid-token-fetch never resurrects the customer feed', (
    tester,
  ) async {
    final boundary = await pumpHarness(tester);

    await sl<ChatAuthCubit>().signOut();
    await tester.pump(const Duration(milliseconds: 200)); // sheet + stop()

    boundary.gate.complete('stale-jwt');
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pump(const Duration(milliseconds: 50));

    expect(
      socket.subscribedTopics,
      isEmpty,
      reason: 'no subscription may exist after the sign-out teardown',
    );
    expect(
      socket.authTokens,
      isNot(contains('stale-jwt')),
      reason: 'the stale JWT never reaches the socket',
    );
    expect(socket.authTokens.last, isNull); // stop() unauthed the socket
  });

  testWidgets('sign-out mid-token-fetch never resurrects the staff feed', (
    tester,
  ) async {
    final boundary = await pumpHarness(tester, staffRole: GroupRole.admin);
    // Staff readiness resolved synchronously (fake repo) — both starts are
    // parked on the same token gate.
    await sl<ChatAuthCubit>().signOut();
    await tester.pump(const Duration(milliseconds: 200));

    boundary.gate.complete('stale-jwt');
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pump(const Duration(milliseconds: 50));

    expect(
      socket.subscribedTopics.where((t) => t.contains('staff')),
      isEmpty,
    );
    expect(socket.subscribedTopics, isEmpty);
    expect(socket.authTokens, isNot(contains('stale-jwt')));
  });

  testWidgets('POSITIVE CONTROL: signed-in + token → both feeds subscribe', (
    tester,
  ) async {
    final boundary = await pumpHarness(tester, staffRole: GroupRole.admin);
    boundary.gate.complete('fresh-jwt');
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pump(const Duration(milliseconds: 50));
    expect(socket.subscribedTopics, contains('conversations:cust-1'));
    expect(socket.subscribedTopics, contains('conversations:staff'));
  });
}

class _StubGateway implements ChatAuthGateway {
  final ChatIdentity identity;
  _StubGateway(this.identity);

  @override
  Future<Either<AuthFailure, ChatIdentity?>> login({
    required String email,
    required String password,
  }) => throw UnimplementedError();

  @override
  Future<Either<AuthFailure, SignUpOutcome>> signUp({
    required String email,
    required String password,
    required String displayName,
  }) => throw UnimplementedError();

  @override
  Future<ChatIdentity?> restore() async => identity;

  @override
  Future<void> signOut() async {}

  @override
  Future<String?> accessToken() async => 'jwt-cust';
}

class _GatedBoundary implements ChatAuthBoundary {
  final Completer<String> gate = Completer<String>();

  @override
  Future<ChatIdentity?> restore() async => null;

  @override
  Future<void> signOut() async {}

  @override
  Future<String?> accessToken() => gate.future;

  @override
  Future<ChatIdentity?> identity() async => null;
}

class _StaffRepo implements StaffDirectoryRepository {
  final GroupRole? role;
  _StaffRepo(this.role);

  @override
  Future<GroupRole?> roleForGroup() async => role;

  @override
  Future<bool> isStaff() async =>
      role == GroupRole.admin || role == GroupRole.manager;
}

class _FakeSubscription implements ChatRealtimeSubscription {
  @override
  Future<void> cancel() async {}
}

class _FakeSocket implements ChatRealtimeSocket {
  final List<String?> authTokens = [];
  final List<String> subscribedTopics = [];

  @override
  Future<void> setAuth(String? token) async => authTokens.add(token);

  @override
  ChatRealtimeSubscription subscribeMessages({
    required String conversationId,
    required void Function(Map<String, dynamic> newRow) onChange,
  }) {
    subscribedTopics.add('messages:$conversationId');
    return _FakeSubscription();
  }

  @override
  ChatRealtimeSubscription subscribeCustomerConversations({
    required String customerId,
    required void Function(Map<String, dynamic> newRow) onChange,
  }) {
    subscribedTopics.add('conversations:$customerId');
    return _FakeSubscription();
  }

  @override
  ChatRealtimeSubscription subscribeStaffConversations({
    required void Function(Map<String, dynamic> newRow) onChange,
  }) {
    subscribedTopics.add('conversations:staff');
    return _FakeSubscription();
  }

  @override
  Future<void> close() async {}
}
