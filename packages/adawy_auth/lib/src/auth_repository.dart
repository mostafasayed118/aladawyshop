import 'package:adawy_auth/src/auth_config.dart';
import 'package:adawy_core/adawy_core.dart';
import 'package:dartz/dartz.dart';
import 'package:local_auth/local_auth.dart';

/// Typed auth error (bilingual message, like the frozen demo).
class AuthFailure {
  final String message;
  const AuthFailure(this.message);
}

/// Repository pattern: mock backend driven by [AuthConfig]
/// (swap with Dio/Supabase later — same Either API).
class AuthRepository {
  final SecureStorageService store;
  final AuthConfig config;
  final LocalAuthentication bio;

  AuthRepository(this.store, this.config, [LocalAuthentication? b])
      : bio = b ?? LocalAuthentication();

  Future<Either<AuthFailure, String>> login(String email, String pass) async {
    await Future.delayed(const Duration(milliseconds: 700));
    if (email.trim() == config.demoEmail && pass == config.demoPassword) {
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
