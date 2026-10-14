import 'package:adawy_auth/src/auth_config.dart';
import 'package:adawy_auth/src/passkey/passkey_authenticator.dart';
import 'package:adawy_core/adawy_core.dart';
import 'package:dartz/dartz.dart';
import 'package:local_auth/local_auth.dart';

// ACCOUNT-FULL (2026-10-07): the account wrappers live in a part of this
// library (extension on AuthRepository) so the 500-line cap (house rule §4.8)
// stays honest  see auth_account_repository.dart.
part 'auth_account_repository.dart';

/// Result of a shared-repo sign-up: the project auto-confirms emails, so
/// either a session landed in secure storage already (`needsEmailConfirmation
/// == false`) or the user must check their inbox first.
class SignUpOutcome {
  final bool needsEmailConfirmation;

  /// True when a real session landed in secure storage right away
  /// (auto-confirm project). False = demo gate / nothing stored.
  final bool signedIn;
  const SignUpOutcome({
    required this.needsEmailConfirmation,
    this.signedIn = false,
  });
}

/// Stable, locale-agnostic auth error codes (TASK 34-S7). [AuthFailure.code]
/// carries one of these; pages map it to a localized AppStrings getter —
/// backend text and credentials never reach the UI.
enum AuthErrorCode {
  invalidCredentials,
  signupUnavailable,
  signupFailed,
  networkFallback,
  otpWrong,
  otpLocked,
  patternTooShort,
  patternWrong,
  biometricFailed,
  biometricUnsupported,
  // PASSKEY-AUTH (2026-10-07)  APPEND-ONLY: never reorder existing values
  // (they cross package/app boundaries as stable codes).
  passkeyUnsupported,
  passkeyCancelled,
  passkeyFailed,
  // ACCOUNT-FULL (2026-10-07)  APPEND-ONLY (stable codes cross package /
  // app boundaries): account/profile + passkey-management failures.
  accountUpdateFailed,
  accountLoadFailed,
  // AUTH-CYCLE G3/G2 (2026-10-08)  APPEND-ONLY: forgot-password (email OTP)
  // + the interceptor's dead-session UX (sessionExpired; the UI may not use
  // it yet  adding the code + mapping now is fine).
  otpSendFailed,
  otpInvalid,
  sessionExpired,
  // DELETE-ACCT-1 (2026-10-14) - APPEND-ONLY: server-side account deletion
  // failure (the shop danger-zone flow; append-only like every code above).
  accountDeleteFailed,
}

/// Typed auth error. [code] is the stable machine code the UI localizes;
/// [message] is a diagnostic-only token (never rendered by adawy_auth pages,
/// never carries backend text or credentials).
class AuthFailure {
  final AuthErrorCode? code;
  final String message;
  const AuthFailure(this.message, {this.code});
}

/// Repository pattern: real Supabase sign-in with a demo fallback.
///
/// Order of attempts on [login]:
///   1. [auth] (Supabase GoTrue password grant) when injected  this is the
///      ONLY path that yields a JWT the sync API will accept, because RLS
///      reads `auth.uid()` from a real token. On success the access token is
///      persisted in secure storage, where `AuthInterceptor` picks it up and
///      every sync call becomes authenticated.
///   2. the local [config] gate  keeps the app usable offline and in the
///      frozen demo, but stores an obviously-fake token, so any sync call
///      made with it is anonymous and RLS returns zero rows (by design).
class AuthRepository {
  final SecureStorageService store;
  final AuthConfig config;
  final LocalAuthentication bio;

  /// Real backend, when available. Null = demo-only build.
  final SupabaseAuthClient? auth;

  /// WebAuthn ceremony seam (PASSKEY-AUTH). Null = the passkey feature is
  /// absent from this build  [signInWithPasskey]/[registerPasskey] fail
  /// closed with `auth.passkey_unavailable` instead of touching channels.
  /// Optional + named so every pre-existing call site compiles unchanged.
  final PasskeyAuthenticator? passkeys;

  /// P3: the real session is held in MEMORY while the local gate (OTP ->
  /// pattern -> biometric) is still open  never on disk, so a phished
  /// password cannot mint a stored token that bypasses the gate.
  /// [commitPendingSession] persists it only when the whole gate passes;
  /// [discardPendingSession] drops it (logout). The demo gate persists its
  /// deliberately-anonymous token at login, by design.
  ({String accessToken, String refreshToken})? _pendingSupabaseSession;

  /// Persists the held session once the whole local gate has passed.
  /// No-op when nothing is pending.
  Future<void> commitPendingSession() async {
    final pending = _pendingSupabaseSession;
    if (pending == null) return;
    _pendingSupabaseSession = null;
    await store.saveSupabaseSession(
      accessToken: pending.accessToken,
      refreshToken: pending.refreshToken,
    );
  }

  /// Drops the held session without persisting it (logout / gate abandoned).
  void discardPendingSession() => _pendingSupabaseSession = null;

  // Dart forbids named params after an optional-positional group, so the
  // seam lands POSITIONAL-LAST (the plan's interface block grants exactly
  // this: "positional-last or named"). Appending at the end keeps every
  // existing call site compiling unchanged.
  AuthRepository(
    this.store,
    this.config, [
    LocalAuthentication? b,
    this.auth,
    this.passkeys,
  ]) : bio = b ?? LocalAuthentication();

  /// True when the last successful login produced a real Supabase session.
  /// The demo gate leaves this false; the UI/sync layer can use it to explain
  /// why a pull returned nothing.
  Future<bool> hasRealSession() => store.isSupabaseSession();

  /// Real sign-up (G4a chat customers). On success the session  when the
  /// project auto-confirms  is persisted exactly like [login], so a later
  /// [login]-style restore finds it. Email-confirmation projects return
  /// [SignUpOutcome.needsEmailConfirmation] with nothing stored.
  Future<Either<AuthFailure, SignUpOutcome>> signUp({
    required String email,
    required String password,
    required String displayName,
  }) async {
    final backend = auth;
    if (backend == null) {
      return const Left(
        AuthFailure(
          'auth.signup_unavailable',
          code: AuthErrorCode.signupUnavailable,
        ),
      );
    }
    try {
      final result = await backend.signUp(
        email: email,
        password: password,
        userData: {'display_name': displayName},
      );
      final session = result.session;
      if (session != null) {
        // E4: a stale held session (an older password grant still inside
        // the local gate) must not survive this direct persist — discard
        // it so a late gate completion cannot clobber the fresh session.
        discardPendingSession();
        await store.saveSupabaseSession(
          accessToken: session.accessToken,
          refreshToken: session.refreshToken,
        );
        await store.setOtpVerified(false);
      }
      return Right(
        SignUpOutcome(
          needsEmailConfirmation: result.needsEmailConfirmation,
          signedIn: session != null,
        ),
      );
    } on SupabaseAuthException catch (_) {
      // No backend passthrough: a stable code, localized by the page.
      return const Left(
        AuthFailure('auth.signup_failed', code: AuthErrorCode.signupFailed),
      );
    }
  }

  /// PASSKEY-AUTH sign-in: options → device ceremony → verify → FULL
  /// session. The WebAuthn ceremony performs the user verification (device
  /// biometric/PIN) and GoTrue verifies the signature, so the session is
  /// persisted DIRECTLY with `setOtpVerified(true)`  the local gate
  /// (OTP/pattern/biometric) is intentionally skipped for this grant
  /// (owner-ratified bypass, P3 semantics apply to the password grant only).
  Future<Either<AuthFailure, SupabaseSession>> signInWithPasskey() async {
    final backend = auth;
    final ceremony = passkeys;
    if (backend == null || ceremony == null) {
      return const Left(
        AuthFailure(
          'auth.passkey_unavailable',
          code: AuthErrorCode.passkeyFailed,
        ),
      );
    }
    try {
      final options = await backend.passkeyAuthenticationOptions();
      final assertion = await ceremony.authenticate(options);
      final session = await backend.passkeyVerifyAuthentication(
        challengeId: options.challengeId,
        credential: assertion.credential,
      );
      // E4: same stale-held-session discard as [signUp] — the passkey
      // grant persists directly, so a pending older gate must go first.
      discardPendingSession();
      await store.saveSupabaseSession(
        accessToken: session.accessToken,
        refreshToken: session.refreshToken,
      );
      await store.setOtpVerified(true);
      return Right(session);
    } catch (e) {
      return Left(_passkeyFailureFor(e));
    }
  }

  /// Registers a passkey for the CURRENT real session (settings surface).
  /// Reads the persisted access token; a demo/absent session fails closed
  /// (the GoTrue registration endpoints reject anything but a real JWT —
  /// anon/demo gets 401).
  Future<Either<AuthFailure, void>> registerPasskey() async {
    final backend = auth;
    final ceremony = passkeys;
    if (backend == null || ceremony == null) {
      return const Left(
        AuthFailure(
          'auth.passkey_unavailable',
          code: AuthErrorCode.passkeyFailed,
        ),
      );
    }
    final accessToken = await store.token();
    if (accessToken == null || accessToken.isEmpty) {
      return const Left(
        AuthFailure(
          'auth.passkey_no_session',
          code: AuthErrorCode.passkeyFailed,
        ),
      );
    }
    try {
      final options = await backend.passkeyRegistrationOptions(
        accessToken: accessToken,
      );
      final registration = await ceremony.register(options);
      await backend.passkeyVerifyRegistration(
        accessToken: accessToken,
        challengeId: options.challengeId,
        credential: registration.credential,
      );
      return const Right(null);
    } catch (e) {
      return Left(_passkeyFailureFor(e));
    }
  }

  /// Maps seam/backend failures of both passkey flows to stable codes —
  /// same discipline as the password grant: no backend/device text ever
  /// reaches the UI, tokens are for logs/diagnostics only.
  AuthFailure _passkeyFailureFor(Object e) {
    if (e is PasskeyCeremonyCancelled) {
      return const AuthFailure(
        'auth.passkey_cancelled',
        code: AuthErrorCode.passkeyCancelled,
      );
    }
    if (e is PasskeyUnavailable) {
      return const AuthFailure(
        'auth.passkey_unsupported',
        code: AuthErrorCode.passkeyUnsupported,
      );
    }
    // PasskeyCeremonyFailure + SupabaseAuthException (the GoTrue passkey
    // code stays in the exception's diagnostic message).
    return const AuthFailure(
      'auth.passkey_failed',
      code: AuthErrorCode.passkeyFailed,
    );
  }

  Future<Either<AuthFailure, String>> login(String email, String pass) async {
    final backend = auth;
    var backendTrouble = false;
    if (backend != null) {
      try {
        final session = await backend.signInWithPassword(
          email: email,
          password: pass,
        );
        // P3: hold in memory ONLY  the token reaches disk when the whole
        // local gate passes (commitPendingSession), never before.
        _pendingSupabaseSession = (
          accessToken: session.accessToken,
          refreshToken: session.refreshToken,
        );
        await store.setOtpVerified(false);
        return const Right('otp_required');
      } on SupabaseAuthException catch (e) {
        // A credential rejection is final  do not fall through to the demo
        // gate, or a wrong password would be silently accepted locally.
        // D1: no backend text, no hardcoded fallback  code only.
        if (e.statusCode == 400 || e.statusCode == 401 || e.statusCode == 422) {
          return const Left(
            AuthFailure(
              'auth.invalid_credentials',
              code: AuthErrorCode.invalidCredentials,
            ),
          );
        }
        // Network/server trouble: fall through to the offline demo gate.
        backendTrouble = true;
      }
    }
    return _demoLogin(email, pass, backendTrouble: backendTrouble);
  }

  Future<Either<AuthFailure, String>> _demoLogin(
    String email,
    String pass, {
    bool backendTrouble = false,
  }) async {
    await Future.delayed(const Duration(milliseconds: 700));
    // Fail closed on an empty (uninjected) config: a stock build carries no
    // demo credentials, so an empty-vs-empty match must NEVER open the
    // demo gate  fall through to the failure branches below with the
    // backendTrouble/networkFallback semantics untouched.
    final demoGateArmed =
        config.demoEmail.isNotEmpty && config.demoPassword.isNotEmpty;
    if (demoGateArmed &&
        email.trim() == config.demoEmail &&
        pass == config.demoPassword) {
      // DEMO token: NOT a JWT. Sync calls carrying it are anonymous.
      await store.saveSession(
        'demo_jwt_${DateTime.now().millisecondsSinceEpoch}',
      );
      await store.setOtpVerified(false);
      return const Right('otp_required');
    }
    // D2: the failure NEVER embeds demoEmail/demoPassword  the page
    // localizes the code; the login hint pill shows the demo credentials
    // when the app injects them.
    return Left(
      AuthFailure(
        backendTrouble ? 'auth.network_fallback' : 'auth.invalid_credentials',
        code: backendTrouble
            ? AuthErrorCode.networkFallback
            : AuthErrorCode.invalidCredentials,
      ),
    );
  }

  /// P3 attempt limit: after this many consecutive wrong OTP codes the layer
  /// locks for [_otpLockout] (per-install counter in secure storage).
  static const _otpMaxAttempts = 5;
  static const _otpLockout = Duration(minutes: 5);

  Future<Either<AuthFailure, bool>> verifyOtp(String code) async {
    // P3 attempt limit  fail closed: a live lock refuses every attempt
    // regardless of the code. An elapsed cooldown resets the guard so the
    // next window starts fresh.
    final lockedUntil = await store.otpLockedUntil();
    if (lockedUntil != null) {
      if (DateTime.now().isBefore(lockedUntil)) {
        return const Left(
          AuthFailure('auth.otp_locked', code: AuthErrorCode.otpLocked),
        );
      }
      await store.resetOtpGuard();
    }
    await Future.delayed(const Duration(milliseconds: 500));
    // Fail closed: an empty injected demoOtp must NEVER verify  an
    // empty-vs-empty match would pass the gate on a stock build.
    if (config.demoOtp.isNotEmpty &&
        _constantTimeEquals(code, config.demoOtp)) {
      await store.resetOtpGuard();
      await store.setOtpVerified(true);
      return const Right(true);
    }
    final fails = await store.incrementOtpFailCount();
    if (fails >= _otpMaxAttempts) {
      await store.setOtpLockedUntil(DateTime.now().add(_otpLockout));
      return const Left(
        AuthFailure('auth.otp_locked', code: AuthErrorCode.otpLocked),
      );
    }
    return const Left(
      AuthFailure('auth.otp_wrong', code: AuthErrorCode.otpWrong),
    );
  }

  Future<bool> canUseBiometrics() async {
    try {
      return await bio.canCheckBiometrics || await bio.isDeviceSupported();
    } catch (_) {
      return false;
    }
  }

  /// Passkey / biometric gate (device credential).
  ///
  /// IMP-3: [biometricReason] overrides the config's bilingual default with
  /// the caller's locale-resolved copy; null keeps the prior behavior.
  Future<Either<AuthFailure, bool>> authenticateWithBiometrics({
    String? biometricReason,
  }) async {
    try {
      final ok = await bio.authenticate(
        localizedReason: biometricReason ?? config.biometricReason,
        biometricOnly: false,
      );
      if (ok) return const Right(true);
      return const Left(
        AuthFailure(
          'auth.biometric_failed',
          code: AuthErrorCode.biometricFailed,
        ),
      );
    } catch (_) {
      // D5: never interpolate the raw device exception into user-visible text.
      return const Left(
        AuthFailure(
          'auth.biometric_unsupported',
          code: AuthErrorCode.biometricUnsupported,
        ),
      );
    }
  }
}

/// Timing-side-channel hardening (audit 2026-10-05): compare the OTP
/// candidate against the configured demo OTP without short-circuiting on
/// the first differing code unit. The early length return is acceptable
/// because the demo OTP length is public config, not a secret; the XOR
/// fold is length-uniform  the same number of iterations runs whether the
/// strings match or not.
bool _constantTimeEquals(String a, String b) {
  if (a.length != b.length) return false;
  var diff = 0;
  for (var i = 0; i < a.length; i++) {
    diff |= a.codeUnitAt(i) ^ b.codeUnitAt(i);
  }
  return diff == 0;
}
