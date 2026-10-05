import 'package:equatable/equatable.dart';

import '../../data/chat_database.dart';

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
