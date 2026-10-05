import 'package:equatable/equatable.dart';

import '../../data/chat_database.dart';

enum ChatInboxStatus { initial, loading, ready, failure }

/// UX3b: last-message preview for one inbox row (sender name + body).
/// Fail-soft data: a missing entry never blocks rendering — the tile falls
/// back to localized copy.
class ChatInboxPreview extends Equatable {
  final String senderName;
  final String body;

  const ChatInboxPreview({required this.senderName, required this.body});

  @override
  List<Object?> get props => [senderName, body];
}

class ChatInboxState extends Equatable {
  final ChatInboxStatus status;
  final List<ChatConversation> conversations;

  /// Last-message previews keyed by conversation id (UX3b). Absent key =
  /// no cached message for that thread yet.
  final Map<String, ChatInboxPreview> previews;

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
    this.previews = const {},
    this.selectedId,
    this.messages = const [],
    this.messagesLoading = false,
    this.hasEarlierMessages = false,
    this.earlierLoading = false,
  });

  ChatInboxState copyWith({
    ChatInboxStatus? status,
    List<ChatConversation>? conversations,
    Map<String, ChatInboxPreview>? previews,
    String? selectedId,
    List<ChatMessage>? messages,
    bool? messagesLoading,
    bool? hasEarlierMessages,
    bool? earlierLoading,
  }) => ChatInboxState(
    status: status ?? this.status,
    conversations: conversations ?? this.conversations,
    previews: previews ?? this.previews,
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
    previews,
    selectedId,
    messages,
    messagesLoading,
    hasEarlierMessages,
    earlierLoading,
  ];
}
