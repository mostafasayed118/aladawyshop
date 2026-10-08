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

  /// PASSKEY-AUTH (2026-10-07): the device seam reported passkey support
  /// (probed once at LoginPage initState). False = the login page renders
  /// NO passkey entry — test fakes and desktop builds fail closed here.
  final bool passkeySupported;

  /// PASSKEY-AUTH: a WebAuthn ceremony is running — disables the passkey
  /// entry so a double-tap cannot start a second ceremony.
  final bool passkeyInFlight;

  /// AUTH-CYCLE G1 (2026-10-08): boot restore in progress — the router (next
  /// task) holds redirects while true so no emit is lost to the boot race.
  /// Default FALSE so `const AuthState()` stays the final signed-out state
  /// (logout emits it); the cubit SEEDS its initial state with
  /// `AuthState(restoring: true)` and [AuthCubit.restore] flips it false in
  /// BOTH endings.
  final bool restoring;
  const AuthState({
    this.status = AuthStatus.initial,
    this.message,
    this.code,
    this.passkeySupported = false,
    this.passkeyInFlight = false,
    this.restoring = false,
  });

  /// Sentinel marker for [copyWith] — house idiom (CartState/SyncState):
  /// an OMITTED parameter preserves the current value; an explicit `null`
  /// argument clears it. Never expose `_unset` outside this class.
  static const Object _unset = Object();

  /// Omitted [message]/[code] PRESERVE the current values (audit#5 #1: the
  /// previous bare `message: message, code: code` assignment silently wiped
  /// them on every non-error transition, breaking the S-7 diagnostics
  /// contract). Success transitions that must start clean pass
  /// `message: null, code: null` explicitly — see each call site for intent.
  /// The passkey bools use plain nullable params: omitted = preserve, and
  /// there is no "clear to null" case for a non-nullable bool.
  AuthState copyWith({
    AuthStatus? status,
    Object? message = _unset,
    Object? code = _unset,
    bool? passkeySupported,
    bool? passkeyInFlight,
    bool? restoring,
  }) => AuthState(
    status: status ?? this.status,
    message: message == _unset ? this.message : message as String?,
    code: code == _unset ? this.code : code as AuthErrorCode?,
    passkeySupported: passkeySupported ?? this.passkeySupported,
    passkeyInFlight: passkeyInFlight ?? this.passkeyInFlight,
    restoring: restoring ?? this.restoring,
  );
  @override
  List<Object?> get props => [
    status,
    message,
    code,
    passkeySupported,
    passkeyInFlight,
    restoring,
  ];
}
