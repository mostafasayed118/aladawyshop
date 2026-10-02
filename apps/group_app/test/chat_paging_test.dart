import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:group_app/features/chat/data/chat_cache.dart';
import 'package:group_app/features/chat/data/chat_database.dart';
import 'package:group_app/features/chat/data/chat_models.dart';
import 'package:group_app/features/chat/presentation/cubit/chat_inbox_cubit.dart';

MessageEntity _msg(int i) => MessageEntity(
  id: 'm$i',
  conversationId: 'c1',
  companyId: 'group',
  senderId: 'cust-1',
  senderRole: 'customer',
  senderName: 'Mustafa',
  body: 'body $i',
  createdAt: (i + 1) * 1000,
);

void main() {
  late ChatDatabase db;
  late ChatCache cache;

  setUp(() {
    db = ChatDatabase(NativeDatabase.memory());
    cache = ChatCache(db);
  });

  tearDown(() => db.close());

  group('ChatCache.messagesPage / messageCount', () {
    test('returns the NEWEST page, ascending (cache order preserved)',
        () async {
      for (var i = 0; i < 120; i++) {
        await cache.upsertMessage(_msg(i));
      }
      final page = await cache.messagesPage('c1');
      expect(page, hasLength(ChatCache.messagePageSize));
      expect(page.first.createdAt, 71000); // 120 - 50 -> m70's stamp (71*1000)
      expect(page.last.createdAt, 120000);
      for (var i = 1; i < page.length; i++) {
        expect(
          page[i].createdAt,
          greaterThan(page[i - 1].createdAt),
          reason: 'the thread renders ascending',
        );
      }
    });

    test('beforeExclusiveMs walks back one page, no overlap', () async {
      for (var i = 0; i < 120; i++) {
        await cache.upsertMessage(_msg(i));
      }
      final newest = await cache.messagesPage('c1');
      final earlier = await cache.messagesPage(
        'c1',
        beforeExclusiveMs: newest.first.createdAt,
      );
      expect(earlier, hasLength(ChatCache.messagePageSize));
      expect(earlier.last.createdAt, lessThan(newest.first.createdAt));
      expect(earlier.first.createdAt, 21000);

      // And the head page: fewer than a full page remains.
      final head = await cache.messagesPage(
        'c1',
        beforeExclusiveMs: 21000,
      );
      expect(head, hasLength(20));
      expect(head.first.createdAt, 1000);
    });

    test('messageCount honors the same exclusive bound', () async {
      for (var i = 0; i < 120; i++) {
        await cache.upsertMessage(_msg(i));
      }
      expect(await cache.messageCount('c1'), 120);
      expect(await cache.messageCount('c1', beforeExclusiveMs: 71000), 70);
    });

    test('a short thread still reads whole (fewer than one page)', () async {
      for (var i = 0; i < 3; i++) {
        await cache.upsertMessage(_msg(i));
      }
      final page = await cache.messagesPage('c1');
      expect(page, hasLength(3));
      expect(await cache.messageCount('c1', beforeExclusiveMs: 1000), 0);
    });
  });

  group('ChatInboxCubit paging', () {
    late ChatInboxCubit cubit;

    setUp(() => cubit = ChatInboxCubit(cache));
    tearDown(() => cubit.close());

    test('select loads the newest page + hasEarlier flag', () async {
      for (var i = 0; i < 120; i++) {
        await cache.upsertMessage(_msg(i));
      }
      await cubit.select('c1');
      expect(cubit.state.messages, hasLength(50));
      expect(cubit.state.hasEarlierMessages, isTrue);
      expect(cubit.state.messages.first.body, 'body 70');
    });

    test('loadEarlierMessages prepends pages until the head is loaded',
        () async {
      for (var i = 0; i < 120; i++) {
        await cache.upsertMessage(_msg(i));
      }
      await cubit.select('c1');
      await cubit.loadEarlierMessages();
      expect(cubit.state.messages, hasLength(100));
      expect(cubit.state.messages.first.body, 'body 20');
      expect(cubit.state.hasEarlierMessages, isTrue);

      await cubit.loadEarlierMessages();
      expect(cubit.state.messages, hasLength(120));
      expect(cubit.state.messages.first.body, 'body 0');
      expect(cubit.state.hasEarlierMessages, isFalse);

      // Head reached: further calls are a no-op.
      await cubit.loadEarlierMessages();
      expect(cubit.state.messages, hasLength(120));
    });

    test('a short thread never offers load-more', () async {
      for (var i = 0; i < 3; i++) {
        await cache.upsertMessage(_msg(i));
      }
      await cubit.select('c1');
      expect(cubit.state.messages, hasLength(3));
      expect(cubit.state.hasEarlierMessages, isFalse);
      await cubit.loadEarlierMessages();
      expect(cubit.state.messages, hasLength(3));
    });
  });
}
