import 'package:adawy_l10n/l10n_x.dart';

import 'auth_repository.dart';

export 'auth_repository.dart' show AuthErrorCode;

/// TASK 34-S7: the ONLY place auth codes become user-visible text.
/// Pages render [authError]  never the raw [AuthFailure.message], which is
/// a diagnostic-only token free of backend text and credentials.
extension AuthErrorL10n on AppStrings {
  String authError(AuthErrorCode code) => switch (code) {
    AuthErrorCode.invalidCredentials => authInvalidCredentials,
    AuthErrorCode.signupUnavailable => authSignupUnavailable,
    AuthErrorCode.signupFailed => authSignupFailed,
    AuthErrorCode.networkFallback => authNetworkFallback,
    AuthErrorCode.otpWrong => authOtpWrong,
    AuthErrorCode.otpLocked => authOtpLocked,
    AuthErrorCode.patternTooShort => authPatternTooShort,
    AuthErrorCode.patternWrong => authPatternWrong,
    AuthErrorCode.biometricFailed => authBiometricFailed,
    AuthErrorCode.biometricUnsupported => authBiometricUnsupported,
    AuthErrorCode.passkeyUnsupported => authPasskeyUnsupported,
    AuthErrorCode.passkeyCancelled => authPasskeyCancelled,
    AuthErrorCode.passkeyFailed => authPasskeyFailed,
    AuthErrorCode.accountUpdateFailed => accountUpdateFailed,
    AuthErrorCode.accountLoadFailed => accountLoadFailed,
    // AUTH-CYCLE G3/G2 (2026-10-08)  APPEND-ONLY.
    AuthErrorCode.otpSendFailed => otpSendFailed,
    AuthErrorCode.otpInvalid => otpInvalid,
    AuthErrorCode.sessionExpired => sessionExpired,
    // DELETE-ACCT-1 (2026-10-14) - APPEND-ONLY.
    AuthErrorCode.accountDeleteFailed => accountDeleteFailed,
  };
}
