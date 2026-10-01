import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// One send attempt's outcome. The real transport (backend wiring task)
/// returns this verdict; [MockChatSendGateway] scripts it for the demo and
/// tests. Mirror of the gateway boundary the auth path uses
/// (ChatAuthGateway).
sealed class ChatSendVerdict {
  const ChatSendVerdict();
}

class ChatSendSent extends ChatSendVerdict {
  const ChatSendSent();
}

class ChatSendFailed extends ChatSendVerdict {
  const ChatSendFailed();
}

/// Transport boundary for the customer send path. The real implementation
/// (Supabase edge function) ships in a SEPARATE parallel task — this stays
/// an interface + fake only; no network lives here.
abstract class ChatSendGateway {
  Future<ChatSendVerdict> send(String conversationId, String text);
}

/// Mock-first fake: simulates the network round-trip (300ms) and returns
/// the VERDICTS QUEUED at construction, in order (default: always sent).
/// The backend session's real gateway will implement [ChatSendGateway]
/// directly and drop in here without touching the cubit or composer.
class MockChatSendGateway implements ChatSendGateway {
  final List<ChatSendVerdict> verdicts;
  int _cursor = 0;

  MockChatSendGateway({this.verdicts = const []});

  @override
  Future<ChatSendVerdict> send(String conversationId, String text) async {
    await Future<void>.delayed(const Duration(milliseconds: 300));
    if (_cursor < verdicts.length) return verdicts[_cursor++];
    return const ChatSendSent();
  }
}

enum ChatSendStatus { idle, sending, sent, error }

class ChatSendState extends Equatable {
  final ChatSendStatus status;

  const ChatSendState({this.status = ChatSendStatus.idle});

  ChatSendState copyWith(ChatSendStatus? status) =>
      ChatSendState(status: status ?? this.status);

  @override
  List<Object?> get props => [status];
}

/// Customer SEND path (G4b): sending -> sent/error. NO optimistic local
/// echo — the sent message appears through the existing realtime feed
/// ([ChatInboxCubit.watchThread] refresh), exactly like every other
/// participant's messages.
class ChatSendCubit extends Cubit<ChatSendState> {
  final ChatSendGateway _gateway;

  ChatSendCubit(this._gateway) : super(const ChatSendState());

  Future<void> send({
    required String conversationId,
    required String text,
  }) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty || state.status == ChatSendStatus.sending) return;
    emit(state.copyWith(ChatSendStatus.sending));
    try {
      final verdict = await _gateway.send(conversationId, trimmed);
      if (isClosed) return;
      emit(state.copyWith(
        verdict is ChatSendSent ? ChatSendStatus.sent : ChatSendStatus.error,
      ));
    } catch (_) {
      // Any transport throw collapses into the single error state — the UI
      // surfaces one generic message (groupChatSendError), never internals.
      if (isClosed) return;
      emit(state.copyWith(ChatSendStatus.error));
    }
  }

  /// Consumed by the UI after surfacing sent/error, so the next send
  /// starts from a clean idle state.
  void reset() => emit(state.copyWith(ChatSendStatus.idle));
}
