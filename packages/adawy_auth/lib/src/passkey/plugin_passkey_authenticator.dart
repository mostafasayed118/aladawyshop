import 'dart:io';

import 'package:adawy_core/adawy_core.dart';
import 'package:passkeys/authenticator.dart' as pk;
import 'package:passkeys/types.dart' as pk;

import 'passkey_authenticator.dart';

/// Real [PasskeyAuthenticator] wrapping the `passkeys` plugin (Corbado,
/// Android+iOS). This file is the ONLY place the plugin's type/exception
/// surface is allowed to appear: requests are built from the GoTrue options
/// JSON verbatim (the plugin's factories already accept standard WebAuthn
/// shapes), and the plugin's response objects are re-shaped to the GoTrue
/// verify credential body. Everything is base64url — no re-encoding needed
/// in either direction.
///
/// Tests never construct this class (platform channels); they inject a fake
/// [PasskeyAuthenticator] instead.
class PluginPasskeyAuthenticator implements PasskeyAuthenticator {
  final pk.PasskeyAuthenticator _plugin;

  PluginPasskeyAuthenticator({pk.PasskeyAuthenticator? plugin})
    : _plugin = plugin ?? pk.PasskeyAuthenticator();

  @override
  Future<bool> isSupported() async {
    // Non-Android/iOS builds (incl. flutter_test) must not touch any
    // channel — the plugin's availability call would throw there anyway.
    if (!(Platform.isAndroid || Platform.isIOS)) return false;
    try {
      final availability = _plugin.getAvailability();
      final Future<pk.AvailabilityType> probe = Platform.isAndroid
          ? availability.android()
          : availability.iOS();
      return (await probe).hasPasskeySupport;
    } catch (_) {
      return false; // a failing support probe = treat as unsupported
    }
  }

  @override
  Future<PasskeyRegistrationResult> register(
    SupabasePasskeyOptions options,
  ) async {
    try {
      final request = pk.RegisterRequestType.fromJson(
        Map<String, dynamic>.from(options.options),
      );
      final response = await _plugin.register(request);
      return PasskeyRegistrationResult(
        credential: _registrationCredential(response),
      );
    } on Object catch (e) {
      throw _mapPluginException(e);
    }
  }

  @override
  Future<PasskeyAssertionResult> authenticate(
    SupabasePasskeyOptions options,
  ) async {
    try {
      final request = pk.AuthenticateRequestType.fromJson(
        Map<String, dynamic>.from(options.options),
      );
      final response = await _plugin.authenticate(request);
      return PasskeyAssertionResult(credential: _assertionCredential(response));
    } on Object catch (e) {
      throw _mapPluginException(e);
    }
  }

  /// The plugin's sealed exception tree collapses into the seam's three
  /// cases: user-cancel → cancelled; device/platform genuinely cannot run
  /// ceremonies → unavailable; everything else (no credentials enrolled,
  /// timeout, domain-not-associated, transport faults, …) → failure.
  /// Plugin messages/details are intentionally dropped — they are
  /// untrusted device text and must never travel toward the UI.
  static Exception _mapPluginException(Object e) {
    if (e is pk.PasskeyAuthCancelledException) {
      return const PasskeyCeremonyCancelled();
    }
    if (e is pk.DeviceNotSupportedException ||
        e is pk.PasskeyUnsupportedException) {
      return const PasskeyUnavailable();
    }
    return const PasskeyCeremonyFailure();
  }

  /// Plugin attestation → GoTrue registration/verify `credential` body:
  /// `{id, rawId, response: {clientDataJSON, attestationObject, transports?},
  /// type: 'public-key'}` (base64url). `transports` is optional — GoTrue
  /// accepts its absence, so it is included only when non-empty.
  static Map<String, Object?> _registrationCredential(
    pk.RegisterResponseType r,
  ) {
    final response = <String, Object?>{
      'clientDataJSON': r.clientDataJSON,
      'attestationObject': r.attestationObject,
    };
    final transports = r.transports.whereType<String>().toList();
    if (transports.isNotEmpty) response['transports'] = transports;
    return {
      'id': r.id,
      'rawId': r.rawId,
      'type': 'public-key',
      'response': response,
    };
  }

  /// Plugin assertion → GoTrue authentication/verify `credential` body:
  /// `{id, rawId, response: {clientDataJSON, authenticatorData, signature,
  /// userHandle?}, type: 'public-key'}` (base64url). `userHandle` is
  /// omitted when the authenticator supplied none (empty string).
  static Map<String, Object?> _assertionCredential(
    pk.AuthenticateResponseType r,
  ) {
    final response = <String, Object?>{
      'clientDataJSON': r.clientDataJSON,
      'authenticatorData': r.authenticatorData,
      'signature': r.signature,
    };
    if (r.userHandle.isNotEmpty) response['userHandle'] = r.userHandle;
    return {
      'id': r.id,
      'rawId': r.rawId,
      'type': 'public-key',
      'response': response,
    };
  }
}
