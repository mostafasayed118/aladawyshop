import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:group_app/features/auth/data/chat_auth_boundary.dart';
import 'package:group_app/features/chat/data/chat_send_transport.dart';
import 'package:group_app/features/chat/presentation/cubit/chat_send_cubit.dart';
import 'package:group_app/features/chat/presentation/widgets/message_composer.dart';
import 'package:group_app/injection.dart';

import 'fakes/mock_chat_send_gateway.dart';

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

class _FakeBoundary implements ChatAuthBoundary {
  _FakeBoundary(this.token);

  final String? token;

  @override
  Future<String?> accessToken() async => token;

  @override
  Future<ChatIdentity?> identity() async => null;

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

SupabaseChatSendGateway _gateway(
  _ScriptedAdapter adapter, {
  String? token = 'test-jwt',
}) => SupabaseChatSendGateway(
  dio: _dioWith(adapter),
  anonKey: 'anon-test-key',
  authBoundary: _FakeBoundary(token),
);

Future<void> _pumpComposer(
  WidgetTester tester, {
  ChatSendGateway? gateway,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      locale: const Locale('en'),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: Scaffold(
        body: Column(
          children: [
            const Spacer(),
            MessageComposer(conversationId: 'c1', gateway: gateway),
          ],
        ),
      ),
    ),
  );
}

void main() {
  test('200 {id, server_updated_at} → sent; wire contract held', () async {
    final adapter = _ScriptedAdapter(
      (_) async => _json({'id': 'm1', 'server_updated_at': 1234}, 200),
    );

    final verdict = await _gateway(adapter).send('c1', 'hello');

    expect(verdict, isA<ChatSendSent>());
    final req = adapter.requests.single;
    expect(req.method, 'POST');
    expect(
      req.uri.toString(),
      'https://proj.supabase.co/functions/v1/chat-send',
    );
    expect(req.headers['apikey'], 'anon-test-key');
    expect(req.headers['Authorization'], 'Bearer test-jwt');
    final body = adapter.bodies.single!;
    expect(body['conversation_id'], 'c1');
    expect(body['body'], 'hello');
    expect((body['client_message_id'] as String).isNotEmpty, isTrue);
    // The wire field is `body` — `text` must never be sent.
    expect(body.containsKey('text'), isFalse);
  });

  test('401 (expired/anonymous session) → failed', () async {
    final adapter = _ScriptedAdapter(
      (_) async => _json({'message': 'invalid JWT'}, 401),
    );
    expect(await _gateway(adapter).send('c1', 'hi'), isA<ChatSendFailed>());
  });

  test('403 not_a_member → failed (generic message, no new l10n)', () async {
    final adapter = _ScriptedAdapter(
      (_) async => _json({'error': 'not_a_member'}, 403),
    );
    expect(await _gateway(adapter).send('c1', 'hi'), isA<ChatSendFailed>());
  });

  test(
    '403 conversation_closed → failed (generic message, no new l10n)',
    () async {
      final adapter = _ScriptedAdapter(
        (_) async => _json({'error': 'conversation_closed'}, 403),
      );
      expect(await _gateway(adapter).send('c1', 'hi'), isA<ChatSendFailed>());
    },
  );

  test('422 invalid_text → failed', () async {
    final adapter = _ScriptedAdapter(
      (_) async => _json({'error': 'invalid_text'}, 422),
    );
    expect(await _gateway(adapter).send('c1', 'hi'), isA<ChatSendFailed>());
  });

  test('429 rate limited → failed (generic message, no new l10n)', () async {
    final adapter = _ScriptedAdapter(
      (_) async => _json({'error': 'rate_limited'}, 429),
    );
    expect(await _gateway(adapter).send('c1', 'hi'), isA<ChatSendFailed>());
  });

  test('5xx server error → failed', () async {
    final adapter = _ScriptedAdapter(
      (_) async => _json({'message': 'boom'}, 500),
    );
    expect(await _gateway(adapter).send('c1', 'hi'), isA<ChatSendFailed>());
  });

  test('transport throw (connection error) → failed', () async {
    final adapter = _ScriptedAdapter((options) async {
      throw DioException(
        requestOptions: options,
        type: DioExceptionType.connectionError,
        error: const SocketException('offline'),
      );
    });
    expect(await _gateway(adapter).send('c1', 'hi'), isA<ChatSendFailed>());
    expect(adapter.requests, hasLength(1)); // attempted, then collapsed
  });

  test('signed out (no token) → failed with ZERO HTTP traffic', () async {
    final adapter = _ScriptedAdapter(
      (_) async => _json({'id': 'm1', 'server_updated_at': 1}, 200),
    );
    final verdict = await _gateway(adapter, token: null).send('c1', 'hi');
    expect(verdict, isA<ChatSendFailed>());
    expect(adapter.requests, isEmpty);
  });

  test(
    'Mock path untouched: MockChatSendGateway still scripts verdicts',
    () async {
      final mock = MockChatSendGateway(
        verdicts: const [ChatSendFailed(), ChatSendSent()],
      );
      expect(await mock.send('c1', 'a'), isA<ChatSendFailed>());
      expect(await mock.send('c1', 'b'), isA<ChatSendSent>());
      // Beyond the script: default always-sent verdict intact.
      expect(await mock.send('c1', 'c'), isA<ChatSendSent>());
    },
  );

  testWidgets('composer DEFAULT resolves DI → the REAL gateway sends (fake '
      'HTTP, no injection)', (tester) async {
    final adapter = _ScriptedAdapter(
      (_) async => _json({'id': 'm1', 'server_updated_at': 1}, 200),
    );
    sl.registerLazySingleton<ChatSendGateway>(
      () => SupabaseChatSendGateway(
        dio: _dioWith(adapter),
        anonKey: 'anon-test-key',
        authBoundary: _FakeBoundary('test-jwt'),
      ),
    );
    addTearDown(sl.reset);

    await _pumpComposer(tester); // no gateway param — the default runs
    await tester.enterText(find.byType(TextField), 'demo');
    await tester.pump();
    await tester.tap(find.byType(IconButton));
    // The dio request flow STARTS with a zero-timer (`Future(...)` in
    // dio_mixin), and bare tester.pump() never elapses fake time — pump with
    // an explicit duration so the FakeAsync zone fires it.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1));
    await tester.pump();

    expect(sl<ChatSendGateway>(), isA<SupabaseChatSendGateway>());
    expect(adapter.requests, hasLength(1));
    expect(adapter.requests.single.uri.path, '/functions/v1/chat-send');
    expect(find.text('demo'), findsNothing); // cleared = sent path
    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets('explicit Mock gateway still drops in (Mock stays for tests)', (
    tester,
  ) async {
    await _pumpComposer(tester, gateway: MockChatSendGateway());
    await tester.enterText(find.byType(TextField), 'mock hi');
    await tester.pump();
    await tester.tap(find.byType(IconButton));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump();
    expect(find.text('mock hi'), findsNothing);
    expect(find.byType(SnackBar), findsNothing);
  });
}
