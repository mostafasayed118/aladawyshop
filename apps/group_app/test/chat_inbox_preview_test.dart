import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:group_app/features/chat/data/chat_cache.dart';
import 'package:group_app/features/chat/data/chat_database.dart';
import 'package:group_app/features/chat/data/chat_models.dart';
import 'package:group_app/features/chat/presentation/cubit/chat_inbox_cubit.dart';
import 'package:group_app/features/chat/presentation/widgets/conversation_tile.dart';

/// UX3b inbox-preview coverage: the [ChatCache.latestMessages] composite
/// order, the tile's preview rendering + localized fallbacks, the unknown
/// token fail-soft, and the cubit's fail-soft preview hydration. Harness
/// mirrors chat_inbox_cubit_test (memory-only Drift DB, no real paths).
ChatConversation _conversation({
  String id = 'c1',
  String status = 'open',
  String mode = 'ai',
}) => ChatConversation(
  id: id,
  companyId: 'group',
  customerId: 'cust-1',
  status: status,
  mode: mode,
  createdAt: 1000,
  updatedAt: 1000,
);

ConversationEntity _conversationEntity({String id = 'c1'}) =>
    ConversationEntity(
      id: id,
      companyId: 'group',
      customerId: 'cust-1',
      status: 'open',
      mode: 'ai',
      createdAt: 1000,
      updatedAt: 1000,
    );

MessageEntity _message({
  String id = 'm1',
  String conversationId = 'c1',
  required int createdAt,
  String senderName = 'فاطمة',
  String body = 'أهلاً بك',
}) => MessageEntity(
  id: id,
  conversationId: conversationId,
  companyId: 'group',
  senderId: 'cust-1',
  senderRole: 'customer',
  senderName: senderName,
  body: body,
  createdAt: createdAt,
);

/// Pump one [ConversationTile] under AR localization (the app default).
Future<void> _pumpTile(
  WidgetTester tester, {
  required ChatConversation conversation,
  ChatInboxPreview? preview,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: Scaffold(
        body: ConversationTile(
          conversation: conversation,
          preview: preview,
          onTap: () {},
        ),
      ),
    ),
  );
  await tester.pump();
}

void main() {
  late ChatDatabase db;
  late ChatCache cache;

  setUp(() {
    db = ChatDatabase(NativeDatabase.memory());
    cache = ChatCache(db);
  });

  tearDown(() => db.close());

  group('latestMessages (cache query)', () {
    test('composite (createdAt, id) order picks the true latest — insert '
        'order irrelevant', () async {
      // c1: the newest stamp is inserted FIRST (highest-inserted ≠ latest).
      await cache.upsertConversation(_conversationEntity(id: 'c1'));
      await cache.upsertMessage(_message(id: 'm-new', createdAt: 9000));
      await cache.upsertMessage(_message(id: 'm-old', createdAt: 1000));
      // c2: the newest stamp is inserted LAST (the naive ORDER BY rowid
      // would still look right here — the pair with c1 is the proof).
      await cache.upsertConversation(_conversationEntity(id: 'c2'));
      await cache.upsertMessage(
        _message(id: 'm-old2', conversationId: 'c2', createdAt: 1000),
      );
      await cache.upsertMessage(
        _message(id: 'm-new2', conversationId: 'c2', createdAt: 9000),
      );

      final latest = await cache.latestMessages();
      expect(latest, hasLength(2));
      final byConversation = {for (final m in latest) m.conversationId: m};
      expect(byConversation['c1']!.id, 'm-new');
      expect(byConversation['c2']!.id, 'm-new2');
    });

    test(
      'same-created_at tie is broken by id DESC, not insertion order',
      () async {
        // c-tie-a: higher id ('zz') inserted LAST.
        await cache.upsertConversation(_conversationEntity(id: 'c-tie-a'));
        await cache.upsertMessage(
          _message(id: 'aa', conversationId: 'c-tie-a', createdAt: 5000),
        );
        await cache.upsertMessage(
          _message(id: 'zz', conversationId: 'c-tie-a', createdAt: 5000),
        );
        // c-tie-b: higher id ('zz2') inserted FIRST — a naive
        // last-inserted-wins read would pick 'aa2' here; id DESC picks 'zz2'.
        await cache.upsertConversation(_conversationEntity(id: 'c-tie-b'));
        await cache.upsertMessage(
          _message(id: 'zz2', conversationId: 'c-tie-b', createdAt: 5000),
        );
        await cache.upsertMessage(
          _message(id: 'aa2', conversationId: 'c-tie-b', createdAt: 5000),
        );

        final byConversation = {
          for (final m in await cache.latestMessages()) m.conversationId: m,
        };
        expect(byConversation['c-tie-a']!.id, 'zz');
        expect(byConversation['c-tie-b']!.id, 'zz2');
      },
    );

    test('zero-message conversation is absent from the result', () async {
      await cache.upsertConversation(_conversationEntity(id: 'c-with-msgs'));
      await cache.upsertConversation(_conversationEntity(id: 'c-empty'));
      await cache.upsertMessage(
        _message(id: 'm1', conversationId: 'c-with-msgs', createdAt: 1000),
      );

      final latest = await cache.latestMessages();
      expect(latest.map((m) => m.conversationId), ['c-with-msgs']);
      expect(latest.single.id, 'm1');
      expect(latest.single.body, 'أهلاً بك');
      expect(latest.single.senderName, 'فاطمة');
    });
  });

  group('ConversationTile preview rendering', () {
    testWidgets('WITH preview: sender name title, localized open • ai '
        'subtitle, body preview line with maxLines 1 + ellipsis', (
      tester,
    ) async {
      final longBody =
          'رسالة طويلة جداً ' * 20; // AHEM-safe: maxLines 1, no wrap.
      await _pumpTile(
        tester,
        conversation: _conversation(status: 'open', mode: 'ai'),
        preview: ChatInboxPreview(senderName: 'فاطمة السيد', body: longBody),
      );

      // Title = the sender name (not the UUID, not the untitled fallback).
      expect(find.text('فاطمة السيد'), findsOneWidget);
      // Subtitle = the localized status/mode pair (AR locale).
      expect(find.text('مفتوحة • آلي'), findsOneWidget);
      // Preview line = the body text.
      expect(find.text(longBody), findsOneWidget);
      // Ellipsis contract on the preview line: one line, ellipsized.
      final previewText = tester.widget<Text>(find.text(longBody));
      expect(previewText.maxLines, 1);
      expect(previewText.overflow, TextOverflow.ellipsis);
    });

    testWidgets('WITHOUT preview: localized untitled + no-messages '
        'fallbacks render, UUID rendered nowhere', (tester) async {
      const uuid = 'a1b2c3d4-e5f6-7890-abcd-ef1234567890';
      await _pumpTile(
        tester,
        conversation: _conversation(id: uuid, status: 'queued', mode: 'human'),
      );

      expect(find.text('محادثة بدون عنوان'), findsOneWidget);
      expect(find.text('لا رسائل بعد'), findsOneWidget);
      // Row identity is never user-visible (UX3b retired the UUID title).
      expect(find.textContaining(uuid), findsNothing);
    });

    testWidgets('unknown status/mode tokens echo verbatim, no crash', (
      tester,
    ) async {
      // Out-of-constraint tokens (schema: status ∈ open|queued|active|
      // closed, mode ∈ ai|human) — injected straight into the db, bypassing
      // any entity helper, then read back and rendered.
      await db
          .into(db.chatConversations)
          .insert(
            ChatConversationsCompanion.insert(
              id: 'c-weird',
              companyId: 'group',
              customerId: 'cust-1',
              status: 'pending-review',
              mode: 'bot',
              createdAt: 1000,
              updatedAt: 1000,
            ),
          );
      final rows = await cache.conversations();
      expect(rows, hasLength(1));

      await _pumpTile(tester, conversation: rows.single);

      // Both unknown tokens echo verbatim in the subtitle — no invented
      // copy, no crash.
      expect(find.text('pending-review • bot'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('ChatInboxCubit preview hydration', () {
    test('latestMessages throw → previews land {} AND conversations still '
        'load (fail-soft, inbox never fails from previews)', () async {
      await cache.upsertConversation(_conversationEntity(id: 'c1'));
      await cache.upsertConversation(_conversationEntity(id: 'c2'));

      final cubit = ChatInboxCubit(_ThrowingLatestCache(db));
      await cubit.load();

      expect(cubit.state.status, ChatInboxStatus.ready);
      expect(cubit.state.conversations.map((c) => c.id).toList()..sort(), [
        'c1',
        'c2',
      ]);
      expect(cubit.state.previews, isEmpty);
      await cubit.close();
    });
  });
}

/// Deterministic preview failure: only the UX3b lookup throws — the rest of
/// the cache (conversations read) stays real, isolating the fail-soft path
/// the cubit must survive.
class _ThrowingLatestCache extends ChatCache {
  _ThrowingLatestCache(super.db);

  @override
  Future<List<ChatMessage>> latestMessages() => throw Exception('boom');
}
