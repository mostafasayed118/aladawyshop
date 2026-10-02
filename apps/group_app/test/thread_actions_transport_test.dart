import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:group_app/features/auth/data/chat_auth_boundary.dart';
import 'package:group_app/features/auth/data/staff_directory_repository.dart';
import 'package:group_app/features/chat/data/chat_cache.dart';
import 'package:group_app/features/chat/data/chat_database.dart';
import 'package:group_app/features/chat/data/chat_models.dart';
import 'package:group_app/features/chat/data/thread_actions_transport.dart';
import 'package:group_app/features/chat/presentation/cubit/chat_inbox_cubit.dart';
import 'package:group_app/features/chat/presentation/cubit/thread_actions_cubit.dart';
import 'package:group_app/features/chat/presentation/widgets/staff_queue_view.dart';
import 'package:group_app/injection.dart';

import 'fakes/mock_thread_actions_gateway.dart';

/// Fake HTTP adapter (zero live calls): scripts one response (or a throw)
/// and records every request — options + decoded JSON body — so the tests
/// can assert the wire contract, not just the verdict.
class _ScriptedAdapter implements HttpClientAdapter {
  _ScriptedAdapter(this._respond);

  final Future<ResponseBody> Function(RequestOptions options) _respond;
  final List<RequestOptions> requests = [];
  final List<Map<String, dynamic>?> bodies = [];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    final raw = await requestStream?.fold<List<int>>(
      <int>[],
      (acc, chunk) => acc..addAll(chunk),
    );
    bodies.add(
      (raw == null || raw.isEmpty)
          ? null
          : jsonDecode(utf8.decode(raw)) as Map<String, dynamic>,
    );
    return _respond(options);
  }

  @override
  void close({bool force = false}) {}
}

/// Signed-in staff fixture — the uid the assign body carries comes from
/// [ChatIdentity], decoded offline like the real boundary does. A null
/// [uid] models claims without a sub (identity null); an empty [uid]
/// models an identity with no user id.
class _FakeBoundary implements ChatAuthBoundary {
  _FakeBoundary({this.token = 'test-jwt', this.uid = 'staff-1'});

  final String? token;
  final String? uid;

  @override
  Future<String?> accessToken() async => token;

  @override
  Future<ChatIdentity?> identity() async {
    final uid = this.uid;
    if (uid == null) return null;
    return ChatIdentity(
      userId: uid,
      email: 'staff@adawygroup.com',
      displayName: 'Staff',
    );
  }

  @override
  Future<ChatIdentity?> restore() async => null;

  @override
  Future<void> signOut() async {}
}

ResponseBody _json(Object body, int status) => ResponseBody.fromString(
  jsonEncode(body),
  status,
  headers: {
    Headers.contentTypeHeader: [Headers.jsonContentType],
  },
);

Dio _dioWith(_ScriptedAdapter adapter) =>
    Dio(BaseOptions(baseUrl: 'https://proj.supabase.co'))
      ..httpClientAdapter = adapter;

SupabaseThreadActionsGateway _gateway(
  _ScriptedAdapter adapter, {
  String? token = 'test-jwt',
  String? uid = 'staff-1',
}) => SupabaseThreadActionsGateway(
  dio: _dioWith(adapter),
  anonKey: 'anon-test-key',
  authBoundary: _FakeBoundary(token: token, uid: uid),
);

ConversationEntity _conversation({String id = 'c1'}) => ConversationEntity(
  id: id,
  companyId: 'group',
  customerId: 'cust-1',
  status: 'queued',
  mode: 'ai',
  createdAt: 1000,
  updatedAt: 1000,
);

const _assignLabel = 'Assign to me';
const _doneMessage = 'Done — queue refreshed';
const _errorMessage = 'Action failed — try again';

Future<ChatInboxCubit> _pumpQueueView(
  WidgetTester tester,
  ChatCache cache, {
  ThreadActionsGateway? gateway,
}) async {
  final inbox = ChatInboxCubit(cache);
  // TALL viewport lesson (list tests): default test surface is too short —
  // pump with 1200px height so the tile + action row is built and hittable.
  await tester.binding.setSurfaceSize(const Size(800, 1200));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    MaterialApp(
      locale: const Locale('en'),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: BlocProvider<ChatInboxCubit>.value(
        value: inbox,
        child: Scaffold(
          body: BlocBuilder<ChatInboxCubit, ChatInboxState>(
            builder: (context, state) => StaffQueueView(
              conversations: state.conversations,
              userId: 'staff-1',
              role: GroupRole.manager,
              gateway: gateway,
            ),
          ),
        ),
      ),
    ),
  );
  await inbox.load();
  await tester.pump();
  return inbox;
}

void main() {
  late ChatDatabase db;
  late ChatCache cache;

  setUp(() {
    db = ChatDatabase(NativeDatabase.memory());
    cache = ChatCache(db);
  });

  tearDown(() => db.close());

  test(
    'assign: 200 → sent; wire contract held (own uid from the boundary)',
    () async {
      final adapter = _ScriptedAdapter((_) async => _json({}, 200));

      final verdict = await _gateway(adapter).assignToMe('c1');

      expect(verdict, isA<ThreadActionsSent>());
      final req = adapter.requests.single;
      expect(req.method, 'PATCH');
      expect(
        req.uri.toString(),
        'https://proj.supabase.co/rest/v1/conversations?id=eq.c1',
      );
      expect(req.headers['apikey'], 'anon-test-key');
      expect(req.headers['Authorization'], 'Bearer test-jwt');
      final body = adapter.bodies.single!;
      expect(body['assigned_to'], 'staff-1');
      expect(body, hasLength(1)); // assigned_to ONLY — no stray fields
    },
  );

  test('close: 200 → sent; wire contract held (status only)', () async {
    final adapter = _ScriptedAdapter((_) async => _json({}, 200));

    final verdict = await _gateway(adapter).closeThread('c2');

    expect(verdict, isA<ThreadActionsSent>());
    final req = adapter.requests.single;
    expect(req.method, 'PATCH');
    expect(
      req.uri.toString(),
      'https://proj.supabase.co/rest/v1/conversations?id=eq.c2',
    );
    expect(req.headers['apikey'], 'anon-test-key');
    expect(req.headers['Authorization'], 'Bearer test-jwt');
    final body = adapter.bodies.single!;
    expect(body['status'], 'closed');
    expect(body, hasLength(1)); // status ONLY — no assigned_to
  });

  test('403 (non-staff — conversations_staff_update) → failed', () async {
    final adapter = _ScriptedAdapter(
      (_) async => _json({
        'code': '42501',
        'message': 'new row violates row-level security policy',
      }, 403),
    );
    expect(
      await _gateway(adapter).assignToMe('c1'),
      isA<ThreadActionsFailed>(),
    );
  });

  test('422 → failed', () async {
    final adapter = _ScriptedAdapter(
      (_) async => _json({
        'code': '23514',
        'message': 'new row for relation violates check constraint',
      }, 422),
    );
    expect(
      await _gateway(adapter).closeThread('c1'),
      isA<ThreadActionsFailed>(),
    );
  });

  test('5xx server error → failed', () async {
    final adapter = _ScriptedAdapter(
      (_) async => _json({'message': 'boom'}, 500),
    );
    expect(
      await _gateway(adapter).assignToMe('c1'),
      isA<ThreadActionsFailed>(),
    );
  });

  test('transport throw (connection error) → failed', () async {
    final adapter = _ScriptedAdapter((options) async {
      throw DioException(
        requestOptions: options,
        type: DioExceptionType.connectionError,
        error: const SocketException('offline'),
      );
    });
    expect(
      await _gateway(adapter).closeThread('c1'),
      isA<ThreadActionsFailed>(),
    );
    expect(adapter.requests, hasLength(1)); // attempted, then collapsed
  });

  test(
    'signed out (no token) → failed with ZERO HTTP traffic (both verbs)',
    () async {
      final adapter = _ScriptedAdapter((_) async => _json({}, 200));
      final gateway = _gateway(adapter, token: null);
      expect(await gateway.assignToMe('c1'), isA<ThreadActionsFailed>());
      expect(await gateway.closeThread('c2'), isA<ThreadActionsFailed>());
      expect(adapter.requests, isEmpty);
    },
  );

  test('assign with token but NO identity → failed with ZERO HTTP', () async {
    final adapter = _ScriptedAdapter((_) async => _json({}, 200));
    final gateway = _gateway(adapter, uid: null);
    // The uid comes from the token claims — no identity can never address
    // `assigned_to`, so the request must not leave.
    expect(await gateway.assignToMe('c1'), isA<ThreadActionsFailed>());
    expect(adapter.requests, isEmpty);
  });

  test('assign with EMPTY uid identity → failed with ZERO HTTP', () async {
    final adapter = _ScriptedAdapter((_) async => _json({}, 200));
    final gateway = _gateway(adapter, uid: '');
    // `assigned_to: ''` would corrupt the row — never send it.
    expect(await gateway.assignToMe('c1'), isA<ThreadActionsFailed>());
    expect(adapter.requests, isEmpty);
  });

  test(
    'Mock path untouched: MockThreadActionsGateway still scripts verdicts',
    () async {
      final mock = MockThreadActionsGateway(
        verdicts: const [ThreadActionsFailed(), ThreadActionsSent()],
      );
      expect(await mock.assignToMe('a'), isA<ThreadActionsFailed>());
      expect(await mock.closeThread('b'), isA<ThreadActionsSent>());
      // Beyond the script: default always-sent verdict intact.
      expect(await mock.assignToMe('c'), isA<ThreadActionsSent>());
    },
  );

  testWidgets('queue DEFAULT resolves DI → the REAL gateway PATCHes '
      '(fake HTTP, no injection param)', (tester) async {
    final adapter = _ScriptedAdapter((_) async => _json({}, 200));
    sl.registerLazySingleton<ThreadActionsGateway>(
      () => SupabaseThreadActionsGateway(
        dio: _dioWith(adapter),
        anonKey: 'anon-test-key',
        authBoundary: _FakeBoundary(),
      ),
    );
    addTearDown(sl.reset);

    await cache.upsertConversation(_conversation(id: 'c1'));
    await _pumpQueueView(tester, cache); // no gateway param — the default runs

    await tester.tap(find.text(_assignLabel));
    // The dio request flow STARTS with a zero-timer (`Future(...)` in
    // dio_mixin), and bare tester.pump() never elapses fake time — pump
    // with explicit durations so the FakeAsync zone fires it.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1));
    await tester.pump(const Duration(milliseconds: 50)); // done + refresh
    await tester.pump();

    expect(sl<ThreadActionsGateway>(), isA<SupabaseThreadActionsGateway>());
    expect(adapter.requests, hasLength(1));
    expect(adapter.requests.single.method, 'PATCH');
    expect(adapter.requests.single.uri.path, '/rest/v1/conversations');
    expect(adapter.requests.single.uri.queryParameters['id'], 'eq.c1');
    expect(adapter.bodies.single!['assigned_to'], 'staff-1');
    expect(find.text(_doneMessage), findsOneWidget);
    expect(find.text(_errorMessage), findsNothing);
  });

  testWidgets('explicit Mock gateway still drops in (Mock stays for tests)', (
    tester,
  ) async {
    await cache.upsertConversation(_conversation(id: 'c1'));
    await _pumpQueueView(tester, cache, gateway: MockThreadActionsGateway());

    await tester.tap(find.text(_assignLabel));
    await tester.pump(const Duration(milliseconds: 300)); // mock round-trip
    await tester.pump(const Duration(milliseconds: 50)); // done + refresh
    await tester.pump();

    expect(find.text(_doneMessage), findsOneWidget);
    expect(find.text(_errorMessage), findsNothing);
  });
}
