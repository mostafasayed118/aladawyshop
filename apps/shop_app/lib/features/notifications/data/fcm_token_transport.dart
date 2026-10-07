import 'package:dio/dio.dart';

/// FCM device-token transport (2C-2) — the two 2C-1 SECURITY DEFINER RPCs
/// (`20261007000004_fcm_tokens.sql`): `register_fcm_token(p_token,
/// p_company_id, p_platform, p_app)` (upsert on token PK) and
/// `unregister_fcm_token(p_token)` (own-row delete). `user_id` is
/// re-asserted SERVER-SIDE inside both — the client can never touch
/// someone else's row.
///
/// 2C-4: register carries an OPTIONAL `locale` (default 'en') — the
/// per-device tray-title language read by send-push (5-arg canonical RPC,
/// 20261007000008). Optional so callers unaware of the column keep
/// compiling; the server's own default is 'en' either way.
///
/// Same seam posture as `DioNotificationsTransport`: the member JWT + anon
/// key ride the headers, the shared Dio factory carries the base URL, and
/// the RPC paths are injected by the composition root. The paths live HERE
/// as constants only because `ShopEndpoints` is outside this task's
/// ownership scope — injection.dart is their only consumer.
abstract class FcmTokenTransport {
  /// `register_fcm_token` — void RPC; any 2xx is success (204 expected).
  /// Throws [FcmTokenTransportException] on failure — the service's
  /// register is best-effort, never fatal to the session. [locale] is
  /// OPTIONAL (default 'en') — the 2C-4 per-device tray-title language.
  Future<void> register({
    required String token,
    required String jwt,
    required String companyId,
    required String platform,
    required String app,
    String locale = 'en',
  });

  /// `unregister_fcm_token` — own-row delete. Best-effort on sign-out.
  Future<void> unregister({required String token, required String jwt});
}

/// The 2C-1 RPC paths (verbatim from the migration; see the class doc for
/// why they are not on `ShopEndpoints`).
abstract final class FcmRpcPaths {
  static const register = '/rest/v1/rpc/register_fcm_token';
  static const unregister = '/rest/v1/rpc/unregister_fcm_token';
}

/// A register/unregister attempt failed — status code when the server
/// answered, the DioException type name otherwise (offline / timeout).
/// Never surfaced to the user; the service logs the code only.
class FcmTokenTransportException implements Exception {
  final String message;
  const FcmTokenTransportException(this.message);
  @override
  String toString() => 'FcmTokenTransportException: $message';
}

/// Direct PostgREST transport over the shared Dio (same header discipline
/// as every shop transport: `apikey` + `Authorization: Bearer <member JWT>`;
/// the shared factory already carries `X-Company-ID`/`apikey` bases).
class DioFcmTokenTransport implements FcmTokenTransport {
  final Dio dio;

  /// Supabase publishable/anon key — the gateway rejects requests without
  /// it; RLS + the RPC grants are the actual gate.
  final String anonKey;

  DioFcmTokenTransport({required this.dio, required this.anonKey});

  @override
  Future<void> register({
    required String token,
    required String jwt,
    required String companyId,
    required String platform,
    required String app,
    String locale = 'en',
  }) async {
    try {
      await dio.post<Object>(
        FcmRpcPaths.register,
        data: <String, Object?>{
          'p_token': token,
          'p_company_id': companyId,
          'p_platform': platform,
          'p_app': app,
          'p_locale': locale,
        },
        options: Options(
          headers: <String, Object?>{
            'Authorization': 'Bearer $jwt',
            'apikey': anonKey,
          },
        ),
      );
    } on DioException catch (e) {
      throw _wrap(e);
    }
  }

  @override
  Future<void> unregister({required String token, required String jwt}) async {
    try {
      await dio.post<Object>(
        FcmRpcPaths.unregister,
        data: <String, Object?>{'p_token': token},
        options: Options(
          headers: <String, Object?>{
            'Authorization': 'Bearer $jwt',
            'apikey': anonKey,
          },
        ),
      );
    } on DioException catch (e) {
      throw _wrap(e);
    }
  }

  FcmTokenTransportException _wrap(DioException e) {
    final status = e.response?.statusCode;
    return FcmTokenTransportException(
      status == null ? 'network: ${e.type.name}' : 'HTTP $status',
    );
  }
}
