import 'package:dio/dio.dart';

/// WHY an enum, not a message: backend error text never crosses to the UI
/// (S-7 discipline) — the caller localizes a stable code. Print's remote
/// quote repository is the first consumer; pack's single-failure repos can
/// adopt the same mapper later.
enum EdgeSubmitErrorCode {
  /// No response at all (connection error/timeout) — the request may not
  /// have reached the server.
  network,

  /// The server deliberately rejected the payload (422: validation or
  /// honeypot). Only reachable from a stale build against newer server
  /// rules — the client gate prevents it in the happy path.
  rejected,

  /// Per-IP rate limit hit (429) — user-actionable: wait and retry.
  rateLimited,

  /// Everything else: 5xx, malformed body, missing reference key —
  /// server-side trouble, retry may or may not help.
  server,
}

/// Maps a repository-boundary throw to its stable code.
///
/// Order matters: explicit statuses first (422/429 are rejection-class even
/// when the exception type is transport-ish), then the no-response /
/// connection family → [EdgeSubmitErrorCode.network], everything else →
/// [EdgeSubmitErrorCode.server] (5xx, FormatException from a malformed
/// body, any non-Dio throw).
EdgeSubmitErrorCode edgeSubmitErrorCode(Object error) {
  if (error is DioException) {
    final status = error.response?.statusCode;
    if (status == 422) return EdgeSubmitErrorCode.rejected;
    if (status == 429) return EdgeSubmitErrorCode.rateLimited;
    final connectionish =
        error.type == DioExceptionType.connectionError ||
        error.type == DioExceptionType.connectionTimeout ||
        error.type == DioExceptionType.sendTimeout ||
        error.type == DioExceptionType.receiveTimeout;
    if (error.response == null || connectionish) {
      return EdgeSubmitErrorCode.network;
    }
  }
  return EdgeSubmitErrorCode.server;
}
