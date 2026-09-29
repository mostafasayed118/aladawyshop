/// Per-app credentials for the demo/mock backend.
///
/// Demo secrets live here — injected by the app — never hardcoded
/// in [AuthRepository] or any page.
class AuthConfig {
  final String demoEmail;
  final String demoPassword;
  final String demoOtp;

  /// Bilingual reason shown by the OS biometric prompt.
  final String biometricReason;

  const AuthConfig({
    required this.demoEmail,
    required this.demoPassword,
    required this.demoOtp,
    this.biometricReason = 'افتح التطبيق بالبصمة / Unlock with biometrics',
  });
}
