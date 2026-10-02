import 'package:adawy_auth/adawy_auth.dart';
import 'package:dartz/dartz.dart';

import 'chat_auth_boundary.dart';

/// The seam [ChatAuthCubit] drives — faked in tests; the production impl wraps
/// the SHARED `adawy_auth` AuthRepository (login + signUp — governance: this
/// is the package's second consumer app) plus the app-local session boundary
/// (restore / sign-out / token, pack Task-5.7 precedent).
abstract class ChatAuthGateway {
  /// Returns the signed-in identity, or Right(null) when the shared
  /// repository fell back to its offline demo gate (customers must never land
  /// there — mapped to a network error below).
  Future<Either<AuthFailure, ChatIdentity?>> login({
    required String email,
    required String password,
  });

  Future<Either<AuthFailure, SignUpOutcome>> signUp({
    required String email,
    required String password,
    required String displayName,
  });

  Future<ChatIdentity?> restore();

  Future<void> signOut();

  Future<String?> accessToken();
}

class AuthRepositoryChatAuthGateway implements ChatAuthGateway {
  final AuthRepository _repository;
  final ChatAuthBoundary _boundary;

  AuthRepositoryChatAuthGateway({
    required AuthRepository sharedRepository,
    required ChatAuthBoundary sessionBoundary,
  }) : _repository = sharedRepository,
       _boundary = sessionBoundary;

  static const _networkCodeToken = 'auth.network_fallback';

  @override
  Future<Either<AuthFailure, ChatIdentity?>> login({
    required String email,
    required String password,
  }) async {
    final r = await _repository.login(email, password);
    return await r.fold(
      (f) async {
        // The shared repo's only non-credential fallthrough is the offline
        // demo gate (network/server trouble -> demo gate -> always rejected):
        // it surfaces as AuthErrorCode.networkFallback since S-7. Chat
        // customers get that code back on a token-carrying failure — never
        // user text, never demo credentials.
        if (f.code == AuthErrorCode.networkFallback) {
          return Left(
            AuthFailure(_networkCodeToken, code: AuthErrorCode.networkFallback),
          );
        }
        return Left(f);
      },
      (_) async {
        if (!await _repository.hasRealSession()) {
          return Left(
            AuthFailure(_networkCodeToken, code: AuthErrorCode.networkFallback),
          );
        }
        return Right(await _boundary.identity());
      },
    );
  }

  @override
  Future<Either<AuthFailure, SignUpOutcome>> signUp({
    required String email,
    required String password,
    required String displayName,
  }) => _repository.signUp(
    email: email,
    password: password,
    displayName: displayName,
  );

  @override
  Future<ChatIdentity?> restore() => _boundary.restore();

  @override
  Future<void> signOut() => _boundary.signOut();

  @override
  Future<String?> accessToken() => _boundary.accessToken();
}
