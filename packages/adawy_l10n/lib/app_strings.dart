/// AR/EN strings for the adawy_monorepo apps (extracted from the frozen
/// ../adawy_super_app demo). This core class stays shared-neutral per the
/// ownership contract (app_strings_group.dart): getters used by >=2 apps or
/// shared packages live here; app-owned sections live in the extensions
/// `app_strings_shop.dart` / `app_strings_pack.dart` / `app_strings_print.dart`
/// / `app_strings_group.dart`; auth error getters in `auth_error_l10n.dart`
/// (packages/adawy_auth). Usage: `context.str.login` via [L10nX] (reads the
/// MaterialApp locale, so the AR/EN floating button rebuilds every screen
/// automatically + RTL)  l10n_x re-exports every extension, so one import
/// sees the full getter surface.
library;

// L10N-SPLIT stability contract, part 2: direct-file importers of THIS file
// also see every getter with zero edits  the extensions are re-exported
// here (cycle-safe, same pattern as l10n_x.dart).
export 'app_strings_group.dart';
export 'app_strings_pack.dart';
export 'app_strings_print.dart';
export 'app_strings_shop.dart';

class AppStrings {
  final String locale; // 'ar' | 'en'
  const AppStrings(this.locale);
  bool get isAr => locale.toLowerCase().startsWith('ar');

  // ── Common ──
  String get brandName => 'ADAWY GROUP';
  String get brandTagline => 'Move As One';
  String get bestSeller => isAr ? 'الأكثر مبيعا' : 'Best seller';
  String get newItem => isAr ? 'جديد' : 'New';
  String get retry => isAr ? 'إعادة المحاولة' : 'Retry';
  String get back => isAr ? 'رجوع' : 'Back';
  String get search => isAr ? 'بحث' : 'Search';
  String get all => isAr ? 'الكل' : 'All';
  String get total => isAr ? 'الإجمالي' : 'Total';
  String get egp => isAr ? 'ج.م' : 'EGP';
  String get themeLabel => isAr ? 'المظهر' : 'Theme';
  String get themeSystem => isAr ? 'النظام' : 'System';
  String get themeLight => isAr ? 'فاتح' : 'Light';
  String get themeDark => isAr ? 'داكن' : 'Dark';
  String get languageLabel => isAr ? 'اللغة' : 'Language';

  // ── Auth ──
  String get loginTitle =>
      isAr ? 'دخول آمن  Layer 1' : 'Secure Login  Layer 1';
  String get email => isAr ? 'الإيميل' : 'Email';
  String get password => isAr ? 'كلمة السر' : 'Password';
  String get loginCta => isAr ? 'دخول → إرسال OTP' : 'Login → Send OTP';
  // Single source of truth: values come from the app's AuthConfig —
  // never hardcode credentials here (T6: demoHint/otpHint are templates).
  String demoHint(String email, String password) => 'Demo: $email / $password';
  String get otpTitle =>
      isAr ? 'تحقق بخطوتين  Layer 2' : 'Two-Factor  Layer 2';
  String get otpSubtitle => isAr
      ? 'دخل كود الـ OTP المرسل لموبايلك'
      : 'Enter the OTP sent to your phone';
  String otpHint(String code) =>
      isAr ? 'الكود التجريبي: $code' : 'Demo code: $code';
  String get otpResend => isAr ? 'إعادة إرسال الكود' : 'Resend code';
  String get otpSecureNote => isAr
      ? 'الكود صالح لدقائق  لا تشاركه مع أي حد'
      : 'Code expires in minutes  never share it';
  String get patternDots => isAr ? 'النقاط' : 'Dots';
  String get patternSetupTitle =>
      isAr ? 'إنشاء نمط القفل  Layer 3' : 'Create Pattern  Layer 3';
  String get patternSetupHint => isAr
      ? 'ارسم نمط من ٤ نقط على الأقل  هيستخدم في كل الموديولات الحساسة'
      : 'Draw a 4+ dot pattern  used in every sensitive module';
  String get patternLockTitle =>
      isAr ? 'أكد النمط  Layer 3' : 'Confirm Pattern  Layer 3';
  String get patternLockHint =>
      isAr ? 'ارسم نفس النمط للمتابعة' : 'Redraw the same pattern';
  String get bioTitle =>
      isAr ? 'Passkey / بصمة  Layer 4' : 'Passkey / Biometric  Layer 4';
  String get bioSubtitle => isAr
      ? 'فعّل الدخول بالبصمة أو Passkey للحماية الكاملة'
      : 'Enable biometric or Passkey for full protection';
  String get bioCta =>
      isAr ? 'تحقق بالبصمة / Passkey' : 'Verify with Biometric / Passkey';
  String get bioSkip => isAr ? 'تخطي (وضع الديمو)' : 'Skip (demo mode)';
  // IMP-3 (2026-10-14, additive owner grant): the OS biometric-prompt reason
  // + the login password-visibility toggle's a11y label. AuthConfig's
  // bilingual default stays as the never-hit fallback (callers now pass
  // biometricReason through AuthRepository).
  String get biometricReason =>
      isAr ? 'افتح التطبيق بالبصمة' : 'Unlock with biometrics';
  String get passwordToggle =>
      isAr ? 'إظهار أو إخفاء كلمة السر' : 'Show or hide password';
  // Auth failure codes (TASK 34-S7): the repository/cubit emit stable codes;
  // pages map them here  backend text and credentials never reach the UI.
  String get authInvalidCredentials => isAr
      ? 'البريد الإلكتروني أو كلمة السر غلط  حاول تاني'
      : 'Wrong email or password  try again';
  String get authSignupUnavailable =>
      isAr ? 'التسجيل غير متاح الآن' : 'Sign-up unavailable right now';
  String get authSignupFailed => isAr
      ? 'تعذر إنشاء الحساب  راجع البيانات وحاول تاني'
      : "Couldn't create the account  check the details and try again";
  String get authNetworkFallback => isAr
      ? 'مفيش اتصال بالسيرفر  اتأكد من الإنترنت وحاول تاني'
      : 'No server connection  check your internet and try again';
  String get authOtpWrong => isAr ? 'كود OTP غلط' : 'Wrong OTP code';
  String get authOtpLocked => isAr
      ? 'كود OTP مقفول مؤقتاً بسبب المحاولات الخاطئة  حاول بعد شوية'
      : 'Too many wrong attempts  OTP locked temporarily. Try again shortly';
  String get authPatternTooShort =>
      isAr ? 'ارسم ٤ نقط على الأقل' : 'Draw at least 4 dots';
  String get authPatternWrong => isAr ? 'النمط غلط' : 'Wrong pattern';
  String get authBiometricFailed =>
      isAr ? 'فشل التحقق البيومتري' : 'Biometric verification failed';
  String get authBiometricUnsupported => isAr
      ? 'الجهاز لا يدعم البصمة'
      : 'This device does not support biometrics';
  // PASSKEY-AUTH (2026-10-07): sign-in method + settings entry + failure
  // states. The passkey grant lands a full session (ratified gate bypass) —
  // copy stays outcome-focused, never echoes backend/device text.
  String get authPasskeySignIn =>
      isAr ? 'الدخول ببصمة الجهاز' : 'Sign in with a passkey';
  String get authPasskeyUnsupported => isAr
      ? 'الجهاز لا يدعم الـ Passkey'
      : 'This device does not support passkeys';
  String get authPasskeyCancelled =>
      isAr ? 'تم إلغاء عملية الـ Passkey' : 'The passkey flow was cancelled';
  String get authPasskeyFailed => isAr
      ? 'تعذر إتمام عملية الـ Passkey  حاول تاني'
      : "Couldn't complete the passkey flow  try again";
  String get accountAddPasskey => isAr ? 'إضافة Passkey' : 'Add a passkey';
  String get accountPasskeyAdded =>
      isAr ? 'تمت إضافة الـ Passkey' : 'Passkey added';

  // ── Account (ACCOUNT-FULL, 2026-10-07, append-only) ──
  // Sign-out + passkey management + password/profile editing. The error
  // getters (accountUpdateFailed/accountLoadFailed) are routed through
  // auth_error_l10n's authError(AuthErrorCode) switch, like the auth* set.
  String get signOut => isAr ? 'تسجيل الخروج' : 'Sign out';
  String get signOutConfirmTitle => isAr ? 'تسجيل الخروج؟' : 'Sign out?';
  String get signOutConfirmBody => isAr
      ? 'هتخرج من الحساب على الجهاز ده. السلة المحفوظة هتفضل زي ما هي.'
      : 'You will sign out on this device. Your saved cart stays as is.';
  String get signOutConfirmAction => isAr ? 'خروج' : 'Sign out';
  String get myPasskeys => isAr ? 'بصماتي المسجلة' : 'My passkeys';
  String get passkeyLastUsed => isAr ? 'آخر استخدام' : 'Last used';
  String get passkeyNeverUsed => isAr ? 'لم تُستخدم بعد' : 'Never used';
  String get passkeyRename => isAr ? 'إعادة تسمية' : 'Rename';
  String get passkeyRenameSave => isAr ? 'حفظ' : 'Save';
  String get passkeyDelete => isAr ? 'حذف' : 'Delete';
  String get passkeyDeleteConfirmTitle =>
      isAr ? 'حذف البصمة؟' : 'Delete this passkey?';
  String get passkeyDeleteConfirmBody => isAr
      ? 'مش هتقدر تدخل بالبصمة دي تاني.'
      : 'You will not be able to sign in with this passkey again.';
  String get passkeyLastWarning => isAr
      ? 'دي آخر بصمة مسجلة  حذفها يقفل الدخول بالبصمة لحد ما تضيف واحدة جديدة.'
      : 'This is your last passkey  deleting it disables passkey sign-in until you add a new one.';
  String get passkeyDeleted => isAr ? 'اتحذفت البصمة' : 'Passkey deleted';
  String get passkeyRenamed => isAr ? 'اتغير الاسم' : 'Passkey renamed';
  String get changePassword =>
      isAr ? 'تغيير كلمة المرور' : 'Change password';
  String get newPassword => isAr ? 'كلمة المرور الجديدة' : 'New password';
  String get confirmPassword =>
      isAr ? 'تأكيد كلمة المرور' : 'Confirm password';
  String get changePasswordSave => isAr ? 'تغيير' : 'Change';
  String get changePasswordSuccess =>
      isAr ? 'اتغيرت كلمة المرور' : 'Password changed';
  String get editName => isAr ? 'تعديل الاسم' : 'Edit name';
  String get displayName => isAr ? 'الاسم' : 'Name';
  String get nameSaved => isAr ? 'تم حفظ الاسم' : 'Name saved';
  String get memberSince => isAr ? 'عضو منذ' : 'Member since';
  String get accountUpdateFailed =>
      isAr ? 'حصل خطأ  حاول تاني' : 'Something went wrong  try again';
  String get accountLoadFailed =>
      isAr ? 'مش قادر نحمّل بيانات الحساب' : 'Could not load account data';
  // DELETE-ACCT-1 (2026-10-14, owner-granted L10N-ADD): the delete-failure
  // copy, routed through auth_error_l10n's authError switch like the set above.
  String get accountDeleteFailed =>
      isAr ? 'تعذر حذف الحساب، حاول تاني' : 'Could not delete your account, try again';

  // ACCOUNT-FULL Task C (2026-10-07, owner-granted single-getter bump):
  // the shared dialog-cancel label (sign-out / passkey confirm dialogs).
  String get cancel => isAr ? 'إلغاء' : 'Cancel';

  // ── Auth cycle (AUTH-CYCLE, 2026-10-08, append-only) ──
  // Forgot-password (email OTP) + self sign-up copy (G3/G4), and the
  // otpSendFailed/otpInvalid/sessionExpired error copy routed through
  // auth_error_l10n's authError(AuthErrorCode) switch. Reused (byte-identical
  // copy already pinned, NOT re-added): signUpName → displayName,
  // signUpEmail → email, signUpConfirm → confirmPassword,
  // signUpTitle → groupAuthCreateAccountCta, signUpPassword →
  // groupAuthPasswordLabel.
  String get forgotPassword =>
      isAr ? 'نسيت كلمة المرور؟' : 'Forgot password?';
  String get forgotPasswordTitle =>
      isAr ? 'استرجاع كلمة المرور' : 'Reset password';
  String get forgotPasswordEmailHint => isAr
      ? 'هنرسللك كود من 6 أرقام على الإيميل'
      : 'We will email you a 6-digit code';
  String get sendCode => isAr ? 'إرسال الكود' : 'Send code';
  String get resendCode => isAr ? 'إعادة الإرسال' : 'Resend';
  String get resetCodeHint => isAr
      ? 'اكتب الكود اللي وصلك على الإيميل'
      : 'Enter the code from your email';
  String get newPasswordTitle =>
      isAr ? 'كلمة مرور جديدة' : 'New password';
  String get otpSendFailed => isAr
      ? 'مش قادرين نبعت الكود  اتأكد من الإيميل وحاول تاني'
      : 'Could not send the code  check the email and try again';
  String get otpInvalid => isAr
      ? 'الكود غلط أو انتهت صلاحيته'
      : 'The code is wrong or expired';
  String get sessionExpired => isAr
      ? 'انتهت الجلسة  سجل دخول تاني'
      : 'Session expired  sign in again';
  String get signUpAction => isAr ? 'إنشاء الحساب' : 'Create account';
  String get passwordMismatch =>
      isAr ? 'كلمتا المرور غير متطابقتين' : 'Passwords do not match';
  String get passwordTooShort =>
      isAr ? 'كلمة المرور 6 أحرف على الأقل' : 'Password must be at least 6 characters';
  String get invalidEmail => isAr ? 'الإيميل غير صالح' : 'Invalid email';
  // AUTH-CYCLE Task C (2026-10-08, append-only): the shop pages' remaining
  // copy  the sign-up check-inbox state, the reset-flow verify CTA and the
  // required-field validation message. The resend countdown is a
  // PARAMETERIZED METHOD (outside the parity net's getter scan, same
  // documented blind spot as demoHint/otpHint), not a getter.
  String get signUpCheckInbox => isAr
      ? 'اتعمل الحساب  راجع بريدك لتأكيد الإيميل وسجّل دخولك بعدها'
      : 'Account created  check your inbox to confirm your email, then sign in';
  String get verifyCode => isAr ? 'تحقق من الكود' : 'Verify code';
  String get fieldRequired =>
      isAr ? 'الحق ده مطلوب' : 'This field is required';
  String resendIn(int seconds) =>
      isAr ? 'يمكنك الإعادة بعد $seconds ثانية' : 'You can resend in $seconds s';

  // ── Delete account (DELETE-ACCT-1, 2026-10-14, owner-granted L10N-ADD) ──
  // Server-side self-service deletion on the shop account hub: entry label,
  // confirm dialog (the body carries the explicit irreversibility line),
  // destructive confirm / progress / success / failure copy. Cancel reuses
  // the existing `cancel` getter (no new getter) and the failure text is the
  // accountDeleteFailed arm above (via authError).
  String get deleteAccount => isAr ? 'حذف الحساب' : 'Delete account';
  String get deleteAccountTitle =>
      isAr ? 'حذف الحساب نهائيًا؟' : 'Delete your account permanently?';
  String get deleteAccountBody => isAr
      ? 'حذف الحساب خطوة نهائية مش ممكن نرجّعها. هتنمسح بياناتك وربطك بالشركات من المشروع ده، وهتخرج من حسابك فورًا.'
      : 'Deleting your account is final and cannot be undone. Your data and company memberships in this project are removed, and you are signed out immediately.';
  String get deleteAccountAction =>
      isAr ? 'حذف نهائي' : 'Delete forever';
  String get deleteAccountProgress =>
      isAr ? 'جارٍ حذف الحساب…' : 'Deleting your account…';
  String get deleteAccountSuccess =>
      isAr ? 'اتحذف الحساب' : 'Account deleted';

  // ── Onboarding ──
  List<(String, String)> get onboarding => isAr
      ? const [
          (
            'One Ecosystem',
            'براند + تغليف + طباعة + ماركتنج + AI في مكان واحد.',
          ),
          ('AlAdawy Shop B2B', 'قطاعي وجملة  نفس كود المحل، نفس سعر القائمة.'),
          ('Factory Offline', 'QC و QR يشتغلوا من غير نت ويعملوا Sync بعدين.'),
        ]
      : const [
          (
            'One Ecosystem',
            'Brand + packaging + print + marketing + AI in one place.',
          ),
          (
            'AlAdawy Shop B2B',
            'Retail & wholesale  same store code, same list price.',
          ),
          ('Factory Offline', 'QC & QR work offline and sync later.'),
        ];

  // ONBOARDING-S2c (2026-10-11, append-only): the shared AdawyOnboardingPage's
  // own chrome labels (adawy_ui). Slide copy stays app-owned  the per-app
  // `onboardingSlides` extension getters.
  String get skip => isAr ? 'تخطي' : 'Skip';
  String get next => isAr ? 'التالي' : 'Next';
  String get onboardingCta => isAr ? 'ابدأ الآن' : 'Get started';

  // ── Ecosystem ──
  String projects(int n) => isAr ? '$n مشروع' : '$n projects';
  String companyRole(String ar, String en) => isAr
      ? '$ar داخل الإيكوسيستم: تستلم من الشركة اللي قبلها وتسلم للي بعدها  من الاستراتيجية لحد التوسع.'
      : '$en in the ecosystem: receives from the previous company and hands off to the next  from strategy to expansion.';
  String executed(int n) => isAr ? 'مشاريع منفذة: $n' : 'Delivered: $n';

  // ── Shared multi-app labels (L10N-SPLIT keep: used by >=2 apps or shared
  // packages  the rest of the old inline Shop section moved to
  // app_strings_shop.dart) ──
  String get wholesale => isAr ? 'جملة' : 'Wholesale';
  String get retail => isAr ? 'قطاعي' : 'Retail';

  String get remove => isAr ? 'حذف' : 'Remove';

  // ── Shell tabs ──
  List<String> get tabs => isAr
      ? const ['الإيكوسيستم', 'الشوب', 'الأوردرات', 'المصنع', 'الميديا', 'AI']
      : const ['Ecosystem', 'Shop', 'Orders', 'Factory', 'Media', 'AI'];

  // ── Quote-history CSV export (shop + pack consumers) ──
  String get exportCsv => isAr ? 'تصدير CSV' : 'Export CSV';
  String get exportCsvFail =>
      isAr ? 'تعذر تصدير الـCSV' : 'Could not export the CSV';

  // ── Coach marks (TASK T1) ──
  // AdawyCoachMark chrome  the widget resolves these itself via
  // context.str. Per-mark hint copy stays caller-owned.

  String get coachDontShowAgain => isAr ? 'لا تظهر تاني' : "Don't show again";
  String get coachDismiss => isAr ? 'إغلاق' : 'Dismiss';

  // ── Coupons / delivery / order status (CORE-SERVER batch, append-only) ──
  // OPTIONAL-key features the app sessions adopt later  nothing above is
  // renamed or re-worded. All coupon rejections (malformed/unknown/expired)
  // share one user-facing line; the applied state gets its own.
  String get couponCode => isAr ? 'كود الخصم' : 'Coupon code';
  String get couponInvalid =>
      isAr ? 'كود الخصم غير صالح' : 'Invalid coupon code';
  String get couponApplied => isAr ? 'تم تطبيق الخصم ✔' : 'Coupon applied ✔';
  String get deliveryAddress => isAr ? 'عنوان التوصيل' : 'Delivery address';
  String get deliverySlot => isAr ? 'ميعاد التوصيل' : 'Delivery slot';

  // ── UI kit shared chrome (TASK UI-KIT-R1, append-only) ──
  // Canonical copy for the shared adawy_ui widgets (AdawyErrorRetryRow,
  // AdawyEmptyState). NO consumers yet  R2 adopts at call sites; the
  // getters are exercised by the l10n parity net + the ui widget tests.
  String get commonErrorTitle => isAr ? 'حصل خطأ' : 'Something went wrong';
  String get commonRetry => isAr ? 'إعادة المحاولة' : 'Retry';
  String get commonDiagnosticCode => isAr ? 'كود التشخيص' : 'Diagnostic code';
  String get commonEmptyTitle =>
      isAr ? 'لا يوجد شيء هنا بعد' : 'Nothing here yet';
  String get commonEmptyCta => isAr ? 'استعرض' : 'Browse';

  // IMP-3 (2026-10-14, additive owner grant): the AdawyNavBadge pill's
  // screen-reader label. Parameterized method (resendIn/demoHint style —
  // outside the parity net's getter scan, like monthHeader).
  String unreadCount(int n) =>
      isAr ? '$n إشعار غير مقروء' : '$n unread notifications';

  // ── Privacy policy (PRIVACY-1, 2026-10-14, additive owner grant) ──
  // Shared provisional-demo copy for the shared PrivacyPage. The {company}/{email}
  // tokens are template sites — the page interpolates its constructor
  // params; nothing app-specific is ever hardcoded here.
  /// PROVISIONAL-DEMO (2026-10-15, owner-ratified placeholder — final legal text replaces before release).
  String get privacyTitle => isAr ? 'سياسة الخصوصية' : 'Privacy policy';
  /// PROVISIONAL-DEMO (2026-10-15, owner-ratified placeholder — final legal text replaces before release).
  String get privacyIntroTitle => isAr ? 'مقدمة' : 'Introduction';
  /// PROVISIONAL-DEMO (2026-10-15, owner-ratified placeholder — final legal text replaces before release).
  String get privacyIntroBody => isAr
      ? 'في {company} خصوصيتك مسؤولية بناخدها بجدية. السياسة دي بتوضح إيه البيانات اللي بنجمعها لما تستخدم تطبيقاتنا، وبنستخدمها إزاي، ومين اللي ممكن يشوفها، والحقوق اللي عندك علشان تتحكم فيها — كل ده بلغة واضحة من غير مصطلحات معقدة.'
      : 'At {company}, your privacy is a responsibility we take seriously. This policy explains what data we collect when you use our apps, how we use it, who can see it, and the rights you have to stay in control of it — in clear, plain language.';
  /// PROVISIONAL-DEMO (2026-10-15, owner-ratified placeholder — final legal text replaces before release).
  String get privacyDataCollectedTitle =>
      isAr ? 'البيانات اللي بنجمعها' : 'Data we collect';
  /// PROVISIONAL-DEMO (2026-10-15, owner-ratified placeholder — final legal text replaces before release).
  String get privacyDataCollectedBody => isAr
      ? 'بنجمع بس البيانات اللي ليها سبب محدد: بيانات حسابك (الاسم والإيميل) علشان نعرف مين انت ونرجعلك حسابك، بيانات أوردراتك وطلباتك علشان ننفذها ونحتفظ بنسخة منها ليك، وبيانات الجهاز الأساسية (زي مقاس الشاشة وإصدار النظام) علشان التطبيق يظهر عندك صح. مفيش أي بيانات حساسة بتتجمع غير لو انت فعّلت بنفسك ميزة محتاجاها.'
      : 'We collect only the data that has a specific purpose: your account details (name and email) so we can identify you and restore your account; your order and request records so we can fulfil them and keep a copy available to you; and basic device information (such as screen size and OS version) so the app renders correctly. Sensitive data is never collected unless you activate a feature that needs it yourself.';
  /// PROVISIONAL-DEMO (2026-10-15, owner-ratified placeholder — final legal text replaces before release).
  String get privacyPermissionsTitle =>
      isAr ? 'الأذونات' : 'Permissions';
  /// PROVISIONAL-DEMO (2026-10-15, owner-ratified placeholder — final legal text replaces before release).
  String get privacyPermissionsBody => isAr
      ? 'التطبيق مبيطلبش أي إذن إلا لما تفعّل بنفسك الميزة اللي محتاجاها: الكاميرا بتطلب إذن بس لما تفتح المسح الضوئي، والإشعارات بتطلب إذنها لما تختار تستلم التنبيهات. لو رفضت إذن، التطبيق يفضل شغال بوظائف أقل، وتقدر تعدّل أي إذن خدته من إعدادات جهازك في أي وقت.'
      : 'The app never asks for a permission until you enable the feature that needs it: the camera is requested only when you open the scanner, and notifications only when you opt in to alerts. If you decline, the app keeps working with reduced functionality, and you can review any permission you granted from your device settings at any time.';
  /// PROVISIONAL-DEMO (2026-10-15, owner-ratified placeholder — final legal text replaces before release).
  String get privacyUsageTitle =>
      isAr ? 'استخدام البيانات' : 'How we use data';
  /// PROVISIONAL-DEMO (2026-10-15, owner-ratified placeholder — final legal text replaces before release).
  String get privacyUsageBody => isAr
      ? 'بنستخدم بياناتك لغرض واحد واضح: تنفيذ أوردراتك ومتابعة حالتها، وتقديم الدعم لما تحتاجه، وتحسين التطبيق بناءً على الاستخدام الفعلي. كل استخدام لبياناتك بيرتبط مباشرة بالخدمة اللي بتستخدمها، ومفيش أي استخدام خارج كده.'
      : 'We use your data for one clear purpose: fulfilling and tracking your orders, providing support when you need it, and improving the app based on how it is actually used. Every use is directly tied to the service you rely on — nothing beyond that.';
  /// PROVISIONAL-DEMO (2026-10-15, owner-ratified placeholder — final legal text replaces before release).
  String get privacySharingTitle =>
      isAr ? 'مشاركة البيانات' : 'Data sharing';
  /// PROVISIONAL-DEMO (2026-10-15, owner-ratified placeholder — final legal text replaces before release).
  String get privacySharingBody => isAr
      ? 'منبيع بياناتك لأي حد ولا هنستخدمها في أي إعلان. بن شاركها فقط مع مقدّمي الخدمة الضروريين لتنفيذ طلبك — زي الدفع والتوصيل — وبأقل قدر من المعلومات اللي كل واحد محتاجاه فعلاً، وبيفضلوا ملزمين بحمايتها ومش مسموحلهم يستخدموها لأي سبب تاني.'
      : 'We never sell your data or use it for advertising. We share it only with the service providers necessary to fulfil your request — such as payment and delivery — with the minimum information each of them actually needs, and they are bound to protect it and barred from using it for anything else.';
  /// PROVISIONAL-DEMO (2026-10-15, owner-ratified placeholder — final legal text replaces before release).
  String get privacyRetentionTitle =>
      isAr ? 'مدة الاحتفاظ' : 'Data retention';
  /// PROVISIONAL-DEMO (2026-10-15, owner-ratified placeholder — final legal text replaces before release).
  String get privacyRetentionBody => isAr
      ? 'بنحتفظ بسجلات الأعمال — زي الأوردرات والفواتير — على قد ما يلزم لعملياتنا التجارية، ودي سجلات بتحمي حقك وحقنا. أما بيانات هويتك الشخصية فما بتتفضل غير للمدة اللي لازمة لغرضها، وبتتمسح لما الغرض يخلص، وتقدر تطلب مسحها قبل كده في أي وقت.'
      : 'We keep business records — such as orders and invoices — for as long as our commercial operations need them; these records protect both you and us. Personal identity data is kept only for as long as its purpose lasts, is deleted when that purpose ends, and you can ask us to erase it sooner at any time.';
  /// PROVISIONAL-DEMO (2026-10-15, owner-ratified placeholder — final legal text replaces before release).
  String get privacyRightsTitle => isAr ? 'حقوقك' : 'Your rights';
  /// PROVISIONAL-DEMO (2026-10-15, owner-ratified placeholder — final legal text replaces before release).
  String get privacyRightsBody => isAr
      ? 'حقك في أي وقت تسأل عن البيانات اللي عننا، وتاخد نسخة منها، وتصحح أي غلط فيها، وتطلب حذف بيانات هويتك، أو تسحب موافقتك على أي إذن سبق وصرحنا بيه. ابعتلنا من صفحة التواصل بس، وهنرد عليك في مدة معقولة وننفذ طلبك.'
      : 'At any time you can ask what data we hold, request a copy, correct anything wrong in it, ask us to delete your identity data, or withdraw your consent for any permission you previously granted. Write to us through the contact page and we will respond within a reasonable time and act on your request.';
  /// PROVISIONAL-DEMO (2026-10-15, owner-ratified placeholder — final legal text replaces before release).
  String get privacyContactTitle => isAr ? 'كلمنا' : 'Contact us';
  /// PROVISIONAL-DEMO (2026-10-15, owner-ratified placeholder — final legal text replaces before release).
  String get privacyContactBody => isAr
      ? 'أي سؤال عن الخصوصية، أو أي طلب من الطلبات المذكورة فوق، ابعتلنا على {email} واكتبلنا تفاصيل طلبك، وفريق الدعم هيرد عليك ويساعدك خطوة بخطوة.'
      : 'For any privacy question — or any of the requests above — write to us at {email} with the details you need help with, and our support team will get back to you step by step.';
  /// PROVISIONAL-DEMO (2026-10-15, owner-ratified placeholder — final legal text replaces before release).
  String get privacyUpdatesNote => isAr
      ? 'ممكن نطوّر السياسة دي مع تطوير خدماتنا. أي تغيير هينزل على نفس الصفحة دي، وتاريخ آخر تحديث هيفضل معروض عليها علشان تعرف دايماً إصدار السياسة اللي بتقريها.'
      : 'This policy may evolve as our services do. Any change is posted on this same page with the date of the latest update shown on it, so you always know which version you are reading.';
}
