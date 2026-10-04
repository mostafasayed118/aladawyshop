import 'dart:async';

import 'package:adawy_core/adawy_core.dart';
import 'package:drift/drift.dart' show Value;
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../data/chat_cache.dart';
import '../../data/chat_database.dart';
import '../../data/chat_models.dart';
import '../../data/chat_tables.dart';
import '../../data/realtime/chat_realtime_service.dart';

enum ChatInboxStatus { initial, loading, ready, failure }

class ChatInboxState extends Equatable {
  final ChatInboxStatus status;
  final List<ChatConversation> conversations;

  /// Open thread (set by [ChatInboxCubit.select]).
  final String? selectedId;
  final List<ChatMessage> messages;
  final bool messagesLoading;

  /// True when the open thread has messages OLDER than [messages] — the
  /// load-more affordance in the thread view. False = the cache head of the
  /// thread is on screen.
  final bool hasEarlierMessages;

  /// An earlier-page fetch is in flight (load-more spinner).
  final bool earlierLoading;

  const ChatInboxState({
    this.status = ChatInboxStatus.initial,
    this.conversations = const [],
    this.selectedId,
    this.messages = const [],
    this.messagesLoading = false,
    this.hasEarlierMessages = false,
    this.earlierLoading = false,
  });

  ChatInboxState copyWith({
    ChatInboxStatus? status,
    List<ChatConversation>? conversations,
    String? selectedId,
    List<ChatMessage>? messages,
    bool? messagesLoading,
    bool? hasEarlierMessages,
    bool? earlierLoading,
  }) => ChatInboxState(
    status: status ?? this.status,
    conversations: conversations ?? this.conversations,
    selectedId: selectedId ?? this.selectedId,
    messages: messages ?? this.messages,
    messagesLoading: messagesLoading ?? this.messagesLoading,
    hasEarlierMessages: hasEarlierMessages ?? this.hasEarlierMessages,
    earlierLoading: earlierLoading ?? this.earlierLoading,
  );

  @override
  List<Object?> get props => [
    status,
    conversations,
    selectedId,
    messages,
    messagesLoading,
    hasEarlierMessages,
    earlierLoading,
  ];
}

/// Inbox read path (G4c): conversations + one open thread, both served from
/// the Drift [ChatCache] the realtime service feeds. [watchThread] attaches
/// the live message feed for the open thread; the customer SEND path is the
/// G4b edge function (out of scope) — this cubit never writes.
class ChatInboxCubit extends Cubit<ChatInboxState> {
  final ChatCache _cache;

  StreamSubscription<MessageEntity>? _messageSub;
  ChatRealtimeService? _watchedService;
  String? _watchedId;

  ChatInboxCubit(this._cache) : super(const ChatInboxState());

  Future<void> load() async {
    emit(state.copyWith(status: ChatInboxStatus.loading));
    try {
      final convs = await _cache.conversations();
      if (isClosed) return;
      emit(state.copyWith(status: ChatInboxStatus.ready, conversations: convs));
    } catch (_) {
      // AUDIT 2026-10-04b #3: logged through the single diagnostic channel
      // (codes only). The user-facing failure state is unchanged. Remaining
      // bare catches in this cubit (select / loadEarlierMessages) get the
      // same treatment opportunistically in future touching-tasks.
      AdawyLog.warning(
        'code=chat.inbox_load_failed — Drift cache read threw; inbox '
        'surfaced failure',
        context: 'group.chat_inbox_cubit',
      );
      if (isClosed) return;
      emit(state.copyWith(status: ChatInboxStatus.failure));
    }
  }

  /// Opens [conversationId] and loads the NEWEST cache page of its messages
  /// (oldest-first within the page — the cache ordering contract). Earlier
  /// history walks in through [loadEarlierMessages].
  ///
  /// RACE GUARD (PACK-GROUP-VERIFY): both cache reads await — the user can
  /// open another thread meanwhile. After the awaits the selection is
  /// re-checked; a stale page never overwrites the newer selection.
  Future<void> select(String conversationId) async {
    // earlierLoading: false — a thread switch abandons any in-flight
    // load-earlier; the flag must never leak into the new thread's state.
    emit(
      state.copyWith(
        selectedId: conversationId,
        messagesLoading: true,
        earlierLoading: false,
      ),
    );
    try {
      final msgs = await _cache.messagesPage(conversationId);
      final head = msgs.isEmpty ? null : msgs.first;
      final hasEarlier = await _cache.messageCount(
        conversationId,
        beforeCreatedAtMs: head?.createdAt,
        beforeId: head?.id,
      );
      if (isClosed || state.selectedId != conversationId) return;
      emit(
        state.copyWith(
          messages: msgs,
          messagesLoading: false,
          hasEarlierMessages: hasEarlier > 0,
          earlierLoading: false,
        ),
      );
    } catch (_) {
      if (isClosed || state.selectedId != conversationId) return;
      emit(state.copyWith(messagesLoading: false, earlierLoading: false));
    }
  }

  /// Loads the previous page of the open thread and PREPENDS it (ascending
  /// order preserved). No-op when nothing is open, a fetch is running, or
  /// the thread head is already loaded. The cursor is the loaded page's
  /// first (createdAt, id) pair — the composite total order means a page
  /// boundary can never duplicate or skip a row (even same-millisecond
  /// stamps).
  ///
  /// RACE GUARDS (PACK-GROUP-VERIFY): (1) the double-tap/mid-flight tap is
  /// absorbed by [ChatInboxState.earlierLoading]; (2) after the awaits the
  /// selection is re-checked — a slow page for thread A never lands in
  /// thread B; (3) a realtime insert that landed mid-load (already patched
  /// into [ChatInboxState.messages] by [onMessageDelivered]) is deduped by
  /// id at merge time instead of appearing twice.
  Future<void> loadEarlierMessages() async {
    if (state.earlierLoading ||
        !state.hasEarlierMessages ||
        state.selectedId == null ||
        state.messages.isEmpty) {
      return;
    }
    emit(state.copyWith(earlierLoading: true));
    final id = state.selectedId!;
    final head = state.messages.first;
    try {
      final earlier = await _cache.messagesPage(
        id,
        beforeCreatedAtMs: head.createdAt,
        beforeId: head.id,
      );
      final newHead = earlier.isEmpty ? head : earlier.first;
      final hasEarlier = await _cache.messageCount(
        id,
        beforeCreatedAtMs: newHead.createdAt,
        beforeId: newHead.id,
      );
      if (isClosed || state.selectedId != id) return;
      final knownIds = {for (final m in state.messages) m.id};
      final fresh = [
        for (final e in earlier)
          if (!knownIds.contains(e.id)) e,
      ];
      emit(
        state.copyWith(
          messages: [...fresh, ...state.messages],
          hasEarlierMessages: hasEarlier > 0,
          earlierLoading: false,
        ),
      );
    } catch (_) {
      if (isClosed || state.selectedId != id) return;
      emit(state.copyWith(earlierLoading: false));
    }
  }

  /// Re-reads the list + the open thread. Used ONLY by the staff queue's
  /// post-action reconcile (an assign/close mutates conversation rows
  /// server-side, so an honest re-read is required there). The realtime
  /// MESSAGE handler must NOT come through here — it patches state in
  /// place ([onMessageDelivered]); a full re-read per message was the
  /// pre-fix O(n) hot path.
  Future<void> refresh() async {
    final id = state.selectedId;
    await load();
    if (id != null) await select(id);
  }

  /// A message DELIVERED by the realtime feed: patch the state in place —
  /// upsert the single [MessageEntity] as a thread row (keeping the
  /// createdAt-ascending order the cache guarantees) and patch the ONE
  /// matching conversation row's lastMessageAt (advance-only). Zero cache
  /// reads — the cache write itself already happened in the service.
  void onMessageDelivered(MessageEntity m) {
    final messages = [...state.messages]..removeWhere((e) => e.id == m.id);
    final row = ChatMessage(
      id: m.id,
      conversationId: m.conversationId,
      companyId: m.companyId,
      senderId: m.senderId,
      senderRole: m.senderRole,
      senderName: m.senderName,
      body: m.body,
      clientMessageId: m.clientMessageId,
      createdAt: m.createdAt,
      sendStatus: ChatSendStatus.sent,
    );
    var at = messages.indexWhere((e) => e.createdAt > row.createdAt);
    if (at < 0) at = messages.length;
    messages.insert(at, row);

    emit(
      state.copyWith(
        messages: messages,
        conversations: [
          for (final c in state.conversations)
            if (c.id == m.conversationId) _patchLastMessage(c, m) else c,
        ],
      ),
    );
  }

  /// Advance-only lastMessageAt patch: never regress a newer stamp.
  ChatConversation _patchLastMessage(ChatConversation c, MessageEntity m) {
    final last = c.lastMessageAt;
    if (last != null && last >= m.createdAt) return c;
    return c.copyWith(lastMessageAt: Value(m.createdAt));
  }

  /// Attaches the live message feed for the selected thread: subscribes
  /// [service] to the conversation and patches state in place on every
  /// matching message event ([onMessageDelivered]). No-op when no thread is
  /// selected. Idempotent per thread.
  Future<void> watchThread(ChatRealtimeService service) async {
    final id = state.selectedId;
    if (id == null) return;
    if (_watchedService == service && _watchedId == id) return;
    await unwatchThread();
    _watchedService = service;
    _watchedId = id;
    await service.watchConversation(id);
    _messageSub = service.messageUpdates
        .where((m) => m.conversationId == id)
        .listen(onMessageDelivered);
  }

  /// Detaches the live feed (cancels this cubit's stream tap + the service
  /// subscription). Safe to call when nothing is watched.
  Future<void> unwatchThread() async {
    final service = _watchedService;
    final id = _watchedId;
    _watchedService = null;
    _watchedId = null;
    await _messageSub?.cancel();
    _messageSub = null;
    if (service != null && id != null) {
      await service.unwatchConversation(id);
    }
  }

  @override
  Future<void> close() async {
    await unwatchThread();
    await super.close();
  }
}
