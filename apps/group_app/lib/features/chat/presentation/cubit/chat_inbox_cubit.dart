import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../data/chat_cache.dart';
import '../../data/chat_database.dart';
import '../../data/chat_models.dart';
import '../../data/realtime/chat_realtime_service.dart';

enum ChatInboxStatus { initial, loading, ready, error }

class ChatInboxState extends Equatable {
  final ChatInboxStatus status;
  final List<ChatConversation> conversations;

  /// Open thread (set by [ChatInboxCubit.select]).
  final String? selectedId;
  final List<ChatMessage> messages;
  final bool messagesLoading;

  const ChatInboxState({
    this.status = ChatInboxStatus.initial,
    this.conversations = const [],
    this.selectedId,
    this.messages = const [],
    this.messagesLoading = false,
  });

  ChatInboxState copyWith({
    ChatInboxStatus? status,
    List<ChatConversation>? conversations,
    String? selectedId,
    List<ChatMessage>? messages,
    bool? messagesLoading,
  }) => ChatInboxState(
    status: status ?? this.status,
    conversations: conversations ?? this.conversations,
    selectedId: selectedId ?? this.selectedId,
    messages: messages ?? this.messages,
    messagesLoading: messagesLoading ?? this.messagesLoading,
  );

  @override
  List<Object?> get props => [
    status,
    conversations,
    selectedId,
    messages,
    messagesLoading,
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
      emit(
        state.copyWith(
          status: ChatInboxStatus.ready,
          conversations: convs,
        ),
      );
    } catch (_) {
      if (isClosed) return;
      emit(state.copyWith(status: ChatInboxStatus.error));
    }
  }

  /// Opens [conversationId] and loads its cached messages (oldest first —
  /// the cache orders by createdAt ascending).
  Future<void> select(String conversationId) async {
    emit(
      state.copyWith(selectedId: conversationId, messagesLoading: true),
    );
    try {
      final msgs = await _cache.messages(conversationId);
      if (isClosed) return;
      emit(state.copyWith(messages: msgs, messagesLoading: false));
    } catch (_) {
      if (isClosed) return;
      emit(state.copyWith(messagesLoading: false));
    }
  }

  /// Re-reads the open thread (and the list) — the realtime hook calls
  /// this when messageUpdates fires.
  Future<void> refresh() async {
    final id = state.selectedId;
    await load();
    if (id != null) await select(id);
  }

  /// Attaches the live message feed for the selected thread: subscribes
  /// [service] to the conversation and re-reads the cache on every matching
  /// message event. No-op when no thread is selected. Idempotent per thread.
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
        .listen((_) {
          unawaited(refresh());
        });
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
