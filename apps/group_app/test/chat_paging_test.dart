import 'dart:async';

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
    test(
      'returns the NEWEST page, ascending (cache order preserved)',
      () async {
        for (var i = 0; i < 120; i++) {
          await cache.upsertMessage(_msg(i));
        }
        final page = await cache.messagesPage('c1');
        expect(page, hasLength(ChatCache.messagePageSize));
        expect(
          page.first.createdAt,
          71000,
        ); // 120 - 50 -> m70's stamp (71*1000)
        expect(page.last.createdAt, 120000);
        for (var i = 1; i < page.length; i++) {
          expect(
            page[i].createdAt,
            greaterThan(page[i - 1].createdAt),
            reason: 'the thread renders ascending',
          );
        }
      },
    );

    test('beforeCreatedAtMs walks back one page, no overlap', () async {
      for (var i = 0; i < 120; i++) {
        await cache.upsertMessage(_msg(i));
      }
      final newest = await cache.messagesPage('c1');
      final earlier = await cache.messagesPage(
        'c1',
        beforeCreatedAtMs: newest.first.createdAt,
        beforeId: newest.first.id,
      );
      expect(earlier, hasLength(ChatCache.messagePageSize));
      expect(earlier.last.createdAt, lessThan(newest.first.createdAt));
      expect(earlier.first.createdAt, 21000);

      // And the head page: fewer than a full page remains.
      final head = await cache.messagesPage(
        'c1',
        beforeCreatedAtMs: 21000,
        beforeId: 'm20',
      );
      expect(head, hasLength(20));
      expect(head.first.createdAt, 1000);
    });

    test('messageCount honors the same exclusive bound', () async {
      for (var i = 0; i < 120; i++) {
        await cache.upsertMessage(_msg(i));
      }
      expect(await cache.messageCount('c1'), 120);
      expect(await cache.messageCount('c1', beforeCreatedAtMs: 71000), 70);
    });

    test('a short thread still reads whole (fewer than one page)', () async {
      for (var i = 0; i < 3; i++) {
        await cache.upsertMessage(_msg(i));
      }
      final page = await cache.messagesPage('c1');
      expect(page, hasLength(3));
      expect(await cache.messageCount('c1', beforeCreatedAtMs: 1000), 0);
    });

    test('COMPOSITE CURSOR: a tied stamp at the page boundary is never '
        'skipped (scalar-cursor regression)', () async {
      // m5..m54 carry unique stamps (i * 1000); m0..m4 are TIED at 5000 —
      // exactly m5's stamp. The newest-50 page cut lands inside the tie
      // group, so a scalar `createdAt < bound` cursor would silently drop
      // m0..m4 forever.
      for (var i = 0; i < 55; i++) {
        await cache.upsertMessage(
          MessageEntity(
            id: 'm$i',
            conversationId: 'c1',
            companyId: 'group',
            senderId: 'cust-1',
            senderRole: 'customer',
            senderName: 'Mustafa',
            body: 'body $i',
            createdAt: i < 5 ? 5000 : i * 1000,
          ),
        );
      }
      final newest = await cache.messagesPage('c1');
      expect(newest, hasLength(50));
      expect(newest.first.id, 'm5'); // the page cut sits inside the tie
      expect(newest.first.createdAt, 5000);

      final earlier = await cache.messagesPage(
        'c1',
        beforeCreatedAtMs: newest.first.createdAt,
        beforeId: newest.first.id,
      );
      // The five tied rows walk in — none skipped, none duplicated.
      expect(earlier.map((m) => m.id), ['m0', 'm1', 'm2', 'm3', 'm4']);
      expect(
        await cache.messageCount('c1', beforeCreatedAtMs: 5000, beforeId: 'm5'),
        5,
      );
      expect(
        await cache.messageCount('c1'),
        55,
        reason: 'the head count must agree with the walked pages',
      );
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

    test(
      'loadEarlierMessages prepends pages until the head is loaded',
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
      },
    );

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

    test('DOUBLE-TAP load-earlier: the second tap is absorbed — one page, '
        'no duplicates', () async {
      for (var i = 0; i < 120; i++) {
        await cache.upsertMessage(_msg(i));
      }
      await cubit.select('c1');
      final first = cubit.loadEarlierMessages();
      final second = cubit.loadEarlierMessages(); // mid-flight tap
      await Future.wait([first, second]);
      expect(cubit.state.messages, hasLength(100));
      expect(cubit.state.messages.map((m) => m.id).toSet().length, 100);
      expect(cubit.state.earlierLoading, isFalse);
    });

    test('EMPTY older page (rows vanished mid-flight): flag flips to false, '
        'state stays consistent', () async {
      final emptyPageCache = _EmptyEarlierPageCache(db, cache);
      final cubit2 = ChatInboxCubit(emptyPageCache);
      addTearDown(cubit2.close);
      for (var i = 0; i < 3; i++) {
        await cache.upsertMessage(_msg(i));
      }
      await cubit2.select('c1');
      // The stub lies "there is one earlier row" so the affordance shows…
      expect(cubit2.state.hasEarlierMessages, isTrue);
      // …then answers the actual page with nothing.
      emptyPageCache.emptyNextPage = true;
      await cubit2.loadEarlierMessages();
      expect(cubit2.state.messages, hasLength(3));
      expect(cubit2.state.hasEarlierMessages, isFalse);
      expect(cubit2.state.earlierLoading, isFalse);
    });

    test('REALTIME insert lands mid-load at the cursor stamp: deduped, '
        'never doubled', () async {
      for (var i = 0; i < 60; i++) {
        await cache.upsertMessage(_msg(i));
      }
      ChatInboxCubit? cubitRef;
      final hookCache = _HookCache(db, cache, () {
        // Fires while loadEarlierMessages' page query is in flight —
        // same stamp as the cursor row (m10, 11000), id sorting BEFORE it,
        // so the composite page picks it up too.
        cubitRef?.onMessageDelivered(
          MessageEntity(
            id: 'm-new',
            conversationId: 'c1',
            companyId: 'group',
            senderId: 'cust-1',
            senderRole: 'customer',
            senderName: 'Mustafa',
            body: 'body new',
            createdAt: 11000,
          ),
        );
      });
      cubitRef = ChatInboxCubit(hookCache);
      addTearDown(cubitRef.close);
      await cubitRef.select('c1');
      expect(cubitRef.state.messages, hasLength(50));

      await cubitRef.loadEarlierMessages();
      final delivered = cubitRef.state.messages
          .where((m) => m.id == 'm-new')
          .toList();
      expect(delivered, hasLength(1), reason: 'deduped at merge time');
      expect(cubitRef.state.messages, hasLength(61));
      for (var i = 1; i < cubitRef.state.messages.length; i++) {
        expect(
          cubitRef.state.messages[i].createdAt,
          greaterThanOrEqualTo(cubitRef.state.messages[i - 1].createdAt),
          reason: 'ascending order preserved',
        );
      }
    });

    test(
      'select race: a slow open never overwrites a newer selection',
      () async {
        for (var i = 0; i < 3; i++) {
          await cache.upsertMessage(
            MessageEntity(
              id: 'a$i',
              conversationId: 'c1',
              companyId: 'group',
              senderId: 'cust-1',
              senderRole: 'customer',
              senderName: 'Mustafa',
              body: 'slow $i',
              createdAt: (i + 1) * 1000,
            ),
          );
        }
        final gatedCache = _GatedPageCache(db, cache, gateSelect: true);
        final cubit2 = ChatInboxCubit(gatedCache);
        addTearDown(cubit2.close);

        final slow = cubit2.select('c1'); // parks on the gate
        await Future<void>.delayed(Duration.zero);
        await cubit2.select('c2'); // fast open of an empty thread
        expect(cubit2.state.selectedId, 'c2');

        gatedCache.release('c1'); // the stale page resolves NOW
        await slow;
        expect(cubit2.state.selectedId, 'c2');
        expect(
          cubit2.state.messages,
          isEmpty,
          reason: 'thread B must never render thread A\'s messages',
        );
      },
    );

    test('loadEarlier race: a slow earlier page never lands in another '
        'thread', () async {
      for (var i = 0; i < 120; i++) {
        await cache.upsertMessage(_msg(i));
      }
      await cache.upsertConversation(
        ConversationEntity(
          id: 'c2',
          companyId: 'group',
          customerId: 'cust-1',
          status: 'queued',
          mode: 'ai',
          createdAt: 1000,
          updatedAt: 1000,
        ),
      );
      final gatedCache = _GatedPageCache(db, cache, gateSelect: false);
      final cubit2 = ChatInboxCubit(gatedCache);
      addTearDown(cubit2.close);

      await cubit2.select('c1');
      expect(cubit2.state.hasEarlierMessages, isTrue);
      final slow = cubit2.loadEarlierMessages(); // parks on the gate
      await Future<void>.delayed(Duration.zero);
      await cubit2.select('c2'); // switch threads mid-load
      gatedCache.release('c1');
      await slow;
      expect(cubit2.state.selectedId, 'c2');
      expect(
        cubit2.state.messages,
        isEmpty,
        reason: 'thread A\'s earlier page must never prepend into thread B',
      );
    });
  });
}

/// Delays every paged read for [conversationId] until released — the
/// async-gap race harness. [gateSelect] parks the initial select (no
/// cursor) too; otherwise only cursor reads (load-earlier) park.
class _GatedPageCache extends ChatCache {
  final ChatCache _inner;
  final bool gateSelect;
  final Map<String, Completer<void>> _gates = {};

  _GatedPageCache(super.db, this._inner, {this.gateSelect = false});

  void release(String conversationId) =>
      _gates.putIfAbsent(conversationId, Completer.new).complete();

  @override
  Future<List<ChatMessage>> messagesPage(
    String conversationId, {
    int limit = ChatCache.messagePageSize,
    int? beforeCreatedAtMs,
    String? beforeId,
  }) async {
    final parked =
        conversationId == 'c1' && (beforeCreatedAtMs != null || gateSelect);
    if (parked) {
      await _gates.putIfAbsent(conversationId, Completer.new).future;
    }
    return _inner.messagesPage(
      conversationId,
      limit: limit,
      beforeCreatedAtMs: beforeCreatedAtMs,
      beforeId: beforeId,
    );
  }
}

/// Fires [hook] from inside the load-earlier page query — simulates a
/// realtime insert landing mid-load. Armed from construction: the FIRST
/// cursor-paged read is the load-earlier one (select reads cursorless).
class _HookCache extends ChatCache {
  final ChatCache _inner;
  final void Function() hook;
  bool _armed = true;

  _HookCache(super.db, this._inner, this.hook);

  @override
  Future<List<ChatMessage>> messagesPage(
    String conversationId, {
    int limit = ChatCache.messagePageSize,
    int? beforeCreatedAtMs,
    String? beforeId,
  }) async {
    if (_armed && beforeCreatedAtMs != null) {
      _armed = false;
      hook();
    }
    return _inner.messagesPage(
      conversationId,
      limit: limit,
      beforeCreatedAtMs: beforeCreatedAtMs,
      beforeId: beforeId,
    );
  }
}

/// Answers the load-earlier page with an EMPTY list — the vanished-rows
/// edge (count said there is history, page said none).
class _EmptyEarlierPageCache extends ChatCache {
  final ChatCache _inner;
  bool emptyNextPage = false;
  int _countCalls = 0;

  _EmptyEarlierPageCache(super.db, this._inner);

  @override
  Future<List<ChatMessage>> messagesPage(
    String conversationId, {
    int limit = ChatCache.messagePageSize,
    int? beforeCreatedAtMs,
    String? beforeId,
  }) async {
    if (emptyNextPage && beforeCreatedAtMs != null) {
      emptyNextPage = false;
      return const [];
    }
    return _inner.messagesPage(
      conversationId,
      limit: limit,
      beforeCreatedAtMs: beforeCreatedAtMs,
      beforeId: beforeId,
    );
  }

  @override
  Future<int> messageCount(
    String conversationId, {
    int? beforeCreatedAtMs,
    String? beforeId,
  }) async {
    // The FIRST count (select's has-more probe) lies "one earlier row
    // exists" so the affordance arms; every later count is honest.
    _countCalls++;
    if (_countCalls == 1) return 1;
    return _inner.messageCount(
      conversationId,
      beforeCreatedAtMs: beforeCreatedAtMs,
      beforeId: beforeId,
    );
  }
}
