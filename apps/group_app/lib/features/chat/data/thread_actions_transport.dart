import 'package:dio/dio.dart';

import '../../auth/data/chat_auth_boundary.dart';
import '../presentation/cubit/thread_actions_cubit.dart';

/// Real staff thread-actions transport (G4b-STAFF-REAL): PATCHes the
/// conversation row over PostgREST under the signed-in staff account's
/// access token from [ChatAuthBoundary] — the server enforces the update
/// via `conversations_staff_update` (admin/manager only) + the messages
/// RLS, so a non-staff caller gets 403 and the UI surfaces the ONE generic
/// message (groupChatStaffActionError).
///
/// PM-verified contract: `PATCH /rest/v1/conversations?id=eq.<uuid>` with
/// `{assigned_to: <own uid>}` (assign) or `{status: 'closed'}` (close).
///
/// Every failure collapses into [ThreadActionsFailed]: non-2xx (Dio raises
/// for them), transport throws, and a signed-out boundary (fails fast with
/// zero HTTP traffic — same gate as the send transport). The queue view
/// surfaces ONE generic message (groupChatStaffActionError) and no new l10n
/// ships in this task. The explicit Authorization header is belt-and-braces
/// alongside the shared Dio's AuthInterceptor (same secure-storage token,
/// so they always agree).
class SupabaseThreadActionsGateway implements ThreadActionsGateway {
  final Dio dio;
  final String anonKey;
  final ChatAuthBoundary authBoundary;

  SupabaseThreadActionsGateway({
    required this.dio,
    required this.anonKey,
    required this.authBoundary,
  });

  /// Relative like the staff repo's `/rest/v1/...` — the shared Dio's
  /// baseUrl is the project root.
  static const _endpoint = '/rest/v1/conversations';

  @override
  Future<ThreadActionsVerdict> assignToMe(String conversationId) async {
    final token = await authBoundary.accessToken();
    if (token == null || token.isEmpty) return const ThreadActionsFailed();
    final identity = await authBoundary.identity();
    final uid = identity?.userId;
    if (uid == null || uid.isEmpty) return const ThreadActionsFailed();
    return _patch(conversationId, {'assigned_to': uid}, token);
  }

  @override
  Future<ThreadActionsVerdict> closeThread(String conversationId) async {
    final token = await authBoundary.accessToken();
    if (token == null || token.isEmpty) return const ThreadActionsFailed();
    return _patch(conversationId, const {'status': 'closed'}, token);
  }

  /// 2xx resolves → [ThreadActionsSent]; anything else — Dio raises for
  /// non-2xx statuses, the transport throws — collapses into
  /// [ThreadActionsFailed]. Internals never leak past this boundary.
  Future<ThreadActionsVerdict> _patch(
    String conversationId,
    Map<String, Object?> body,
    String token,
  ) async {
    try {
      await dio.patch<Object>(
        _endpoint,
        queryParameters: {'id': 'eq.$conversationId'},
        data: body,
        options: Options(
          headers: {
            'apikey': anonKey,
            'Authorization': 'Bearer $token',
            'Content-Type': 'application/json',
          },
        ),
      );
      return const ThreadActionsSent();
    } catch (_) {
      return const ThreadActionsFailed();
    }
  }
}
