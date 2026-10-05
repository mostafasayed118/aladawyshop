import 'package:equatable/equatable.dart';

/// The COMPOSER's send status (N-1 rename — was ChatSendStatus, which
/// collided with the drift column enum of the same name in chat_tables.dart
/// and forced an import alias). UI state only; the cached row's status
/// remains the drift ChatSendStatus.
enum ComposerSendStatus { idle, sending, sent, failure }

class ChatSendState extends Equatable {
  final ComposerSendStatus status;

  const ChatSendState({this.status = ComposerSendStatus.idle});

  ChatSendState copyWith({ComposerSendStatus? status}) =>
      ChatSendState(status: status ?? this.status);

  @override
  List<Object?> get props => [status];
}
