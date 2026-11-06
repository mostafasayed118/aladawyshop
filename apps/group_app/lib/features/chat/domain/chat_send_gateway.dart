/// Customer send-path domain boundary (moved out of the presentation
/// cubit so the data layer never depends on presentation layer:
/// clean-architecture dependency rule, audit 2026-11-06).
///
/// The cubit re-exports this file, so existing imports from
/// `chat_send_cubit.dart` keep working unchanged.
library;

/// One send attempt's outcome. The real transport (backend wiring task)
/// returns this verdict; the MockChatSendGateway fake (test/fakes/) scripts
/// it for the demo and tests. Mirror of the gateway boundary the auth path
/// uses (ChatAuthGateway).
///
/// [clientMessageId] is the idempotency key the transport generated for
/// THIS attempt (null = the transport did not surface it)  the hook the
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
/// composer's default) ships with the wire task  this stays an interface
/// only; no network lives here.
abstract class ChatSendGateway {
  Future<ChatSendVerdict> send(String conversationId, String text);
}
