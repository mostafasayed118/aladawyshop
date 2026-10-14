import 'dart:async';

import 'package:adawy_auth/src/auth_repository.dart';
import 'package:adawy_core/adawy_core.dart';
import 'package:dartz/dartz.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'auth_state.dart';

export 'auth_state.dart';

/// Multi-layer gate: password → 2FA OTP → pattern → passkey/biometric.
/// Every layer backed by flutter_secure_storage. Layer order is fixed:
/// each step only advances from its own predecessor state.
class AuthCubit extends Cubit<AuthState> {
  final AuthRepository repo;
  final SecureStorageService store;

  /// AUTH-CYCLE G1: the boot seed is `restoring: true`  the router (next
  /// task) holds redirects until [restore] decides. `const AuthState()`
  /// (restoring: false) stays the FINAL signed-out state: logout emits it.
  AuthCubit(this.repo, this.store) : super(const AuthState(restoring: true));

  /// AUTH-CYCLE G1 boot restore: called ONCE at app boot (fire-and-forget —
  /// the cubit is emitted-to, not awaited). ONLY a real Supabase session
  /// (`isSupabaseSession` + a non-empty token) emits `authenticated` with the
  /// SAME shape the passkey success emits (message/code null)  demo-gate
  /// sessions are per-boot flows, never restored. Anything else  including
  /// a THROWN storage read (tests / no platform channels)  emits the
  /// signed-out initial state: fail closed. `restoring` flips false in BOTH
  /// endings, and the binding lesson (8a90898) holds: every read here is
  /// awaited into a local BEFORE the emit  no re-read races a mutation.
  Future<void> restore() async {
    try {
      final isReal = await store.isSupabaseSession();
      final token = isReal ? await store.token() : null;
      if (isReal && token != null && token.isNotEmpty) {
        emit(
          state.copyWith(
            status: AuthStatus.authenticated,
            message: null,
            code: null,
            restoring: false,
          ),
        );
      } else {
        emit(const AuthState());
      }
    } catch (_) {
      emit(const AuthState());
    }
  }

  Future<void> login(String email, String pass) async {
    // Loading RETAINS stale diagnostics by design  pages render them only
    // under AuthStatus.error, and the fold below overwrites or clears.
    emit(state.copyWith(status: AuthStatus.loading));
    final r = await repo.login(email, pass);
    // E9 house F2 guard (same pattern as checkPasskeySupport/signInWithPasskey):
    // the page can close across the await; a closed cubit must never emit.
    if (isClosed) return;
    r.fold(
      (f) => emit(
        state.copyWith(
          status: AuthStatus.error,
          message: f.message,
          code: f.code,
        ),
      ),
      // Success transition: explicit clear (the old wipe was intended here).
      (_) => emit(
        state.copyWith(
          status: AuthStatus.otpRequired,
          message: null,
          code: null,
        ),
      ),
    );
  }

  Future<void> verifyOtp(String code) async {
    emit(state.copyWith(status: AuthStatus.loading));
    final r = await repo.verifyOtp(code);
    // E9 house F2 guard (same pattern as checkPasskeySupport/signInWithPasskey):
    // the page can close across the await; a closed cubit must never emit.
    if (isClosed) return;
    await r.fold(
      (f) async => emit(
        state.copyWith(
          status: AuthStatus.error,
          message: f.message,
          code: f.code,
        ),
      ),
      (_) async {
        // Success transitions: explicit clear (intended wipe).
        final hasPattern = await store.hasPattern();
        // Same guard after the hasPattern read: both terminal emits sit
        // behind this boundary; a closed cubit must never emit.
        if (isClosed) return;
        if (hasPattern) {
          emit(
            state.copyWith(
              status: AuthStatus.patternRequired,
              message: null,
              code: null,
            ),
          );
        } else {
          emit(
            state.copyWith(
              status: AuthStatus.patternSetup,
              message: null,
              code: null,
            ),
          );
        }
      },
    );
  }

  Future<void> savePattern(List<int> p) async {
    if (p.length < 4) {
      // D3: was hardcoded Arabic  now a stable code the page localizes.
      emit(
        state.copyWith(
          status: AuthStatus.error,
          message: 'auth.pattern_too_short',
          code: AuthErrorCode.patternTooShort,
        ),
      );
      return;
    }
    await store.savePattern(p);
    // Success after the too-short error above: explicit clear (intended wipe).
    emit(
      state.copyWith(
        status: AuthStatus.biometricRequired,
        message: null,
        code: null,
      ),
    );
  }

  /// E5 attempt limit: mirrors the OTP guard (5 consecutive wrong patterns
  /// → 5-minute lockout, per-install counter in secure storage). Reuses the
  /// existing patternWrong code (frozen l10n: no new strings) — the lockout
  /// rejects even the correct pattern until the cooldown elapses.
  static const _patternMaxAttempts = 5;
  static const _patternLockout = Duration(minutes: 5);

  Future<void> verifyPattern(List<int> p) async {
    final lockedUntil = await store.patternLockedUntil();
    if (lockedUntil != null) {
      if (DateTime.now().isBefore(lockedUntil)) {
        // Locked: fail closed without touching the KDF, same error shape.
        emit(
          state.copyWith(
            status: AuthStatus.error,
            message: 'auth.pattern_wrong',
            code: AuthErrorCode.patternWrong,
          ),
        );
        emit(state.copyWith(status: AuthStatus.patternRequired));
        return;
      }
      await store.resetPatternGuard();
    }
    final ok = await store.verifyPattern(p);
    if (ok) {
      await store.resetPatternGuard();
      // Success transition: explicit clear (intended wipe).
      emit(
        state.copyWith(
          status: AuthStatus.biometricRequired,
          message: null,
          code: null,
        ),
      );
    } else {
      final fails = await store.incrementPatternFailCount();
      if (fails >= _patternMaxAttempts) {
        await store.setPatternLockedUntil(DateTime.now().add(_patternLockout));
      }
      // D4: was a hardcoded bilingual literal  now a stable code.
      emit(
        state.copyWith(
          status: AuthStatus.error,
          message: 'auth.pattern_wrong',
          code: AuthErrorCode.patternWrong,
        ),
      );
      // Re-arm to patternRequired RETAINS the error diagnostics (preserve
      // default). The old bare copyWith wiped them here as a SIDE EFFECT,
      // not intent  pages render diagnostics only under AuthStatus.error.
      emit(state.copyWith(status: AuthStatus.patternRequired));
    }
  }

  // IMP-3: pass-through of the localized OS biometric prompt (null ->
  // repository keeps its AuthConfig default). BiometricPage passes
  // str.biometricReason; every other caller's behavior is unchanged.
  Future<void> useBiometrics({String? biometricReason}) async {
    final can = await repo.canUseBiometrics();
    if (!can) {
      await store.setBio(false);
      // P3: the whole gate passed  persist the held session BEFORE the
      // authenticated emit (token on disk before the UI/sync layer moves).
      await repo.commitPendingSession();
      // Success transition: explicit clear (intended wipe).
      emit(
        state.copyWith(
          status: AuthStatus.authenticated,
          message: null,
          code: null,
        ),
      );
      return;
    }
    final r = await repo.authenticateWithBiometrics(
      biometricReason: biometricReason,
    );
    // CQ-05: await the fold  the right branch is async, and without await
    // the authenticated emit raced the caller (flaky biometric tests).
    await r.fold(
      (f) async => emit(
        state.copyWith(
          status: AuthStatus.error,
          message: f.message,
          code: f.code,
        ),
      ),
      (_) async {
        await store.setBio(true);
        // P3: the whole gate passed  persist the held session BEFORE the
        // authenticated emit.
        await repo.commitPendingSession();
        // Success transition: explicit clear (intended wipe).
        emit(
          state.copyWith(
            status: AuthStatus.authenticated,
            message: null,
            code: null,
          ),
        );
      },
    );
  }

  Future<void> skipBiometrics() async {
    // P3: the whole gate passed — persist the held session BEFORE the
    // authenticated emit (token on disk before the UI/sync layer moves).
    await repo.commitPendingSession();
    emit(
      // Success transition: explicit clear (intended wipe).
      state.copyWith(
        status: AuthStatus.authenticated,
        message: null,
        code: null,
      ),
    );
  }

  Future<void> logout() async {
    // P3: an abandoned gate leaves NO token on disk  drop the held session
    // with everything else.
    repo.discardPendingSession();
    // ACCOUNT-FULL fix: the token is read BEFORE the wipe and HANDED to the
    // revoke  signOutServer never touches storage, so the racing clear can
    // no longer starve it. Still fire-and-forget: clear + emit stay
    // byte-identical and never blocked by the network.
    final token = await store.token();
    unawaited(repo.signOutServer(token: token));
    await store.clear();
    emit(const AuthState());
  }

  /// DELETE-ACCT-1 (2026-10-14): server-side account deletion. The SERVER
  /// confirms FIRST  the local session is wiped ONLY on Right. On Left the
  /// session is KEPT: the emit carries the failure diagnostics with the
  /// status PRESERVED (omitted copyWith params keep them) because an
  /// AuthStatus.error emit provably redirects the still-authenticated user
  /// to /login through gateRedirect (it reads status, not storage), which
  /// would fake a sign-out the store never made. Success is the EXACT
  /// logout ending: clear, then the final signed-out state.
  Future<Either<AuthFailure, void>> deleteAccount() async {
    // TOKEN-IN-HAND: the live token is read before any wipe  unlike
    // logout's fire-and-forget revoke, the delete call completes BEFORE the
    // store is touched, so there is no race, but the same read-before
    // discipline keeps the shape symmetric.
    final token = await store.token();
    final r = await repo.deleteAccountServer(token: token);
    final failure = r.fold((f) => f, (_) => null);
    if (failure != null) {
      // FIX-3 house guard: a close mid-flow must never emit  but the Left
      // is still returned to the caller (the dialog owns the retry UX).
      if (!isClosed) {
        emit(state.copyWith(message: failure.message, code: failure.code));
      }
      return r;
    }
    // Server confirmed  the wipe is now safe (byte-identical logout ending).
    await store.clear();
    if (isClosed) return r;
    emit(const AuthState());
    return r;
  }

  /// PASSKEY-AUTH: probes the device seam ONCE (LoginPage initState). The
  /// seam is optional-injected, so the support read wraps the same null-safe
  /// expression the repository surface would  no seam (test/demo
  /// compositions) or a failed probe = unsupported, and the login page's
  /// passkey entry never renders (frozen harnesses see no new button).
  Future<void> checkPasskeySupport() async {
    final supported =
        await (repo.passkeys?.isSupported() ?? Future.value(false));
    // E9: house F2 guard (PasskeysCubit) — the page can close across the
    // await boundary; a closed cubit must never emit.
    if (isClosed) return;
    emit(state.copyWith(passkeySupported: supported));
  }

  /// PASSKEY-AUTH sign-in: the repository runs the full ceremony and lands
  /// the session DIRECTLY (`saveSupabaseSession` + `setOtpVerified(true)` —
  /// the owner-ratified gate bypass: the WebAuthn ceremony performs the user
  /// verification), so success maps straight to [AuthStatus.authenticated]
  /// with the intended wipe. A failure  including a user-cancelled
  /// ceremony, deliberately mapped to [AuthErrorCode.passkeyCancelled] —
  /// is the existing error-state shape, localized by the page's authError
  /// mapping. Never a crash. [passkeyInFlight] gates the button in BOTH ends.
  Future<void> signInWithPasskey() async {
    emit(state.copyWith(passkeyInFlight: true));
    final r = await repo.signInWithPasskey();
    // E9: same F2 guard before the terminal emit — a close mid-ceremony
    // is a silent no-op, never a StateError from emitting after close.
    if (isClosed) return;
    r.fold(
      (f) => emit(
        state.copyWith(
          status: AuthStatus.error,
          message: f.message,
          code: f.code,
          passkeyInFlight: false,
        ),
      ),
      (_) => emit(
        state.copyWith(
          status: AuthStatus.authenticated,
          message: null,
          code: null,
          passkeyInFlight: false,
        ),
      ),
    );
  }
}
