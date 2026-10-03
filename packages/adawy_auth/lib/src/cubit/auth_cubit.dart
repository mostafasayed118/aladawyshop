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

  /// Sentinel marker for [copyWith] — house idiom (CartState/SyncState):
  /// an OMITTED parameter preserves the current value; an explicit `null`
  /// argument clears it. Never expose `_unset` outside this class.
  static const Object _unset = Object();

  /// Omitted [message]/[code] PRESERVE the current values (audit#5 #1: the
  /// previous bare `message: message, code: code` assignment silently wiped
  /// them on every non-error transition, breaking the S-7 diagnostics
  /// contract). Success transitions that must start clean pass
  /// `message: null, code: null` explicitly — see each call site for intent.
  AuthState copyWith({
    AuthStatus? status,
    Object? message = _unset,
    Object? code = _unset,
  }) => AuthState(
    status: status ?? this.status,
    message: message == _unset ? this.message : message as String?,
    code: code == _unset ? this.code : code as AuthErrorCode?,
  );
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
    // Loading RETAINS stale diagnostics by design — pages render them only
    // under AuthStatus.error, and the fold below overwrites or clears.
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
        if (await store.hasPattern()) {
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
    // Success after the too-short error above: explicit clear (intended wipe).
    emit(
      state.copyWith(
        status: AuthStatus.biometricRequired,
        message: null,
        code: null,
      ),
    );
  }

  Future<void> verifyPattern(List<int> p) async {
    final ok = await store.verifyPattern(p);
    if (ok) {
      // Success transition: explicit clear (intended wipe).
      emit(
        state.copyWith(
          status: AuthStatus.biometricRequired,
          message: null,
          code: null,
        ),
      );
    } else {
      // D4: was a hardcoded bilingual literal — now a stable code.
      emit(
        state.copyWith(
          status: AuthStatus.error,
          message: 'auth.pattern_wrong',
          code: AuthErrorCode.patternWrong,
        ),
      );
      // Re-arm to patternRequired RETAINS the error diagnostics (preserve
      // default). The old bare copyWith wiped them here as a SIDE EFFECT,
      // not intent — pages render diagnostics only under AuthStatus.error.
      emit(state.copyWith(status: AuthStatus.patternRequired));
    }
  }

  Future<void> useBiometrics() async {
    final can = await repo.canUseBiometrics();
    if (!can) {
      await store.setBio(false);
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

  void skipBiometrics() => emit(
    // Success transition: explicit clear (intended wipe).
    state.copyWith(status: AuthStatus.authenticated, message: null, code: null),
  );

  Future<void> logout() async {
    await store.clear();
    emit(const AuthState());
  }
}
