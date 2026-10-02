import 'package:dio/dio.dart';
import 'package:uuid/uuid.dart';

import '../../auth/data/chat_auth_boundary.dart';
import '../presentation/cubit/chat_send_cubit.dart';

/// Real chat-send transport (G4b-WIRE): POSTs the deployed `chat-send` Edge
/// Function (verify_jwt=true) with the signed-in chat account's access token
/// from [ChatAuthBoundary] — the same boundary the realtime feed rides on.
///
/// PM-probed contract: `POST {conversation_id, body: 1..2000,
/// client_message_id?}` → 200 `{id, server_updated_at}` | 401 | 422
/// invalid_text | 403 not_a_member/conversation_closed | 429. The message
/// field is `body` — never `text`.
///
/// Every failure collapses into [ChatSendFailed]: non-2xx (Dio raises for
/// them), transport throws, and a signed-out boundary (fails fast with zero
/// HTTP traffic). The composer surfaces ONE generic message
/// (groupChatSendError) — conversation_closed/rate_limited have no distinct
/// l10n getters today, and no new strings ship in this task. The explicit
/// Authorization header is belt-and-braces alongside the shared Dio's
/// AuthInterceptor (same secure-storage token, so they always agree).
class SupabaseChatSendGateway implements ChatSendGateway {
  final Dio dio;
  final String anonKey;
  final ChatAuthBoundary authBoundary;

  SupabaseChatSendGateway({
    required this.dio,
    required this.anonKey,
    required this.authBoundary,
  });

  /// Relative like the staff repo's `/rest/v1/...` — the shared Dio's
  /// baseUrl is the project root.
  static const _endpoint = '/functions/v1/chat-send';

  static const _uuid = Uuid();

  @override
  Future<ChatSendVerdict> send(String conversationId, String text) async {
    final token = await authBoundary.accessToken();
    if (token == null || token.isEmpty) return const ChatSendFailed();
    try {
      await dio.post<Object>(
        _endpoint,
        data: {
          'conversation_id': conversationId,
          'body': text,
          // Idempotency key: a lost response followed by a user retry dedups
          // server-side (unique partial index on client_message_id).
          'client_message_id': _uuid.v4(),
        },
        options: Options(
          headers: {
            'apikey': anonKey,
            'Authorization': 'Bearer $token',
            'Content-Type': 'application/json',
          },
        ),
      );
      return const ChatSendSent();
    } catch (_) {
      // 4xx/5xx (Dio raises) + any transport failure = the single failed
      // verdict; internals never leak past this boundary.
      return const ChatSendFailed();
    }
  }
}
