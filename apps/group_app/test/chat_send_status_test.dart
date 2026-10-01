import 'package:drift/native.dart' show NativeDatabase;
import 'package:flutter_test/flutter_test.dart';
import 'package:group_app/features/chat/data/chat_cache.dart';
import 'package:group_app/features/chat/data/chat_database.dart';
import 'package:group_app/features/chat/data/chat_models.dart';
import 'package:group_app/features/chat/data/chat_tables.dart' as tables;
import 'package:group_app/features/chat/presentation/cubit/chat_send_cubit.dart';

/// Immediate gateway handing back ONE scripted verdict (no timers).
class _ImmediateGateway implements ChatSendGateway {
  final ChatSendVerdict verdict;

  _ImmediateGateway(this.verdict);

  @override
  Future<ChatSendVerdict> send(String conversationId, String text) async =>
      verdict;
}

/// The row as the realtime insert would land it — the cache only ever
/// mirrors server rows (no local echo, no placeholder).
MessageEntity _landed({String clientMessageId = 'cm-1'}) => MessageEntity(
      id: 'm1',
      conversationId: 'c1',
      companyId: 'group',
      senderId: 'cust-1',
      senderRole: 'customer',
      senderName: 'Mustafa',
      body: 'hello',
      clientMessageId: clientMessageId,
      createdAt: 1000,
    );

void main() {
  late ChatDatabase db;
  late ChatCache cache;

  setUp(() {
    db = ChatDatabase(NativeDatabase.memory());
    cache = ChatCache(db);
  });

  tearDown(() => db.close());

  group('ChatSendCubit send-status reconcile (G4b-SEND-STATUS)', () {
    test('failed verdict marks the cached row when it has landed', () async {
      await cache.upsertMessage(_landed());
      final cubit = ChatSendCubit(
        _ImmediateGateway(const ChatSendFailed(clientMessageId: 'cm-1')),
        cache: cache,
      );

      await cubit.send(conversationId: 'c1', text: 'hello');

      final row = await cache.messageByClientMessageId('cm-1');
      expect(row!.sendStatus, tables.ChatSendStatus.failed);
      expect(cubit.state.status, ChatSendStatus.failure);
      await cubit.close();
    });

    test(
      'sent verdict on an unlanded row is a no-op — the feed owns arrivals',
      () async {
        final cubit = ChatSendCubit(
          _ImmediateGateway(const ChatSendSent(clientMessageId: 'cm-1')),
          cache: cache,
        );

        await cubit.send(conversationId: 'c1', text: 'hello');

        expect(await cache.messages('c1'), isEmpty);
        expect(cubit.state.status, ChatSendStatus.sent);
        await cubit.close();
      },
    );
  });
}
