import 'package:adawy_auth/src/auth_repository.dart';
import 'package:adawy_core/adawy_core.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

enum AuthStatus {
  initial,
  loading,
  otpRequired,
  patternSetup,
  patternRequired,
  biometricRequired,
  authenticated,
  error,
}

class AuthState extends Equatable {
  final AuthStatus status;

  /// Diagnostic-only token — pages render [code] localized instead.
  final String? message;

  /// Stable error code (TASK 34-S7); pages map it to AppStrings.
  final AuthErrorCode? code;
  const AuthState({this.status = AuthStatus.initial, this.message, this.code});
  AuthState copyWith({
    AuthStatus? status,
    String? message,
    AuthErrorCode? code,
  }) => AuthState(status: status ?? this.status, message: message, code: code);
  @override
  List<Object?> get props => [status, message, code];
}

/// Multi-layer gate: password → 2FA OTP → pattern → passkey/biometric.
/// Every layer backed by flutter_secure_storage. Layer order is fixed:
/// each step only advances from its own predecessor state.
class AuthCubit extends Cubit<AuthState> {
  final AuthRepository repo;
  final SecureStorageService store;
  AuthCubit(this.repo, this.store) : super(const AuthState());

  Future<void> login(String email, String pass) async {
    emit(state.copyWith(status: AuthStatus.loading));
    final r = await repo.login(email, pass);
    r.fold(
      (f) => emit(
        state.copyWith(
          status: AuthStatus.error,
          message: f.message,
          code: f.code,
        ),
      ),
      (_) => emit(state.copyWith(status: AuthStatus.otpRequired)),
    );
  }

  Future<void> verifyOtp(String code) async {
    emit(state.copyWith(status: AuthStatus.loading));
    final r = await repo.verifyOtp(code);
    await r.fold(
      (f) async => emit(
        state.copyWith(
          status: AuthStatus.error,
          message: f.message,
          code: f.code,
        ),
      ),
      (_) async {
        if (await store.hasPattern()) {
          emit(state.copyWith(status: AuthStatus.patternRequired));
        } else {
          emit(state.copyWith(status: AuthStatus.patternSetup));
        }
      },
    );
  }

  Future<void> savePattern(List<int> p) async {
    if (p.length < 4) {
      // D3: was hardcoded Arabic — now a stable code the page localizes.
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
    emit(state.copyWith(status: AuthStatus.biometricRequired));
  }

  Future<void> verifyPattern(List<int> p) async {
    final ok = await store.verifyPattern(p);
    if (ok) {
      emit(state.copyWith(status: AuthStatus.biometricRequired));
    } else {
      // D4: was a hardcoded bilingual literal — now a stable code.
      emit(
        state.copyWith(
          status: AuthStatus.error,
          message: 'auth.pattern_wrong',
          code: AuthErrorCode.patternWrong,
        ),
      );
      emit(state.copyWith(status: AuthStatus.patternRequired));
    }
  }

  Future<void> useBiometrics() async {
    final can = await repo.canUseBiometrics();
    if (!can) {
      await store.setBio(false);
      emit(state.copyWith(status: AuthStatus.authenticated));
      return;
    }
    final r = await repo.authenticateWithBiometrics();
    // CQ-05: await the fold — the right branch is async, and without await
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
        emit(state.copyWith(status: AuthStatus.authenticated));
      },
    );
  }

  void skipBiometrics() =>
      emit(state.copyWith(status: AuthStatus.authenticated));

  Future<void> logout() async {
    await store.clear();
    emit(const AuthState());
  }
}
