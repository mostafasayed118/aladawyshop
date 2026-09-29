/// Shared auth for Adawy apps.
///
/// The 4-layer gate (password → OTP → pattern → biometric), extracted
/// verbatim from the frozen demo (read-only) with two deltas:
/// demo credentials are injected via [AuthConfig], and inter-layer
/// navigation is app-owned callbacks (terminal layer = [BiometricPage.onAuthenticated]).
library adawy_auth;

export 'src/auth_config.dart';
export 'src/auth_repository.dart';
export 'src/cubit/auth_cubit.dart';
export 'src/pages/biometric_page.dart';
export 'src/pages/login_page.dart';
export 'src/pages/otp_page.dart';
export 'src/pages/pattern_lock.dart';
export 'src/pages/pattern_pages.dart';
