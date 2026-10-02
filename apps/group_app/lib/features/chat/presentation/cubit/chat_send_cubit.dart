import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../data/chat_cache.dart';
import '../../data/chat_tables.dart';

/// One send attempt's outcome. The real transport (backend wiring task)
/// returns this verdict; the MockChatSendGateway fake (test/fakes/) scripts
/// it for the demo and tests. Mirror of the gateway boundary the auth path
/// uses (ChatAuthGateway).
///
/// [clientMessageId] is the idempotency key the transport generated for
/// THIS attempt (null = the transport did not surface it) — the hook the
/// post-send reconcile marks the cache row by (see ChatSendCubit).
sealed class ChatSendVerdict {
  final String? clientMessageId;

  const ChatSendVerdict({this.clientMessageId});
}

class ChatSendSent extends ChatSendVerdict {
  const ChatSendSent({super.clientMessageId});
}

class ChatSendFailed extends ChatSendVerdict {
  const ChatSendFailed({super.clientMessageId});
}

/// Transport boundary for the customer send path. The real implementation
/// (SupabaseChatSendGateway in chat_send_transport.dart, DI as the
/// composer's default) ships with the wire task — this stays an interface
/// only; no network lives here.
abstract class ChatSendGateway {
  Future<ChatSendVerdict> send(String conversationId, String text);
}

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

/// Customer SEND path (G4b): sending -> sent/error. NO optimistic local
/// echo — the sent message appears through the existing realtime feed
/// ([ChatInboxCubit.watchThread] refresh), exactly like every other
/// participant's messages.
///
/// SEND-STATUS DESIGN (G4b-SEND-STATUS): POST-SEND RECONCILE, feed
/// authoritative. After a verdict the cubit best-effort flips the cached
/// row keyed by [ChatSendVerdict.clientMessageId] (Failed -> failed, Sent
/// -> sent) — never writing a placeholder row. The race with the realtime
/// insert is resolved BY POLICY: an unlanded row makes
/// [ChatCache.markSendStatus] silently no-op, which is correct — the
/// incoming realtime insert records `sent` itself, so an unmarked sent is
/// self-healing; a failed mark on an already-landed row (timeout-but-
/// delivered) records the client verdict while the server row stays the
/// delivery truth (a retry dedups on the same key). [cache] is optional —
/// without it the flow is exactly the pre-task one.
class ChatSendCubit extends Cubit<ChatSendState> {
  final ChatSendGateway _gateway;

  /// Optional reconcile target — null (today's composer wiring) keeps the
  /// flow exactly as before the reconcile design.
  final ChatCache? cache;

  ChatSendCubit(this._gateway, {this.cache}) : super(const ChatSendState());

  Future<void> send({
    required String conversationId,
    required String text,
  }) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty || state.status == ComposerSendStatus.sending) return;
    emit(state.copyWith(status: ComposerSendStatus.sending));
    try {
      final verdict = await _gateway.send(conversationId, trimmed);
      if (isClosed) return;
      emit(
        state.copyWith(
          status: verdict is ChatSendSent
              ? ComposerSendStatus.sent
              : ComposerSendStatus.failure,
        ),
      );
      await _reconcile(verdict);
    } catch (_) {
      // Any transport throw collapses into the single failure state — the UI
      // surfaces one generic message (groupChatSendError), never internals.
      if (isClosed) return;
      emit(state.copyWith(status: ComposerSendStatus.failure));
    }
  }

  /// Best-effort cache reconcile — see the class doc. Never throws and
  /// never delays the UI state (the verdict is emitted first).
  Future<void> _reconcile(ChatSendVerdict verdict) async {
    final mark = cache;
    final id = verdict.clientMessageId;
    if (mark == null || id == null) return;
    try {
      await mark.markSendStatus(
        clientMessageId: id,
        status: verdict is ChatSendSent
            ? ChatSendStatus.sent
            : ChatSendStatus.failed,
      );
    } catch (_) {
      // Bookkeeping only — a cache hiccup never rewrites a shown verdict.
    }
  }

  /// Consumed by the UI after surfacing sent/error, so the next send
  /// starts from a clean idle state.
  void reset() => emit(state.copyWith(status: ComposerSendStatus.idle));
}
