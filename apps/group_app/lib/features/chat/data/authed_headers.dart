import '../../auth/data/chat_auth_boundary.dart';

/// Shared auth headers for the chat transports (G-2): the edge function and
/// the PostgREST PATCH ride the same trio — the public anon key + the
/// caller's bearer token. The explicit Authorization header is
/// belt-and-braces alongside the shared Dio's AuthInterceptor (same
/// secure-storage token, so they always agree).
Map<String, String> authedHeaders(String anonKey, String token) => {
  'apikey': anonKey,
  'Authorization': 'Bearer $token',
  'Content-Type': 'application/json',
};

/// The shared signed-out guard (G-2): resolves the boundary's access token
/// and returns the auth headers — or NULL when no usable token exists, so
/// the caller fails fast with ZERO HTTP traffic.
Future<Map<String, String>?> authedHeadersFor(
  ChatAuthBoundary boundary,
  String anonKey,
) async {
  final token = await boundary.accessToken();
  if (token == null || token.isEmpty) return null;
  return authedHeaders(anonKey, token);
}
