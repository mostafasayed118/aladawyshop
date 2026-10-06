import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:group_app/features/chat/presentation/cubit/chat_send_cubit.dart';

import 'fakes/mock_chat_send_gateway.dart';

/// Immediate scripted gateway for cubit tests (no 300ms wait) — records
/// every call it receives.
class ScriptedGateway implements ChatSendGateway {
  final List<ChatSendVerdict> script;
  final Object? throwOnCall;
  final List<String> texts = [];
  final List<String> conversations = [];
  int _n = 0;

  ScriptedGateway([this.script = const [], this.throwOnCall]);

  @override
  Future<ChatSendVerdict> send(String conversationId, String text) async {
    conversations.add(conversationId);
    texts.add(text);
    final i = _n++;
    if (throwOnCall is int && throwOnCall == i) throw StateError('boom');
    if (i < script.length) return script[i];
    return const ChatSendSent();
  }
}

/// Bloc 9 delivers state changes on a later turn — the captured stream
/// emissions are only complete after the event queue drains.
Future<void> _drain() => pumpEventQueue();

/// Holds the in-flight send open so a test can observe the sending state
/// and fire concurrent sends.
class HeldGateway implements ChatSendGateway {
  final List<String> calls = [];
  final completer = Completer<ChatSendVerdict>();

  @override
  Future<ChatSendVerdict> send(String conversationId, String text) {
    calls.add(conversationId);
    return completer.future;
  }
}

void main() {
  group('ChatSendCubit', () {
    test('initial state is idle', () {
      final cubit = ChatSendCubit(ScriptedGateway());
      expect(cubit.state.status, ComposerSendStatus.idle);
    });

    test('success: idle -> sending -> sent, text is trimmed', () async {
      final gateway = ScriptedGateway();
      final cubit = ChatSendCubit(gateway);
      final statuses = <ComposerSendStatus>[];
      final sub = cubit.stream.listen((s) => statuses.add(s.status));

      await cubit.send(conversationId: 'c1', text: '  مرحبا  ');
      await _drain();

      expect(statuses, [ComposerSendStatus.sending, ComposerSendStatus.sent]);
      expect(gateway.conversations, ['c1']);
      expect(gateway.texts, ['مرحبا']);
      await sub.cancel();
      await cubit.close();
    });

    test('failed verdict: idle -> sending -> error', () async {
      final cubit = ChatSendCubit(ScriptedGateway([const ChatSendFailed()]));
      final statuses = <ComposerSendStatus>[];
      final sub = cubit.stream.listen((s) => statuses.add(s.status));

      await cubit.send(conversationId: 'c1', text: 'hello');
      await _drain();

      expect(statuses, [
        ComposerSendStatus.sending,
        ComposerSendStatus.failure,
      ]);
      await sub.cancel();
      await cubit.close();
    });

    test('gateway throw collapses to error (no crash)', () async {
      final cubit = ChatSendCubit(ScriptedGateway(const [], 0));
      final statuses = <ComposerSendStatus>[];
      final sub = cubit.stream.listen((s) => statuses.add(s.status));

      await cubit.send(conversationId: 'c1', text: 'hello');
      await _drain();

      expect(statuses, [
        ComposerSendStatus.sending,
        ComposerSendStatus.failure,
      ]);
      await sub.cancel();
      await cubit.close();
    });

    test('empty/whitespace text never reaches the gateway', () async {
      final gateway = ScriptedGateway();
      final cubit = ChatSendCubit(gateway);

      await cubit.send(conversationId: 'c1', text: '');
      await cubit.send(conversationId: 'c1', text: '   ');

      expect(gateway.texts, isEmpty);
      expect(cubit.state.status, ComposerSendStatus.idle);
      await cubit.close();
    });

    test('a send while sending is ignored (one in-flight call)', () async {
      final gateway = HeldGateway();
      final cubit = ChatSendCubit(gateway);

      final first = cubit.send(conversationId: 'c1', text: 'one');
      final second = cubit.send(conversationId: 'c1', text: 'two');
      expect(cubit.state.status, ComposerSendStatus.sending);

      gateway.completer.complete(const ChatSendSent());
      await Future.wait([first, second]);

      expect(gateway.calls, hasLength(1));
      expect(cubit.state.status, ComposerSendStatus.sent);
      await cubit.close();
    });

    test('reset returns sent/error to idle', () async {
      final cubit = ChatSendCubit(ScriptedGateway([const ChatSendFailed()]));
      await cubit.send(conversationId: 'c1', text: 'hello');
      expect(cubit.state.status, ComposerSendStatus.failure);

      cubit.reset();
      expect(cubit.state.status, ComposerSendStatus.idle);
      await cubit.close();
    });
  });

  group('MockChatSendGateway', () {
    test('default verdict is sent', () async {
      final gateway = MockChatSendGateway();
      expect(await gateway.send('c1', 'hello'), isA<ChatSendSent>());
    });

    test(
      'queued verdicts are returned in order, then sent by default',
      () async {
        final gateway = MockChatSendGateway(
          verdicts: [const ChatSendFailed(), const ChatSendSent()],
        );
        expect(await gateway.send('c1', 'a'), isA<ChatSendFailed>());
        expect(await gateway.send('c1', 'b'), isA<ChatSendSent>());
        expect(await gateway.send('c1', 'c'), isA<ChatSendSent>());
      },
    );

    test('simulates the 300ms round-trip', () async {
      final gateway = MockChatSendGateway();
      final start = DateTime.now();
      await gateway.send('c1', 'hello');
      expect(
        DateTime.now().difference(start),
        greaterThanOrEqualTo(const Duration(milliseconds: 300)),
      );
    });
  });
}
