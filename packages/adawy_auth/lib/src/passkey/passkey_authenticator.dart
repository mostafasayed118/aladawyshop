import 'package:adawy_core/adawy_core.dart';

/// Exceptions the passkey seam can raise, deliberately decoupled from the
/// `passkeys` plugin's own exception tree: tests inject a fake that throws
/// THESE (zero platform channels), and the repository maps them to stable
/// `AuthErrorCode`s. Plugin-specific exceptions never leak past
/// [PluginPasskeyAuthenticator].

/// The user (or the OS sheet) aborted the WebAuthn ceremony — a normal,
/// non-error outcome that the UI should treat as a silent bail-out.
class PasskeyCeremonyCancelled implements Exception {
  const PasskeyCeremonyCancelled();
}

/// The device/platform cannot run passkey ceremonies at all (no platform
/// authenticator, unsupported OS level) — the feature must be hidden.
class PasskeyUnavailable implements Exception {
  const PasskeyUnavailable();
}

/// Any other ceremony failure (timeout, no credentials enrolled, transport
/// error, malformed options) — diagnostics only, never rendered.
class PasskeyCeremonyFailure implements Exception {
  const PasskeyCeremonyFailure();
}

/// Device ceremony outcome for registration: the attestation already shaped
/// as the GoTrue verify body —
/// `{id, rawId, response: {clientDataJSON, attestationObject, transports?}, type: 'public-key'}`
/// — base64url fields, ready to POST to
/// `/auth/v1/passkeys/registration/verify`.
class PasskeyRegistrationResult {
  final Map<String, Object?> credential;

  const PasskeyRegistrationResult({required this.credential});
}

/// Device ceremony outcome for sign-in: the assertion already shaped as the
/// GoTrue verify body —
/// `{id, rawId, response: {clientDataJSON, authenticatorData, signature, userHandle?}, type: 'public-key'}`
/// — base64url fields, ready to POST to
/// `/auth/v1/passkeys/authentication/verify`.
class PasskeyAssertionResult {
  final Map<String, Object?> credential;

  const PasskeyAssertionResult({required this.credential});
}

/// DI seam between the WebAuthn device ceremony and the GoTrue two-step
/// REST API (house pattern — the same role `LocalAuthentication` plays for
/// the biometric layer).
///
/// The real implementation ([PluginPasskeyAuthenticator]) wraps the
/// `passkeys` plugin (Android+iOS); tests inject a fake. The repository
/// orchestrates: fetch options from `SupabaseAuthClient` → run the ceremony
/// here → verify server-side. A `null` injection means the feature is
/// absent (demo/unsupported build) and the repository fails closed.
abstract class PasskeyAuthenticator {
  /// Whether the current platform can run a ceremony at all. Non-mobile
  /// platforms report false; the login/settings UI gates the passkey
  /// affordances on this.
  Future<bool> isSupported();

  /// Runs the registration (attestation) ceremony for [options] fetched
  /// from `SupabaseAuthClient.passkeyRegistrationOptions`.
  Future<PasskeyRegistrationResult> register(SupabasePasskeyOptions options);

  /// Runs the authentication (assertion) ceremony for [options] fetched
  /// from `SupabaseAuthClient.passkeyAuthenticationOptions`.
  Future<PasskeyAssertionResult> authenticate(SupabasePasskeyOptions options);
}
