import 'package:dio/dio.dart';
import '../security/secure_storage_service.dart';

/// Attaches `Authorization: Bearer <token>` when a session exists.
/// Runs first in the chain so every downstream interceptor (and the server)
/// sees an authenticated request. Missing token = anonymous request, never an
/// error — public endpoints (catalog pull) must work without login.
class AuthInterceptor extends Interceptor {
  final SecureStorageService _storage;

  AuthInterceptor(this._storage);

  @override
  void onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    final token = await _storage.token();
    if (token != null && token.isNotEmpty) {
      options.headers['Authorization'] = 'Bearer $token';
    }
    handler.next(options);
  }
}
