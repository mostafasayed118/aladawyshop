/// Shared auth for Adawy apps.
///
/// The 4-layer gate (password → OTP → pattern → biometric), forked from the
/// frozen demo with two deltas vs the demo copy:
/// demo credentials are injected via [AuthConfig], and inter-layer
/// navigation is app-owned callbacks (terminal layer = [BiometricPage.onAuthenticated]).
/// The demo copy is untouched; this barrel is the monorepo source of truth.
library;

export 'src/auth_config.dart';
export 'src/auth_error_l10n.dart';
export 'src/auth_repository.dart';
export 'src/cubit/auth_cubit.dart';
export 'src/pages/biometric_page.dart';
export 'src/pages/login_page.dart';
export 'src/pages/otp_page.dart';
export 'src/pages/pattern_lock.dart';
export 'src/pages/pattern_pages.dart';
export 'src/passkey/passkey_authenticator.dart';
export 'src/passkey/plugin_passkey_authenticator.dart';
