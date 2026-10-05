import 'package:adawy_auth/src/auth_repository.dart';
import 'package:equatable/equatable.dart';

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
