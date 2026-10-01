import 'package:adawy_auth/src/auth_config.dart';
import 'package:adawy_core/adawy_core.dart';
import 'package:dartz/dartz.dart';
import 'package:local_auth/local_auth.dart';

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

/// Typed auth error (bilingual message, like the frozen demo).
class AuthFailure {
  final String message;
  const AuthFailure(this.message);
}

/// Repository pattern: real Supabase sign-in with a demo fallback.
///
/// Order of attempts on [login]:
///   1. [auth] (Supabase GoTrue password grant) when injected — this is the
///      ONLY path that yields a JWT the sync API will accept, because RLS
///      reads `auth.uid()` from a real token. On success the access token is
///      persisted in secure storage, where `AuthInterceptor` picks it up and
///      every sync call becomes authenticated.
///   2. the local [config] gate — keeps the app usable offline and in the
///      frozen demo, but stores an obviously-fake token, so any sync call
///      made with it is anonymous and RLS returns zero rows (by design).
class AuthRepository {
  final SecureStorageService store;
  final AuthConfig config;
  final LocalAuthentication bio;

  /// Real backend, when available. Null = demo-only build.
  final SupabaseAuthClient? auth;

  AuthRepository(this.store, this.config, [LocalAuthentication? b, this.auth])
      : bio = b ?? LocalAuthentication();

  /// True when the last successful login produced a real Supabase session.
  /// The demo gate leaves this false; the UI/sync layer can use it to explain
  /// why a pull returned nothing.
  Future<bool> hasRealSession() => store.isSupabaseSession();

  /// Real sign-up (G4a chat customers). On success the session — when the
  /// project auto-confirms — is persisted exactly like [login], so a later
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
          AuthFailure('التسجيل غير متاح الآن / Sign-up unavailable'));
    }
    try {
      final result = await backend.signUp(
        email: email,
        password: password,
        userData: {'display_name': displayName},
      );
      final session = result.session;
      if (session != null) {
        await store.saveSupabaseSession(
          accessToken: session.accessToken,
          refreshToken: session.refreshToken,
        );
        await store.setOtpVerified(false);
      }
      return Right(SignUpOutcome(
        needsEmailConfirmation: result.needsEmailConfirmation,
        signedIn: session != null,
      ));
    } on SupabaseAuthException catch (e) {
      return Left(AuthFailure(e.message));
    }
  }

  Future<Either<AuthFailure, String>> login(String email, String pass) async {
    final backend = auth;
    if (backend != null) {
      try {
        final session = await backend.signInWithPassword(email: email, password: pass);
        await store.saveSupabaseSession(
          accessToken: session.accessToken,
          refreshToken: session.refreshToken,
        );
        await store.setOtpVerified(false);
        return const Right('otp_required');
      } on SupabaseAuthException catch (e) {
        // A credential rejection is final — do not fall through to the demo
        // gate, or a wrong password would be silently accepted locally.
        if (e.statusCode == 400 || e.statusCode == 401 || e.statusCode == 422) {
          return Left(AuthFailure(
              '${e.message}\n'
              'Wrong credentials — check the email and password.'));
        }
        // Network/server trouble: fall through to the offline demo gate.
      }
    }
    return _demoLogin(email, pass);
  }

  Future<Either<AuthFailure, String>> _demoLogin(String email, String pass) async {
    await Future.delayed(const Duration(milliseconds: 700));
    if (email.trim() == config.demoEmail && pass == config.demoPassword) {
      // DEMO token: NOT a JWT. Sync calls carrying it are anonymous.
      await store.saveSession('demo_jwt_${DateTime.now().millisecondsSinceEpoch}');
      await store.setOtpVerified(false);
      return const Right('otp_required');
    }
    return Left(AuthFailure(
        'بيانات غلط — جرّب ${config.demoEmail} / ${config.demoPassword}\n'
        'Wrong credentials — try ${config.demoEmail} / ${config.demoPassword}'));
  }

  Future<Either<AuthFailure, bool>> verifyOtp(String code) async {
    await Future.delayed(const Duration(milliseconds: 500));
    if (code == config.demoOtp) {
      await store.setOtpVerified(true);
      return const Right(true);
    }
    return const Left(AuthFailure('كود OTP غلط / Wrong OTP code'));
  }

  Future<bool> canUseBiometrics() async {
    try {
      return await bio.canCheckBiometrics || await bio.isDeviceSupported();
    } catch (_) {
      return false;
    }
  }

  /// Passkey / biometric gate (device credential).
  Future<Either<AuthFailure, bool>> authenticateWithBiometrics() async {
    try {
      final ok = await bio.authenticate(
        localizedReason: config.biometricReason,
        biometricOnly: false,
      );
      if (ok) return const Right(true);
      return const Left(AuthFailure('فشل التحقق البيومتري / Biometric failed'));
    } catch (e) {
      return Left(AuthFailure('الجهاز لا يدعم البصمة: $e'));
    }
  }
}
