import 'package:adawy_auth/adawy_auth.dart';
import 'package:adawy_core/adawy_core.dart';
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
        //
        // AUDIT 2026-10-04b #3 (gateway half): the hand-synced
        // 'auth.network_fallback' literal that used to live here 3x is
        // GONE — the failure passes through UNREWRAPPED. Boundary finding:
        // the string does not cross a contract — adawy_auth's
        // AuthRepository (auth_repository.dart:179) emits it as the
        // diagnostic-only message ALONGSIDE the typed code, and
        // AuthFailure.message is documented "never rendered"; the typed
        // AuthErrorCode channel is the public contract and is already set.
        // No test asserts the message (codes only). The demo-gate branch
        // below now derives its diagnostic message from the code channel.
        if (f.code == AuthErrorCode.networkFallback) {
          AdawyLog.warning(
            'code=${AuthErrorCode.networkFallback.name} — backend trouble '
            'fell through to the offline demo gate',
            context: 'group.chat_auth_gateway',
          );
        }
        return Left(f);
      },
      (_) async {
        // P3 (PM-granted seam edit, 2026-10-07): the shared repository now
        // holds the session in MEMORY until the local gate passes. group_app
        // is deliberately gate-less (customers do NOT pass the 4-layer gate
        // — G5), so THIS seam is where its gate completes: commit the
        // pending session before the disk check, keeping the password-only
        // sign-in contract byte-identical to pre-P3 behavior.
        await _repository.commitPendingSession();
        if (!await _repository.hasRealSession()) {
          AdawyLog.warning(
            'code=${AuthErrorCode.networkFallback.name} — login returned OK '
            'but no real Supabase session landed (demo gate)',
            context: 'group.chat_auth_gateway',
          );
          return Left(
            AuthFailure(
              AuthErrorCode.networkFallback.name,
              code: AuthErrorCode.networkFallback,
            ),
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
