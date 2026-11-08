// TASK L10N-PARITY (audit 2026-10-04b)  mechanical safety net over the
// l10n monolith. APPEND-ONLY governance: this net never renames/merges
// getters; it only detects drift.
//
// MECHANISM: dart:mirrors is unavailable under flutter test, so the net is
// a SOURCE-SCAN + PINNED-NAME + EXHAUSTIVE-SWITCH design:
//   1. lib/app_strings.dart, lib/app_strings_group.dart and the R2 extension
//      files (app_strings_pack.dart / app_strings_print.dart /
//      app_strings_shop.dart) are read from disk (cwd = package root under
//      `flutter test`/melos) and scanned with regexes for `String get x =>`
//      and `List<...> get x =>`.
//   2. Found names must EXACTLY equal the pinned sets below  any
//      add/remove/rename shows as a set-difference failure.
//   3. Pinned per-file totals double as a count drift detector (append-only
//      => counts may only grow, and only with a deliberate pin bump).
//   4. `_invoke` is a hand-written exhaustive switch: every pinned name maps
//      to the real getter (List getters are joined to a String). A scanned
//      name missing from the switch hits the default throw => failure.
//      Removing a pinned getter breaks COMPILATION (loudest signal).
//   5. PARITY: every getter is invoked on AppStrings('ar') and AppStrings('en')
//      and must be non-empty in BOTH.
//   6. DUPLICATES: no two getters may return byte-identical (AR, EN) pairs
//      except the pinned allow-list below (full inventory at pin time).
//
// BLIND SPOTS (documented for the audit):
//   - Parameterized METHODS (demoHint, projects, savePercent, aiBrain,
//     monthHeader, categoryLabel, unitLabel, ...) are not getters and cannot
//     be invoked generically  their literals are NOT covered by this net.
//   - auth_error_l10n.dart physically lives in packages/adawy_auth
//     (lib/src/auth_error_l10n.dart), NOT in adawy_l10n  reported, not
//     moved (ownership). It is getter-less: a single authError(AuthErrorCode)
//     routing method whose 9 underlying getters live in app_strings.dart and
//     ARE covered below. Asserting the switch-completeness of authError()
//     itself would need a cross-package dev-dependency (banned)  it stays
//     covered by adawy_auth's own suite.
//   - The scan assumes house format `Type get name =>`; a differently
//     declared getter (e.g. `String? get`) is caught by the count pinning,
//     not by the scan regex itself.

import 'dart:io';

import 'package:adawy_l10n/app_strings.dart';
import 'package:flutter_test/flutter_test.dart';

/// Pinned string getters in lib/app_strings.dart (source-scanned name set).
const _pinnedAppStringGetters = <String>{
  'accountAddPasskey',
  // DELETE-ACCT-1 (2026-10-14): accountDeleteFailed + the 6 delete-account
  // dialog getters joined, owner-granted append-only pin bump (135 -> 142).
  'accountDeleteFailed',
  'accountLoadFailed',
  'accountPasskeyAdded',
  'accountUpdateFailed',
  'all',
  'authBiometricFailed',
  'authBiometricUnsupported',
  'authInvalidCredentials',
  'authNetworkFallback',
  'authOtpLocked',
  'authOtpWrong',
  'authPasskeyCancelled',
  'authPasskeyFailed',
  'authPasskeySignIn',
  'authPasskeyUnsupported',
  'authPatternTooShort',
  'authPatternWrong',
  'authSignupFailed',
  'authSignupUnavailable',
  'back',
  'bestSeller',
  // IMP-3 (2026-10-14): biometricReason/passwordToggle joined (OS biometric
  // prompt reason + password-visibility toggle label), owner-granted
  // append-only pin bump.
  'biometricReason',
  'bioCta',
  'bioSkip',
  'bioSubtitle',
  'bioTitle',
  'brandName',
  'brandTagline',
  'cancel',
  'changePassword',
  'changePasswordSave',
  'changePasswordSuccess',
  'coachDismiss',
  'coachDontShowAgain',
  'commonDiagnosticCode',
  'commonEmptyCta',
  'commonEmptyTitle',
  'commonErrorTitle',
  'commonRetry',
  'confirmPassword',
  'couponApplied',
  'couponCode',
  'couponInvalid',
  'deleteAccount',
  'deleteAccountAction',
  'deleteAccountBody',
  'deleteAccountProgress',
  'deleteAccountSuccess',
  'deleteAccountTitle',
  'deliveryAddress',
  'deliverySlot',
  'displayName',
  'egp',
  'editName',
  'email',
  'exportCsv',
  'exportCsvFail',
  // AUTH-CYCLE Task C (2026-10-08): fieldRequired joined (required-field
  // validation copy on the sign-up form).
  'fieldRequired',
  // AUTH-CYCLE (2026-10-08): forgot-password + sign-up + otp/session error
  // getters joined  owner-granted append-only pin bump (94 -> 109).
  'forgotPassword',
  'forgotPasswordEmailHint',
  'forgotPasswordTitle',
  'invalidEmail',
  'languageLabel',
  'loginCta',
  'loginTitle',
  'memberSince',
  'myPasskeys',
  'nameSaved',
  'newItem',
  'newPassword',
  // AUTH-CYCLE (2026-10-08): newPasswordTitle joined (distinct from
  // newPassword's AR copy  see the count-comment bump note).
  'newPasswordTitle',
  // ONBOARDING-S2c (2026-10-11): next/onboardingCta joined  the shared
  // AdawyOnboardingPage's CTA labels, owner-granted append-only pin bump.
  'next',
  'onboardingCta',
  'otpResend',
  'otpSecureNote',
  'otpSubtitle',
  'otpTitle',
  'password',
  // AUTH-CYCLE (2026-10-08): passwordMismatch/passwordTooShort joined.
  'passwordMismatch',
  'passwordToggle',
  'passwordTooShort',
  'passkeyDelete',
  'passkeyDeleteConfirmBody',
  'passkeyDeleteConfirmTitle',
  'passkeyDeleted',
  'passkeyLastUsed',
  'passkeyLastWarning',
  'passkeyNeverUsed',
  'passkeyRename',
  'passkeyRenamed',
  'passkeyRenameSave',
  'patternDots',
  'patternLockHint',
  'patternLockTitle',
  'patternSetupHint',
  'patternSetupTitle',
  'remove',
  // AUTH-CYCLE (2026-10-08): resendCode/resetCodeHint joined.
  'resendCode',
  'resetCodeHint',
  // AUTH-CYCLE (2026-10-08): otpSendFailed/otpInvalid joined (PM completing
  // the credit-interrupted Task B  the two pinned-name omissions).
  'otpInvalid',
  'otpSendFailed',
  'retail',
  'retry',
  'search',
  // AUTH-CYCLE (2026-10-08): sendCode/sessionExpired joined.
  'sendCode',
  'sessionExpired',
  'signOut',
  'signOutConfirmAction',
  'signOutConfirmBody',
  'signOutConfirmTitle',
  // AUTH-CYCLE Task C (2026-10-08): verifyCode joined (the reset-flow's
  // code-step CTA).
  'verifyCode',
  // AUTH-CYCLE (2026-10-08): signUpAction/signUpSuccessNote joined.
  // signUpTitle itself is REUSED (groupAuthCreateAccountCta  byte-identical
  // copy), signUpName/signUpEmail/signUpPassword reused too  see the count
  // comment. Only the genuinely-missing getters joined.
  'signUpAction',
  // AUTH-CYCLE Task C (2026-10-08): signUpCheckInbox joined (the
  // needsEmailConfirmation state copy on the sign-up page).
  'signUpCheckInbox',
  // ONBOARDING-S2c (2026-10-11): skip joined (the onboarding page's top-row
  // exit label), owner-granted append-only pin bump.
  'skip',
  'themeDark',
  'themeLabel',
  'themeLight',
  'themeSystem',
  'total',
  'wholesale',
  // PRIVACY-1 (2026-10-14): the 18 shared privacy-policy draft getters
  // joined, owner-granted append-only pin bump (see _pinnedCountAppStrings).
  'privacyTitle',
  'privacyIntroTitle',
  'privacyIntroBody',
  'privacyDataCollectedTitle',
  'privacyDataCollectedBody',
  'privacyPermissionsTitle',
  'privacyPermissionsBody',
  'privacyUsageTitle',
  'privacyUsageBody',
  'privacySharingTitle',
  'privacySharingBody',
  'privacyRetentionTitle',
  'privacyRetentionBody',
  'privacyRightsTitle',
  'privacyRightsBody',
  'privacyContactTitle',
  'privacyContactBody',
  'privacyUpdatesNote',
};

/// Pinned list getters in lib/app_strings.dart (`List<String>` /
/// `List<(String, String)>` types).
const _pinnedAppListGetters = <String>{'onboarding', 'tabs'};

/// Pinned string getters in lib/app_strings_group.dart (GroupStrings extension).
const _pinnedGroupGetters = <String>{
  'groupAppName',
  'groupAuthCreateAccountCta',
  'groupAuthEmailLabel',
  'groupAuthGenericError',
  'groupAuthHaveAccount',
  'groupAuthLoginCta',
  'groupAuthLoginTitle',
  'groupAuthNameLabel',
  'groupAuthNetworkError',
  'groupAuthNoAccount',
  'groupAuthPasswordLabel',
  'groupAuthSignOut',
  'groupAuthSignedOutBody',
  'groupAuthSignedOutTitle',
  'groupAuthSignupTitle',
  'groupAuthStaffChip',
  'groupAuthVerifyTitle',
  'groupChatAssignToMe',
  'groupChatCloseThread',
  'groupChatInboxEmpty',
  'groupChatInboxLoading',
  'groupChatInboxTitle',
  'groupChatLoadEarlier',
  'groupChatModeAi',
  'groupChatModeHuman',
  'groupChatNoMessages',
  'groupChatPickConversation',
  'groupChatSendError',
  'groupChatSendHint',
  'groupChatSendTooltip',
  'groupChatStaffActionDone',
  'groupChatStaffActionError',
  'groupChatStaffQueueEmpty',
  'groupChatStaffQueueTitle',
  'groupChatStatusActive',
  'groupChatStatusClosed',
  'groupChatStatusOpen',
  'groupChatStatusQueued',
  'groupChatUntitled',
  'groupCompaniesSection',
  'groupCompaniesSub',
  'groupContactCall',
  'groupContactEmail',
  'groupContactSection',
  'groupContactSub',
  'groupContactWhatsapp',
  'groupCtaContact',
  'groupCtaExplore',
  'groupDetailFactories',
  'groupDetailNotFound',
  'groupDetailStory',
  'groupFactoriesSection',
  'groupGoHome',
  'groupHeroEyebrow',
  'groupLoadError',
  'groupLocationHq',
  'groupLocationPlant',
  'groupMarkAllRead',
  'groupNavChat',
  'groupNavCompanies',
  'groupNavHome',
  'groupNotFound',
  'groupNotifChatMessage',
  'groupNotifications',
  'groupNotificationsEmpty',
  'groupOpenMaps',
  'groupOrderShop',
  'groupOurWorkSection',
  'groupProductNotFound',
  'groupProductsSection',
  'groupSearchAll',
  'groupSearchEmpty',
  'groupSearchHint',
  'groupSearchTitle',
  'groupShare',
  'groupShareProduct',
  'groupShareSiteLine',
  'groupShopMinQty',
  'groupShopQtyMultiple',
  'groupStatBusinesses',
  'groupStatClients',
  'groupStatCompanies',
  'groupStatFounded',
  'groupStatYears',
  'groupStatsSection',
  'groupTimelineSection',
  'groupTimelineSub',
  'groupTimelineToday',
  'groupViewCompanies',
};

/// Pinned string getters in lib/app_strings_pack.dart (PackStrings extension).
const _pinnedPackGetters = <String>{
  'packAboutStoryP1',
  'packAboutStoryP2',
  'packAboutStoryTitle',
  'packAboutVision',
  'packAboutVisionLabel',
  'packAdminColDate',
  'packAdminColName',
  'packAdminColProduct',
  'packAdminColRef',
  'packAdminContactSection',
  'packAdminCopied',
  'packAdminCopyEmail',
  'packAdminCopyPhone',
  'packAdminDetails',
  'packAdminEmailLabel',
  'packAdminEmpty',
  'packAdminEntry',
  'packAdminLoadError',
  'packAdminNoProduct',
  'packAdminPasswordLabel',
  'packAdminSignIn',
  'packAdminSignOut',
  'packAdminSpecSection',
  'packAdminTitle',
  'packAppName',
  'packBack',
  'packBuildYourBag',
  'packBuilderFrom',
  'packCapacity',
  'packCatBags',
  'packCatRolls',
  'packCatSpecialty',
  'packContactAdminDetails',
  'packContactAdminEmpty',
  'packContactAdminMessageSection',
  'packContactAdminMessagesTab',
  'packContactAdminQuotesTab',
  'packContactError',
  'packContactFieldEmail',
  'packContactFieldMessage',
  'packContactFieldName',
  'packContactFieldPhone',
  'packContactHeading',
  'packContactHeadingSub',
  'packContactSection',
  'packContactSendCta',
  'packContactSending',
  'packContactSuccessBody',
  'packContactSuccessHome',
  'packContactSuccessNew',
  'packContactSuccessRef',
  'packContactSuccessTitle',
  'packCtaCapabilities',
  'packCtaQuote',
  'packCtaSection',
  'packCtaSectionSub',
  'packDetailSpecs',
  'packErrEmail',
  'packErrPhone',
  'packErrRequired',
  'packExportSection',
  'packFieldCompany',
  'packFieldCountry',
  'packFieldEmail',
  'packFieldFirstName',
  'packFieldLastName',
  'packFieldNotes',
  'packFieldPhone',
  'packFilters',
  'packFooterTagline',
  'packFounded',
  'packHeroEyebrow',
  'packHeroSub',
  'packHeroTitle',
  'packIsoSection',
  'packIsoSub',
  'packLaminateSub',
  'packLaminateTitle',
  'packLeadershipSection',
  'packManagementSection',
  'packMarkAllRead',
  'packNavAbout',
  'packNavBuilder',
  'packNavCatalog',
  'packNavContact',
  'packNavHome',
  'packNext',
  'packNoResults',
  'packNotifSubmitted',
  // TOAST wave (2026-11-08): append-only pin bump 142 -> 143.
  'packNotifMarkedAllRead',
  'packNotifications',
  'packNotificationsEmpty',
  'packPartnersSection',
  'packPartnersSub',
  'packPlantsSection',
  'packPrintColors',
  'packProcessSection',
  'packProcessSub',
  'packProductsSection',
  'packSearchHint',
  'packSpecClosure',
  'packSpecColors',
  'packSpecFinish',
  'packSpecLayers',
  'packSpecMaterials',
  'packSpecSeparator',
  'packStepAbout',
  'packStepAboutSub',
  'packStepContact',
  'packStepContactSub',
  'packStepExtras',
  'packStepExtrasSub',
  'packStepFinish',
  'packStepFinishSub',
  'packStepLayers',
  'packStepLayersSub',
  'packStepMaterial',
  'packStepMaterialSub',
  'packStepOf',
  'packStepQuantity',
  'packStepQuantitySub',
  'packStepShape',
  'packStepShapeSub',
  'packStepSize',
  'packStepSizeSub',
  'packSubmitCta',
  'packSubmitError',
  'packSubmitting',
  'packSuccessBody',
  'packSuccessHome',
  'packSuccessNewQuote',
  'packSuccessRef',
  'packSuccessTitle',
  'packSummaryEmpty',
  'packSummaryTitle',
  'packUspSection',
  'packViewCatalog',
  'packWebWidth',
};

/// Pinned string getters in lib/app_strings_print.dart (PrintStrings
/// extension). The 3 printSubmit* code getters joined in
/// PRINT-BACKEND-SEAM (PM-granted atomic bundle); `server` failures keep
/// the legacy printSubmitError fallback (pinned in app_strings.dart).
const _pinnedPrintGetters = <String>{
  'printAboutStoryP1',
  'printAboutStoryTitle',
  'printAboutVision',
  'printAboutVisionLabel',
  'printAdminColDate',
  'printAdminColName',
  'printAdminColProduct',
  'printAdminColRef',
  'printAdminContactSection',
  'printAdminCopied',
  'printAdminCopyEmail',
  'printAdminCopyPhone',
  'printAdminDetails',
  'printAdminEmailLabel',
  'printAdminEmpty',
  'printAdminEntry',
  'printAdminLoadError',
  'printAdminNoProduct',
  'printAdminPasswordLabel',
  'printAdminSignIn',
  'printAdminSignOut',
  'printAdminSpecSection',
  'printAdminTitle',
  'printAppName',
  'printBack',
  'printBuilderFrom',
  'printCatDigital',
  'printCatOffset',
  'printCatSignage',
  'printCtaQuote',
  'printCustomSizeHint',
  'printCustomSizeLabel',
  'printDetailSpecs',
  'printErrEmail',
  'printErrPhone',
  'printErrRequired',
  'printFieldCompany',
  'printFieldEmail',
  'printFieldFirstName',
  'printFieldLastName',
  'printFieldNotes',
  'printFieldPhone',
  'printFilters',
  'printFooterTagline',
  'printHomeHeroSub',
  'printHomeHeroTitle',
  'printMarkAllRead',
  'printNavAbout',
  'printNavBuilder',
  'printNavCatalog',
  'printNavHome',
  'printNext',
  'printNoResults',
  'printNotifSubmitted',
  // TOAST wave (2026-11-08): append-only pin bump 89 -> 90.
  'printNotifMarkedAllRead',
  'printNotifications',
  'printNotificationsEmpty',
  'printProductsSection',
  'printSearchHint',
  'printSpecColors',
  'printSpecFinish',
  'printSpecPaper',
  'printSpecSizes',
  'printSpecTurnaround',
  'printStepContact',
  'printStepContactSub',
  'printStepFinish',
  'printStepFinishSub',
  'printStepOf',
  'printStepPaper',
  'printStepPaperSub',
  'printStepQuantity',
  'printStepQuantitySub',
  'printStepSize',
  'printStepSizeSub',
  'printSubmitCta',
  'printSubmitError',
  'printSubmitNetwork',
  'printSubmitRateLimited',
  'printSubmitRejected',
  'printSubmitting',
  'printSuccessBody',
  'printSuccessHome',
  'printSuccessNewQuote',
  'printSuccessRef',
  'printSuccessTitle',
  'printSummaryEmpty',
  'printSummaryTitle',
  'printViewCatalog',
};

/// Pinned string getters in lib/app_strings_shop.dart (ShopStrings
/// extension). The parameterized methods (shopLastSyncAgo, shopAgoMin,
/// shopAgoHours, shopAgoDays) are NOT getters  they stay in the net's
/// documented parameterized-method blind spot.
const _pinnedShopGetters = <String>{
  // SHOP-F2 THANK YOU + ABOUT (2026-10-08): 24 getters joined, owner-granted
  // append-only pin bump (117 -> 141, see _pinnedCountShop). The pages'
  // thankYouCounterCall(String,String)/thankYouShareText(String) are
  // parameterized METHODS  the net's documented blind spot, like
  // checkoutLinesCount(int).
  'aboutCtaBody',
  'aboutCtaButton',
  'aboutCtaTitle',
  'aboutHeadline',
  'aboutLead',
  'aboutNav',
  'aboutPricesBody1',
  'aboutPricesBody2',
  'aboutPricesTitle',
  'aboutReordersBody',
  'aboutReordersTitle',
  'aboutServe1Body',
  'aboutServe1Title',
  'aboutServe2Body',
  'aboutServe2Title',
  'aboutServe3Body',
  'aboutServe3Title',
  'aboutServe4Body',
  'aboutServe4Title',
  'aboutServeTitle',
  'addToQuote',
  'cartAddNote',
  'cartClearAll',
  'cartCleared',
  'cartNoteHint',
  // SHOP-F1 CHECKOUT (2026-10-08): 13 checkout-page getters joined,
  // owner-granted append-only pin bump (104 -> 117). The page's
  // checkoutLinesCount(int) is a parameterized METHOD  the net's
  // documented blind spot, like draftRestored/quoteFloor.
  'checkoutBusinessOptional',
  'checkoutEmailOptional',
  'checkoutGovernorate',
  'checkoutInvalidMobile',
  'checkoutMobile',
  'checkoutName',
  'checkoutNameLength',
  'checkoutNotes',
  'checkoutOrderSummary',
  'checkoutPaymentCod',
  'checkoutPaymentQuote',
  'checkoutPlaceOrder',
  'checkoutSelectGovernorate',
  'clearFilters',
  'coachScan',
  'copyQuoteId',
  'deliveryFee',
  'descriptionTitle',
  'draftClear',
  'historyAll',
  'historyAnytime',
  'historyToday',
  'historyWeek',
  // SHOP-F3 MARKETING HOME (2026-10-08): 37 home-page getters joined,
  // owner-granted append-only pin bump (141 -> 178, see _pinnedCountShop).
  // The page's homeCategoriesEyebrow(int) is a parameterized METHOD  the
  // net's documented blind spot, like checkoutLinesCount(int).
  'homeBrowseCta',
  'homeCategoriesHeadline',
  'homeCategoriesLead',
  'homeCtaBody',
  'homeCtaButton',
  'homeCtaHeadline',
  'homeEyebrow',
  'homeHeadline',
  'homeLead',
  'homePricingCta',
  'homePricingHeadline',
  'homePricingLead',
  'homeRailEyebrow',
  'homeRailHeadline',
  'homeScroll',
  'homeStep1Body',
  'homeStep1Title',
  'homeStep2Body',
  'homeStep2Title',
  'homeStep3Body',
  'homeStep3Title',
  'homeStep4Body',
  'homeStep4Title',
  'homeStat24h',
  'homeStatCategories',
  'homeStatLines',
  'homeStatSameDay',
  'homeTrust1Body',
  'homeTrust1Title',
  'homeTrust2Body',
  'homeTrust2Title',
  'homeTrust3Body',
  'homeTrust3Title',
  'homeTrustEyebrow',
  'homeTrustHeadline',
  'homeTrustLead',
  'homeViewAll',
  'langToggle',
  'mostOrdered',
  'noResults',
  'offline',
  'online',
  'orderCancelled',
  'orderConfirmed',
  'orderOrdered',
  'pdfCode',
  'pdfCustomer',
  'pdfDate',
  'pdfItem',
  'pdfPreview',
  'pdfPrice',
  'pdfQty',
  'pdfShare',
  'pdfShareFail',
  'productShare',
  'productZoomClose',
  // L10N-MANDATE-1 (2026-10-10): phoneHint joined via the owner's additive
  // grant  append-only pin bump (178 -> 179, see _pinnedCountShop).
  'phoneHint',
  'qtyDecrease',
  'qtyIncrease',
  'quoteCustomerName',
  'quoteCustomerPhone',
  'quoteEditQueued',
  'quoteEditSave',
  'quoteEditTitle',
  'quoteEmpty',
  'quoteIdCopied',
  'quotePdfTitle',
  'quoteSend',
  'quoteSent',
  'quoteSentQueued',
  'quoteShareCover',
  'quoteTitle',
  // TIPS-2 RATING (2026-10-11): 5 rating pre-screen getters joined,
  // owner-granted append-only pin bump (180 -> 185, see _pinnedCountShop).
  'ratingPromptTitle',
  'ratingPromptBody',
  'ratingPromptYes',
  'ratingPromptLater',
  'ratingPromptNever',
  'recentSearches',
  'relatedTitle',
  'reorder',
  'reorderMissing',
  'scanDone',
  'scanManual',
  'scanManualAdd',
  'scanManualHint',
  'scanOpenQuote',
  'scanTitle',
  'scanTorch',
  'scanUnavailable',
  'scanUnknown',
  'searchQuotes',
  'shopCoachCategorySwitcher',
  'shopFilters',
  'shopMarkAllRead',
  'shopNavAccount',
  'shopNavCart',
  'shopNavHome',
  'shopNavInvoices',
  'shopNavStore',
  'shopNoResults',
  'shopNotifQuoteStatus',
  'shopNotifQuoteSubmitted',
  // L10N-GRANT-1 (2026-10-12): joined, owner-granted append-only pin bump.
  'shopNotifUnread',
  // TOAST wave (2026-11-08): append-only pin bump 189 -> 194 (5 keys).
  'cartAdded',
  'cartView',
  'notifMarkedAllRead',
  'productShareFailed',
  'signedOutDone',
  'shopNotifYesterday',
  'shopNotifications',
  'shopNotificationsEmpty',
  'shopQuoteReceiptFailed',
  'shopQuoteReceiptQueued',
  'shopQuoteReceiptSynced',
  'shopQuoteReceiptTitle',
  'shopQuoteRetry',
  'shopQuotesEmpty',
  'shopQuotesTitle',
  'shopSyncJustNow',
  'shopTitle',
  'sortBestSellers',
  'sortDefault',
  'sortPriceAsc',
  'sortPriceDesc',
  // L10N-GRANT-1 (2026-10-12): joined, owner-granted append-only pin bump.
  'storeOpenFailed',
  'syncFailed',
  'syncNow',
  'thankYouBack',
  'thankYouOrderNumber',
  'thankYouTitle',
  'thankYouWhatsApp',
  // L10N-PERLINE (2026-10-12): joined, owner-granted append-only pin bump.
  'tierMixed',
  'undo',
  // TIPS-4 FORCE-UPDATE (2026-10-11): 5 update-gate getters joined,
  // owner-granted append-only pin bump (185 -> 190, see _pinnedCountShop).
  'updateAvailableBanner',
  'updateLater',
  'updateNow',
  'updateRequiredBody',
  'updateRequiredTitle',
  'voiceSearchDenied',
  'voiceSearchError',
  'voiceSearchHint',
  'voiceSearchListening',
  'voiceSearchOpenSettings',
  'wholesaleCheaper',
  'wholesaleItem',
};

/// Pinned list getters in lib/app_strings_pack.dart (moved sections).
/// ONBOARDING-S2c (2026-10-11): onboardingSlides joined (cold-entry copy).
const _pinnedPackListGetters = <String>{
  'onboardingSlides',
  'packCerts',
  'packExportMarkets',
  'packPlants',
  'packUsps',
};

/// Pinned list getters in lib/app_strings_shop.dart (moved sections).
/// ONBOARDING-S2c (2026-10-11): onboardingSlides joined (cold-entry copy).
/// ZD-1 (2026-10-14): aiChips/qcChecks deleted (zombie list getters, zero
/// lib usage; owner-granted deletion, pin set down 3 -> 1).
const _pinnedShopListGetters = {'onboardingSlides'};

/// Pinned totals (drift detector  append-only means these only grow).
/// P3 (2026-10-07): 60 -> 61  authOtpLocked joined (OTP attempt-limit lockout).
/// PASSKEY-AUTH (2026-10-07): 61 -> 67  6 passkey getters joined
/// (authPasskeySignIn/Unsupported/Cancelled/Failed + accountAddPasskey/
/// accountPasskeyAdded), owner-granted append-only pin bump.
/// ACCOUNT-FULL (2026-10-07): 67 -> 93  26 account getters joined
/// (sign-out confirm, passkey management, password + profile editing,
/// accountUpdateFailed/accountLoadFailed), owner-granted append-only pin
/// bump (ACCOUNT-FULL Task B).
/// ACCOUNT-FULL Task C (2026-10-07): 93 -> 94  `cancel` joined (the shared
/// dialog-cancel label), owner-granted single-getter pin bump.
/// AUTH-CYCLE (2026-10-08): 94 -> 109  15 auth-cycle getters joined
/// (forgot-password email-OTP flow, sign-up form validation copy, and the
/// otpSendFailed/otpInvalid/sessionExpired error copy), owner-granted
/// append-only pin bump. REUSED instead of added (byte-identical copy):
/// signUpName→displayName, signUpEmail→email, signUpConfirm→confirmPassword,
/// signUpTitle→groupAuthCreateAccountCta, signUpPassword→groupAuthPasswordLabel.
/// AUTH-CYCLE Task C (2026-10-08): 109 -> 112  signUpCheckInbox (the
/// needsEmailConfirmation state), verifyCode (reset code-step CTA) and
/// fieldRequired (sign-up required-field validation) joined, owner-granted
/// append-only pin bump. (SHOP-F1's 13 checkout getters belong to the SHOP
/// count below  this app count is unchanged by that wave.)
/// ONBOARDING-S2c (2026-10-11): 112 -> 115  skip/next/onboardingCta
/// joined (the shared AdawyOnboardingPage's chrome labels), owner-granted
/// append-only pin bump.
/// IMP-3 (2026-10-14): 115 -> 117  biometricReason/passwordToggle joined
/// (OS biometric-prompt reason + password-visibility toggle label),
/// owner-granted append-only pin bump.
/// PRIVACY-1 (2026-10-14): 117 -> 135  the 18 shared privacy-policy draft
/// getters joined, owner-granted append-only pin bump.
/// DELETE-ACCT-1 (2026-10-14): 135 -> 142  accountDeleteFailed + the 6
/// delete-account dialog getters joined, owner-granted append-only pin bump.
/// ZD-1 (2026-10-14): 142 -> 141  signUpSuccessNote deleted (zombie getter,
/// zero lib usage; owner-granted deletion wave, pin count DOWN).
const _pinnedCountAppStrings = 141;

/// ONBOARDING-S2c (2026-10-11): 88 -> 89  onboardingSlides joined
/// (cold-entry copy), owner-granted append-only pin bump.
const _pinnedCountGroup = 90;

/// ONBOARDING-S2c (2026-10-11): 141 -> 142  onboardingSlides joined
/// (cold-entry copy), owner-granted append-only pin bump.
const _pinnedCountPack = 143;

/// ONBOARDING-S2c (2026-10-11): 89 -> 90  onboardingSlides joined
/// (cold-entry copy), owner-granted append-only pin bump.
/// ZD-1 (2026-10-14): 90 -> 89  printBuilderSoon deleted (zombie getter,
/// zero lib usage; owner-granted deletion wave, pin count DOWN).
const _pinnedCountPrint = 90;
// SHOP-F1 CHECKOUT (2026-10-08): 104 -> 117  13 checkout-page getters
// joined, owner-granted append-only pin bump (see _pinnedShopGetters).
// SHOP-F2 THANK YOU + ABOUT (2026-10-08): 117 -> 141  24 thank-you/about
// getters joined, owner-granted append-only pin bump (see _pinnedShopGetters).
// SHOP-F3 MARKETING HOME (2026-10-08): 141 -> 178  37 home-page getters
// joined, owner-granted append-only pin bump (see _pinnedShopGetters).
// ONBOARDING-S2c (2026-10-11): 179 -> 180  onboardingSlides joined
// (cold-entry copy), owner-granted append-only pin bump.
// TIPS-2 RATING (2026-10-11): 180 -> 185  5 rating pre-screen getters
// joined, owner-granted append-only pin bump (see _pinnedShopGetters).
// TIPS-4 FORCE-UPDATE (2026-10-11): 185 -> 190  5 update-gate getters
// joined, owner-granted append-only pin bump (see _pinnedShopGetters).
// L10N-GRANT-1 (2026-10-12): 190 -> 192  shopNotifUnread/storeOpenFailed joined, owner-granted append-only pin bump.
// L10N-PERLINE (2026-10-12): 192 -> 193  tierMixed joined, owner-granted append-only pin bump.
// ZD-1 (2026-10-14): 193 -> 189  productZoom/syncRetry/qcChecks/aiChips
// deleted (zombie getters, zero lib usage; owner-granted deletion wave,
// pin count DOWN).
const _pinnedCountShop = 194;

/// Currently-known byte-identical (AR, EN) pairs, inventoried 2026-10-04.
/// Key: 'AR\u0000EN'; value: the getters sharing that pair. Append-only
/// policy: NEW entries here are a review-visible governance decision
/// (duplicates are naming debt, merged only via a separate approved task).
const _knownDuplicatePairs = <String, Set<String>>{
  // ── cross-app shared copy (shop/pack/print/group byte-identical) ──
  // TOAST wave (2026-11-08): the same confirmation wording serves shop's own
  // inbox and the shared admin page (pack + print) — intentional.
  'تم تحديد الكل كمقروء\u0000All notifications marked read': {
    'notifMarkedAllRead',
    'packNotifMarkedAllRead',
    'printNotifMarkedAllRead',
  },
  // SW-2 (2026-10-16, owner-ratified Egyptian phone rule): pack/print phone
  // errors unified on one copy — previously diverged ('valid phone' vs
  // 'at least 6 digits').
  'ادخل رقم موبايل مصري صحيح (01xxxxxxxxx)\u0000Enter a valid Egyptian mobile number (01xxxxxxxxx)':
      {'packErrPhone', 'printErrPhone'},
  'مفيش نتائج مطابقة\u0000No matching results': {
    'shopNoResults',
    'packNoResults',
    'printNoResults',
    'groupSearchEmpty',
    'groupNotFound',
  },
  'الرئيسية\u0000Home': {
    'shopNavHome',
    'packNavHome',
    'packSuccessHome',
    'packContactSuccessHome',
    'printNavHome',
    'printSuccessHome',
    'groupNavHome',
    'groupGoHome',
  },
  // SHOP-F3 (2026-10-08): homeCtaButton repeats the about closing-CTA pair
  // byte-identically (handoff json entry 6  the hero of both bands).
  'افتح الكتالوج\u0000Open the catalogue': {'aboutCtaButton', 'homeCtaButton'},
  'رجوع\u0000Back': {'back', 'packBack', 'printBack'},
  'إعادة المحاولة\u0000Retry': {'retry', 'syncRetry', 'commonRetry'},
  'الكل\u0000All': {'all', 'historyAll'},
  'مشاركة المنتج\u0000Share product': {'productShare', 'groupShareProduct'},
  'تواصل معنا\u0000Get in touch': {'groupCtaContact', 'groupContactSection'},
  // ── pack/print phase parity (the print section cloned pack copy) ──
  'اطلب عرض سعر\u0000Get a quote': {'packCtaQuote', 'printCtaQuote'},
  'سنة التأسيس\u0000Founded': {'packFounded', 'groupStatFounded'},
  'ألوان الطباعة\u0000Print colours': {
    'packPrintColors',
    'packSpecColors',
    'printSpecColors',
  },
  'من نحن\u0000About': {'packNavAbout', 'printNavAbout', 'aboutNav'},
  'دوّر على منتج…\u0000Search products…': {'packSearchHint', 'printSearchHint'},
  'الفلاتر\u0000Filters': {'packFilters', 'printFilters', 'shopFilters'},
  'التشطيب\u0000Finish': {
    'packSpecFinish',
    'packStepFinish',
    'printSpecFinish',
    'printStepFinish',
  },
  'المواصفات\u0000Specifications': {'packDetailSpecs', 'printDetailSpecs'},
  'مستوحى من\u0000Based on': {'packBuilderFrom', 'printBuilderFrom'},
  'المقاس\u0000Size': {'packStepSize', 'printStepSize'},
  'الكمية\u0000Quantity': {'packStepQuantity', 'printStepQuantity'},
  // ONBOARDING-S2c (2026-10-11): 'next' joined  the shared onboarding CTA's
  // advance label is byte-identical to pack's and print's wizard "next".
  'التالي\u0000Next': {'next', 'packNext', 'printNext'},
  'من\u0000of': {'packStepOf', 'printStepOf'},
  'لسه مفيش اختيارات  ابدأ من أول خطوة\u0000Nothing selected yet  start at step one':
      {'packSummaryEmpty', 'printSummaryEmpty'},
  'جاري الإرسال…\u0000Sending…': {
    'packSubmitting',
    'packContactSending',
    'printSubmitting',
  },
  'تعذر الإرسال  جرب تاني\u0000Could not send  please try again': {
    'packSubmitError',
    'packContactError',
    'printSubmitError',
  },
  'رقم المرجع\u0000Reference': {
    'packSuccessRef',
    'packContactSuccessRef',
    'printSuccessRef',
  },
  // ── shared form labels (pack admin/contact + print + group auth) ──
  'الاسم الأول\u0000First name': {'packFieldFirstName', 'printFieldFirstName'},
  'اسم العائلة\u0000Last name': {'packFieldLastName', 'printFieldLastName'},
  'الشركة (اختياري)\u0000Company (optional)': {
    'packFieldCompany',
    'printFieldCompany',
  },
  'البريد الإلكتروني\u0000Email': {
    'packFieldEmail',
    'packAdminEmailLabel',
    'packContactFieldEmail',
    'printFieldEmail',
    'printAdminEmailLabel',
    'groupAuthEmailLabel',
  },
  'رقم الموبايل\u0000Phone number': {
    'packFieldPhone',
    'packContactFieldPhone',
    'printFieldPhone',
  },
  'كلمة المرور\u0000Password': {
    'packAdminPasswordLabel',
    'printAdminPasswordLabel',
    'groupAuthPasswordLabel',
  },
  'تسجيل الدخول\u0000Sign in': {
    'packAdminSignIn',
    'printAdminSignIn',
    'groupAuthLoginCta',
  },
  'تسجيل الخروج\u0000Sign out': {
    'packAdminSignOut',
    'printAdminSignOut',
    'groupAuthSignOut',
    'signOut', // ACCOUNT-FULL (2026-10-07): shared label, granted pin bump
  },
  // ── print admin console (PRINT-ADMIN): byte-identical pack clone ──
  'لوحة الإدارة\u0000Admin console': {'packAdminEntry', 'printAdminEntry'},
  'عروض الأسعار الواردة\u0000Incoming quote requests': {
    'packAdminTitle',
    'printAdminTitle',
  },
  'مفيش طلبات لسه\u0000No requests yet': {'packAdminEmpty', 'printAdminEmpty'},
  'المرجع\u0000Reference': {'packAdminColRef', 'printAdminColRef'},
  'المنتج\u0000Product': {'packAdminColProduct', 'printAdminColProduct'},
  'تعذر التحميل  جرب تاني\u0000Failed to load  try again': {
    'packAdminLoadError',
    'printAdminLoadError',
  },
  'تفاصيل الطلب\u0000Request details': {
    'packAdminDetails',
    'printAdminDetails',
  },
  'المواصفات\u0000Spec': {'packAdminSpecSection', 'printAdminSpecSection'},
  'بيانات التواصل\u0000Contact': {
    'packAdminContactSection',
    'printAdminContactSection',
  },
  'نسخ الرقم\u0000Copy phone': {'packAdminCopyPhone', 'printAdminCopyPhone'},
  'نسخ البريد\u0000Copy email': {'packAdminCopyEmail', 'printAdminCopyEmail'},
  'تم النسخ\u0000Copied': {'packAdminCopied', 'printAdminCopied'},
  'بدون منتج محدد\u0000No product linked': {
    'packAdminNoProduct',
    'printAdminNoProduct',
  },
  // ── table-column labels shared with the PDF header ──
  'التاريخ\u0000Date': {'pdfDate', 'packAdminColDate', 'printAdminColDate'},
  'العميل\u0000Customer': {
    'pdfCustomer',
    'packAdminColName',
    'printAdminColName',
  },
  // ── NOTIF 2B-0 (2026-10-06): notification copy shared across apps ──
  'الإشعارات\u0000Notifications': {
    'shopNotifications',
    'groupNotifications',
    'packNotifications',
    'printNotifications',
  },
  'مفيش إشعارات لسه\u0000No notifications yet': {
    'shopNotificationsEmpty',
    'groupNotificationsEmpty',
    'packNotificationsEmpty',
    'printNotificationsEmpty',
  },
  'تحديد الكل كمقروء\u0000Mark all read': {
    'shopMarkAllRead',
    'groupMarkAllRead',
    'packMarkAllRead',
    'printMarkAllRead',
  },
  'عرض جديد\u0000New quote': {
    'shopNotifQuoteSubmitted',
    'packNotifSubmitted',
    'printNotifSubmitted',
  },
};

({Set<String> strings, Set<String> lists}) _scan(String relPath) {
  final f = File(relPath);
  if (!f.existsSync()) {
    fail(
      'l10n net could not read source: ${f.absolute.path} '
      '(cwd must be the adawy_l10n package root)',
    );
  }
  final src = f.readAsStringSync();
  return (
    strings: stringRe.allMatches(src).map((m) => m.group(1)!).toSet(),
    lists: listRe.allMatches(src).map((m) => m.group(2)!).toSet(),
  );
}

final stringRe = RegExp(r'\bString\s+get\s+(\w+)\s*=>');
final listRe = RegExp(r'\bList<(.*?)>\s+get\s+(\w+)\s*=>');

/// Exhaustive invocation: pinned name -> real getter value (lists joined).
/// A scanned-but-unwired name throws; a deleted pinned name fails to compile.
String _invoke(AppStrings s, String name) {
  switch (name) {
    case 'accountAddPasskey':
      return s.accountAddPasskey;
    case 'accountDeleteFailed':
      return s.accountDeleteFailed;
    case 'accountLoadFailed':
      return s.accountLoadFailed;
    case 'accountPasskeyAdded':
      return s.accountPasskeyAdded;
    case 'accountUpdateFailed':
      return s.accountUpdateFailed;
    // SHOP-F2 THANK YOU + ABOUT (2026-10-08): the 24 joined getters below,
    // owner-granted append-only pin bump.
    case 'aboutCtaBody':
      return s.aboutCtaBody;
    case 'aboutCtaButton':
      return s.aboutCtaButton;
    case 'aboutCtaTitle':
      return s.aboutCtaTitle;
    case 'aboutHeadline':
      return s.aboutHeadline;
    case 'aboutLead':
      return s.aboutLead;
    case 'aboutNav':
      return s.aboutNav;
    case 'aboutPricesBody1':
      return s.aboutPricesBody1;
    case 'aboutPricesBody2':
      return s.aboutPricesBody2;
    case 'aboutPricesTitle':
      return s.aboutPricesTitle;
    case 'aboutReordersBody':
      return s.aboutReordersBody;
    case 'aboutReordersTitle':
      return s.aboutReordersTitle;
    case 'aboutServe1Body':
      return s.aboutServe1Body;
    case 'aboutServe1Title':
      return s.aboutServe1Title;
    case 'aboutServe2Body':
      return s.aboutServe2Body;
    case 'aboutServe2Title':
      return s.aboutServe2Title;
    case 'aboutServe3Body':
      return s.aboutServe3Body;
    case 'aboutServe3Title':
      return s.aboutServe3Title;
    case 'aboutServe4Body':
      return s.aboutServe4Body;
    case 'aboutServe4Title':
      return s.aboutServe4Title;
    case 'aboutServeTitle':
      return s.aboutServeTitle;
    case 'addToQuote':
      return s.addToQuote;
    case 'all':
      return s.all;
    case 'authBiometricFailed':
      return s.authBiometricFailed;
    case 'authBiometricUnsupported':
      return s.authBiometricUnsupported;
    case 'authInvalidCredentials':
      return s.authInvalidCredentials;
    case 'authNetworkFallback':
      return s.authNetworkFallback;
    case 'authOtpLocked':
      return s.authOtpLocked;
    case 'authOtpWrong':
      return s.authOtpWrong;
    case 'authPasskeyCancelled':
      return s.authPasskeyCancelled;
    case 'authPasskeyFailed':
      return s.authPasskeyFailed;
    case 'authPasskeySignIn':
      return s.authPasskeySignIn;
    case 'authPasskeyUnsupported':
      return s.authPasskeyUnsupported;
    case 'authPatternTooShort':
      return s.authPatternTooShort;
    case 'authPatternWrong':
      return s.authPatternWrong;
    case 'authSignupFailed':
      return s.authSignupFailed;
    case 'authSignupUnavailable':
      return s.authSignupUnavailable;
    case 'back':
      return s.back;
    case 'bestSeller':
      return s.bestSeller;
    case 'bioCta':
      return s.bioCta;
    // IMP-3 (2026-10-14): biometricReason joined (owner-granted pin bump).
    case 'biometricReason':
      return s.biometricReason;
    case 'bioSkip':
      return s.bioSkip;
    case 'bioSubtitle':
      return s.bioSubtitle;
    case 'bioTitle':
      return s.bioTitle;
    case 'brandName':
      return s.brandName;
    case 'brandTagline':
      return s.brandTagline;
    case 'cancel':
      return s.cancel;
    case 'changePassword':
      return s.changePassword;
    case 'changePasswordSave':
      return s.changePasswordSave;
    case 'changePasswordSuccess':
      return s.changePasswordSuccess;
    case 'cartAddNote':
      return s.cartAddNote;
    case 'cartClearAll':
      return s.cartClearAll;
    case 'cartCleared':
      return s.cartCleared;
    case 'cartNoteHint':
      return s.cartNoteHint;
    case 'checkoutBusinessOptional':
      return s.checkoutBusinessOptional;
    case 'checkoutEmailOptional':
      return s.checkoutEmailOptional;
    case 'checkoutGovernorate':
      return s.checkoutGovernorate;
    case 'checkoutInvalidMobile':
      return s.checkoutInvalidMobile;
    case 'checkoutMobile':
      return s.checkoutMobile;
    case 'checkoutName':
      return s.checkoutName;
    case 'checkoutNameLength':
      return s.checkoutNameLength;
    case 'checkoutNotes':
      return s.checkoutNotes;
    case 'checkoutOrderSummary':
      return s.checkoutOrderSummary;
    case 'checkoutPaymentCod':
      return s.checkoutPaymentCod;
    case 'checkoutPaymentQuote':
      return s.checkoutPaymentQuote;
    case 'checkoutPlaceOrder':
      return s.checkoutPlaceOrder;
    case 'checkoutSelectGovernorate':
      return s.checkoutSelectGovernorate;
    case 'clearFilters':
      return s.clearFilters;
    case 'coachDismiss':
      return s.coachDismiss;
    case 'coachDontShowAgain':
      return s.coachDontShowAgain;
    case 'coachScan':
      return s.coachScan;
    case 'commonDiagnosticCode':
      return s.commonDiagnosticCode;
    case 'commonEmptyCta':
      return s.commonEmptyCta;
    case 'commonEmptyTitle':
      return s.commonEmptyTitle;
    case 'commonErrorTitle':
      return s.commonErrorTitle;
    case 'commonRetry':
      return s.commonRetry;
    case 'confirmPassword':
      return s.confirmPassword;
    case 'copyQuoteId':
      return s.copyQuoteId;
    // DELETE-ACCT-1 (2026-10-14): the six dialog getters joined.
    case 'deleteAccount':
      return s.deleteAccount;
    case 'deleteAccountAction':
      return s.deleteAccountAction;
    case 'deleteAccountBody':
      return s.deleteAccountBody;
    case 'deleteAccountProgress':
      return s.deleteAccountProgress;
    case 'deleteAccountSuccess':
      return s.deleteAccountSuccess;
    case 'deleteAccountTitle':
      return s.deleteAccountTitle;
    case 'couponApplied':
      return s.couponApplied;
    case 'couponCode':
      return s.couponCode;
    case 'couponInvalid':
      return s.couponInvalid;
    case 'deliveryAddress':
      return s.deliveryAddress;
    case 'deliveryFee':
      return s.deliveryFee;
    case 'deliverySlot':
      return s.deliverySlot;
    case 'displayName':
      return s.displayName;
    case 'descriptionTitle':
      return s.descriptionTitle;
    case 'draftClear':
      return s.draftClear;
    case 'editName':
      return s.editName;
    case 'egp':
      return s.egp;
    case 'email':
      return s.email;
    case 'exportCsv':
      return s.exportCsv;
    case 'exportCsvFail':
      return s.exportCsvFail;
    case 'fieldRequired':
      return s.fieldRequired;
    case 'forgotPassword':
      return s.forgotPassword;
    case 'forgotPasswordEmailHint':
      return s.forgotPasswordEmailHint;
    case 'forgotPasswordTitle':
      return s.forgotPasswordTitle;
    case 'invalidEmail':
      return s.invalidEmail;
    case 'groupAppName':
      return s.groupAppName;
    case 'groupAuthCreateAccountCta':
      return s.groupAuthCreateAccountCta;
    case 'groupAuthEmailLabel':
      return s.groupAuthEmailLabel;
    case 'groupAuthGenericError':
      return s.groupAuthGenericError;
    case 'groupAuthHaveAccount':
      return s.groupAuthHaveAccount;
    case 'groupAuthLoginCta':
      return s.groupAuthLoginCta;
    case 'groupAuthLoginTitle':
      return s.groupAuthLoginTitle;
    case 'groupAuthNameLabel':
      return s.groupAuthNameLabel;
    case 'groupAuthNetworkError':
      return s.groupAuthNetworkError;
    case 'groupAuthNoAccount':
      return s.groupAuthNoAccount;
    case 'groupAuthPasswordLabel':
      return s.groupAuthPasswordLabel;
    case 'groupAuthSignOut':
      return s.groupAuthSignOut;
    case 'groupAuthSignedOutBody':
      return s.groupAuthSignedOutBody;
    case 'groupAuthSignedOutTitle':
      return s.groupAuthSignedOutTitle;
    case 'groupAuthSignupTitle':
      return s.groupAuthSignupTitle;
    case 'groupAuthStaffChip':
      return s.groupAuthStaffChip;
    case 'groupAuthVerifyTitle':
      return s.groupAuthVerifyTitle;
    case 'groupChatAssignToMe':
      return s.groupChatAssignToMe;
    case 'groupChatCloseThread':
      return s.groupChatCloseThread;
    case 'groupChatInboxEmpty':
      return s.groupChatInboxEmpty;
    case 'groupChatInboxLoading':
      return s.groupChatInboxLoading;
    case 'groupChatInboxTitle':
      return s.groupChatInboxTitle;
    case 'groupChatLoadEarlier':
      return s.groupChatLoadEarlier;
    case 'groupChatModeAi':
      return s.groupChatModeAi;
    case 'groupChatModeHuman':
      return s.groupChatModeHuman;
    case 'groupChatNoMessages':
      return s.groupChatNoMessages;
    case 'groupChatPickConversation':
      return s.groupChatPickConversation;
    case 'groupChatSendError':
      return s.groupChatSendError;
    case 'groupChatSendHint':
      return s.groupChatSendHint;
    case 'groupChatSendTooltip':
      return s.groupChatSendTooltip;
    case 'groupChatStaffActionDone':
      return s.groupChatStaffActionDone;
    case 'groupChatStaffActionError':
      return s.groupChatStaffActionError;
    case 'groupChatStaffQueueEmpty':
      return s.groupChatStaffQueueEmpty;
    case 'groupChatStaffQueueTitle':
      return s.groupChatStaffQueueTitle;
    case 'groupChatStatusActive':
      return s.groupChatStatusActive;
    case 'groupChatStatusClosed':
      return s.groupChatStatusClosed;
    case 'groupChatStatusOpen':
      return s.groupChatStatusOpen;
    case 'groupChatStatusQueued':
      return s.groupChatStatusQueued;
    case 'groupChatUntitled':
      return s.groupChatUntitled;
    case 'groupCompaniesSection':
      return s.groupCompaniesSection;
    case 'groupCompaniesSub':
      return s.groupCompaniesSub;
    case 'groupContactCall':
      return s.groupContactCall;
    case 'groupContactEmail':
      return s.groupContactEmail;
    case 'groupContactSection':
      return s.groupContactSection;
    case 'groupContactSub':
      return s.groupContactSub;
    case 'groupContactWhatsapp':
      return s.groupContactWhatsapp;
    case 'groupCtaContact':
      return s.groupCtaContact;
    case 'groupCtaExplore':
      return s.groupCtaExplore;
    case 'groupDetailFactories':
      return s.groupDetailFactories;
    case 'groupDetailNotFound':
      return s.groupDetailNotFound;
    case 'groupDetailStory':
      return s.groupDetailStory;
    case 'groupFactoriesSection':
      return s.groupFactoriesSection;
    case 'groupGoHome':
      return s.groupGoHome;
    case 'groupHeroEyebrow':
      return s.groupHeroEyebrow;
    case 'groupLoadError':
      return s.groupLoadError;
    case 'groupLocationHq':
      return s.groupLocationHq;
    case 'groupLocationPlant':
      return s.groupLocationPlant;
    case 'groupMarkAllRead':
      return s.groupMarkAllRead;
    case 'groupNavChat':
      return s.groupNavChat;
    case 'groupNavCompanies':
      return s.groupNavCompanies;
    case 'groupNavHome':
      return s.groupNavHome;
    case 'groupNotFound':
      return s.groupNotFound;
    case 'groupNotifChatMessage':
      return s.groupNotifChatMessage;
    case 'groupNotifications':
      return s.groupNotifications;
    case 'groupNotificationsEmpty':
      return s.groupNotificationsEmpty;
    case 'groupOpenMaps':
      return s.groupOpenMaps;
    case 'groupOrderShop':
      return s.groupOrderShop;
    case 'groupOurWorkSection':
      return s.groupOurWorkSection;
    case 'groupProductNotFound':
      return s.groupProductNotFound;
    case 'groupProductsSection':
      return s.groupProductsSection;
    case 'groupSearchAll':
      return s.groupSearchAll;
    case 'groupSearchEmpty':
      return s.groupSearchEmpty;
    case 'groupSearchHint':
      return s.groupSearchHint;
    case 'groupSearchTitle':
      return s.groupSearchTitle;
    case 'groupShare':
      return s.groupShare;
    case 'groupShareProduct':
      return s.groupShareProduct;
    case 'groupShareSiteLine':
      return s.groupShareSiteLine;
    case 'groupShopMinQty':
      return s.groupShopMinQty;
    case 'groupShopQtyMultiple':
      return s.groupShopQtyMultiple;
    case 'groupStatBusinesses':
      return s.groupStatBusinesses;
    case 'groupStatClients':
      return s.groupStatClients;
    case 'groupStatCompanies':
      return s.groupStatCompanies;
    case 'groupStatFounded':
      return s.groupStatFounded;
    case 'groupStatYears':
      return s.groupStatYears;
    case 'groupStatsSection':
      return s.groupStatsSection;
    case 'groupTimelineSection':
      return s.groupTimelineSection;
    case 'groupTimelineSub':
      return s.groupTimelineSub;
    case 'groupTimelineToday':
      return s.groupTimelineToday;
    case 'groupViewCompanies':
      return s.groupViewCompanies;
    case 'historyAll':
      return s.historyAll;
    case 'historyAnytime':
      return s.historyAnytime;
    case 'historyToday':
      return s.historyToday;
    case 'historyWeek':
      return s.historyWeek;
    // SHOP-F3 MARKETING HOME (2026-10-08): 37 home-page getters joined.
    case 'homeBrowseCta':
      return s.homeBrowseCta;
    case 'homeCategoriesHeadline':
      return s.homeCategoriesHeadline;
    case 'homeCategoriesLead':
      return s.homeCategoriesLead;
    case 'homeCtaBody':
      return s.homeCtaBody;
    case 'homeCtaButton':
      return s.homeCtaButton;
    case 'homeCtaHeadline':
      return s.homeCtaHeadline;
    case 'homeEyebrow':
      return s.homeEyebrow;
    case 'homeHeadline':
      return s.homeHeadline;
    case 'homeLead':
      return s.homeLead;
    case 'homePricingCta':
      return s.homePricingCta;
    case 'homePricingHeadline':
      return s.homePricingHeadline;
    case 'homePricingLead':
      return s.homePricingLead;
    case 'homeRailEyebrow':
      return s.homeRailEyebrow;
    case 'homeRailHeadline':
      return s.homeRailHeadline;
    case 'homeScroll':
      return s.homeScroll;
    case 'homeStep1Body':
      return s.homeStep1Body;
    case 'homeStep1Title':
      return s.homeStep1Title;
    case 'homeStep2Body':
      return s.homeStep2Body;
    case 'homeStep2Title':
      return s.homeStep2Title;
    case 'homeStep3Body':
      return s.homeStep3Body;
    case 'homeStep3Title':
      return s.homeStep3Title;
    case 'homeStep4Body':
      return s.homeStep4Body;
    case 'homeStep4Title':
      return s.homeStep4Title;
    case 'homeStat24h':
      return s.homeStat24h;
    case 'homeStatCategories':
      return s.homeStatCategories;
    case 'homeStatLines':
      return s.homeStatLines;
    case 'homeStatSameDay':
      return s.homeStatSameDay;
    case 'homeTrust1Body':
      return s.homeTrust1Body;
    case 'homeTrust1Title':
      return s.homeTrust1Title;
    case 'homeTrust2Body':
      return s.homeTrust2Body;
    case 'homeTrust2Title':
      return s.homeTrust2Title;
    case 'homeTrust3Body':
      return s.homeTrust3Body;
    case 'homeTrust3Title':
      return s.homeTrust3Title;
    case 'homeTrustEyebrow':
      return s.homeTrustEyebrow;
    case 'homeTrustHeadline':
      return s.homeTrustHeadline;
    case 'homeTrustLead':
      return s.homeTrustLead;
    case 'homeViewAll':
      return s.homeViewAll;
    case 'langToggle':
      return s.langToggle;
    case 'languageLabel':
      return s.languageLabel;
    case 'loginCta':
      return s.loginCta;
    case 'loginTitle':
      return s.loginTitle;
    case 'memberSince':
      return s.memberSince;
    case 'mostOrdered':
      return s.mostOrdered;
    case 'myPasskeys':
      return s.myPasskeys;
    case 'nameSaved':
      return s.nameSaved;
    case 'newItem':
      return s.newItem;
    case 'newPassword':
      return s.newPassword;
    case 'newPasswordTitle':
      return s.newPasswordTitle;
    case 'next':
      return s.next;
    case 'noResults':
      return s.noResults;
    case 'offline':
      return s.offline;
    case 'onboarding':
      return s.onboarding.map((e) => '${e.$1}\u0000${e.$2}').join('\u0001');
    case 'onboardingCta':
      return s.onboardingCta;
    case 'onboardingSlides':
      // ONBOARDING-S2c: the four app extensions all declare this getter —
      // implicit access is ambiguous_extension_member_access, so one
      // extension applies explicitly. Compile-checked mirror only: per-app
      // LIST getters never reach this switch (the PARITY/duplicate loops
      // iterate per-app .strings + the base .lists); deleting the shop
      // getter breaks compilation  the loudest signal the net can give.
      return ShopStrings(
        s,
      ).onboardingSlides.map((e) => '${e.$1}\u0000${e.$2}').join('\u0001');
    case 'online':
      return s.online;
    case 'orderCancelled':
      return s.orderCancelled;
    case 'orderConfirmed':
      return s.orderConfirmed;
    case 'orderOrdered':
      return s.orderOrdered;
    case 'otpInvalid':
      return s.otpInvalid;
    case 'otpResend':
      return s.otpResend;
    case 'otpSecureNote':
      return s.otpSecureNote;
    case 'otpSendFailed':
      return s.otpSendFailed;
    case 'otpSubtitle':
      return s.otpSubtitle;
    case 'otpTitle':
      return s.otpTitle;
    case 'packAboutStoryP1':
      return s.packAboutStoryP1;
    case 'packAboutStoryP2':
      return s.packAboutStoryP2;
    case 'packAboutStoryTitle':
      return s.packAboutStoryTitle;
    case 'packAboutVision':
      return s.packAboutVision;
    case 'packAboutVisionLabel':
      return s.packAboutVisionLabel;
    case 'packAdminColDate':
      return s.packAdminColDate;
    case 'packAdminColName':
      return s.packAdminColName;
    case 'packAdminColProduct':
      return s.packAdminColProduct;
    case 'packAdminColRef':
      return s.packAdminColRef;
    case 'packAdminContactSection':
      return s.packAdminContactSection;
    case 'packAdminCopied':
      return s.packAdminCopied;
    case 'packAdminCopyEmail':
      return s.packAdminCopyEmail;
    case 'packAdminCopyPhone':
      return s.packAdminCopyPhone;
    case 'packAdminDetails':
      return s.packAdminDetails;
    case 'packAdminEmailLabel':
      return s.packAdminEmailLabel;
    case 'packAdminEmpty':
      return s.packAdminEmpty;
    case 'packAdminEntry':
      return s.packAdminEntry;
    case 'packAdminLoadError':
      return s.packAdminLoadError;
    case 'packAdminNoProduct':
      return s.packAdminNoProduct;
    case 'packAdminPasswordLabel':
      return s.packAdminPasswordLabel;
    case 'packAdminSignIn':
      return s.packAdminSignIn;
    case 'packAdminSignOut':
      return s.packAdminSignOut;
    case 'packAdminSpecSection':
      return s.packAdminSpecSection;
    case 'packAdminTitle':
      return s.packAdminTitle;
    case 'packAppName':
      return s.packAppName;
    case 'packBack':
      return s.packBack;
    case 'packBuildYourBag':
      return s.packBuildYourBag;
    case 'packBuilderFrom':
      return s.packBuilderFrom;
    case 'packCapacity':
      return s.packCapacity;
    case 'packCatBags':
      return s.packCatBags;
    case 'packCatRolls':
      return s.packCatRolls;
    case 'packCatSpecialty':
      return s.packCatSpecialty;
    case 'packCerts':
      return s.packCerts.map((e) => '${e.$1}\u0000${e.$2}').join('\u0001');
    case 'packErrEmail':
      return s.packErrEmail;
    case 'packErrPhone':
      return s.packErrPhone;
    case 'packErrRequired':
      return s.packErrRequired;
    case 'packContactAdminDetails':
      return s.packContactAdminDetails;
    case 'packContactAdminEmpty':
      return s.packContactAdminEmpty;
    case 'packContactAdminMessageSection':
      return s.packContactAdminMessageSection;
    case 'packContactAdminMessagesTab':
      return s.packContactAdminMessagesTab;
    case 'packContactAdminQuotesTab':
      return s.packContactAdminQuotesTab;
    case 'packContactError':
      return s.packContactError;
    case 'packContactFieldEmail':
      return s.packContactFieldEmail;
    case 'packContactFieldMessage':
      return s.packContactFieldMessage;
    case 'packContactFieldName':
      return s.packContactFieldName;
    case 'packContactFieldPhone':
      return s.packContactFieldPhone;
    case 'packContactHeading':
      return s.packContactHeading;
    case 'packContactHeadingSub':
      return s.packContactHeadingSub;
    case 'packContactSection':
      return s.packContactSection;
    case 'packContactSendCta':
      return s.packContactSendCta;
    case 'packContactSending':
      return s.packContactSending;
    case 'packContactSuccessBody':
      return s.packContactSuccessBody;
    case 'packContactSuccessHome':
      return s.packContactSuccessHome;
    case 'packContactSuccessNew':
      return s.packContactSuccessNew;
    case 'packContactSuccessRef':
      return s.packContactSuccessRef;
    case 'packContactSuccessTitle':
      return s.packContactSuccessTitle;
    case 'packCtaCapabilities':
      return s.packCtaCapabilities;
    case 'packCtaQuote':
      return s.packCtaQuote;
    case 'packCtaSection':
      return s.packCtaSection;
    case 'packCtaSectionSub':
      return s.packCtaSectionSub;
    case 'packDetailSpecs':
      return s.packDetailSpecs;
    case 'packExportMarkets':
      return s.packExportMarkets.join('\u0001');
    case 'packExportSection':
      return s.packExportSection;
    case 'packFieldCompany':
      return s.packFieldCompany;
    case 'packFieldCountry':
      return s.packFieldCountry;
    case 'packFieldEmail':
      return s.packFieldEmail;
    case 'packFieldFirstName':
      return s.packFieldFirstName;
    case 'packFieldLastName':
      return s.packFieldLastName;
    case 'packFieldNotes':
      return s.packFieldNotes;
    case 'packFieldPhone':
      return s.packFieldPhone;
    case 'packFilters':
      return s.packFilters;
    case 'packFooterTagline':
      return s.packFooterTagline;
    case 'packFounded':
      return s.packFounded;
    case 'packHeroEyebrow':
      return s.packHeroEyebrow;
    case 'packHeroSub':
      return s.packHeroSub;
    case 'packHeroTitle':
      return s.packHeroTitle;
    case 'packIsoSection':
      return s.packIsoSection;
    case 'packIsoSub':
      return s.packIsoSub;
    case 'packLaminateSub':
      return s.packLaminateSub;
    case 'packLaminateTitle':
      return s.packLaminateTitle;
    case 'packLeadershipSection':
      return s.packLeadershipSection;
    case 'packManagementSection':
      return s.packManagementSection;
    case 'packMarkAllRead':
      return s.packMarkAllRead;
    case 'packNavAbout':
      return s.packNavAbout;
    case 'packNavBuilder':
      return s.packNavBuilder;
    case 'packNavCatalog':
      return s.packNavCatalog;
    case 'packNavContact':
      return s.packNavContact;
    case 'packNavHome':
      return s.packNavHome;
    case 'packNext':
      return s.packNext;
    case 'packNoResults':
      return s.packNoResults;
    case 'packNotifSubmitted':
      return s.packNotifSubmitted;
    case 'packNotifMarkedAllRead':
      return s.packNotifMarkedAllRead;
    case 'packNotifications':
      return s.packNotifications;
    case 'packNotificationsEmpty':
      return s.packNotificationsEmpty;
    case 'packPartnersSection':
      return s.packPartnersSection;
    case 'packPartnersSub':
      return s.packPartnersSub;
    case 'packPlants':
      return s.packPlants.map((e) => '${e.$1}\u0000${e.$2}').join('\u0001');
    case 'packPlantsSection':
      return s.packPlantsSection;
    case 'packPrintColors':
      return s.packPrintColors;
    case 'packProcessSection':
      return s.packProcessSection;
    case 'packProcessSub':
      return s.packProcessSub;
    case 'packProductsSection':
      return s.packProductsSection;
    case 'packSearchHint':
      return s.packSearchHint;
    case 'packSpecClosure':
      return s.packSpecClosure;
    case 'packSpecColors':
      return s.packSpecColors;
    case 'packSpecFinish':
      return s.packSpecFinish;
    case 'packSpecLayers':
      return s.packSpecLayers;
    case 'packSpecMaterials':
      return s.packSpecMaterials;
    case 'packSpecSeparator':
      return s.packSpecSeparator;
    case 'packStepAbout':
      return s.packStepAbout;
    case 'packStepAboutSub':
      return s.packStepAboutSub;
    case 'packStepContact':
      return s.packStepContact;
    case 'packStepContactSub':
      return s.packStepContactSub;
    case 'packStepExtras':
      return s.packStepExtras;
    case 'packStepExtrasSub':
      return s.packStepExtrasSub;
    case 'packStepFinish':
      return s.packStepFinish;
    case 'packStepFinishSub':
      return s.packStepFinishSub;
    case 'packStepLayers':
      return s.packStepLayers;
    case 'packStepLayersSub':
      return s.packStepLayersSub;
    case 'packStepMaterial':
      return s.packStepMaterial;
    case 'packStepMaterialSub':
      return s.packStepMaterialSub;
    case 'packStepOf':
      return s.packStepOf;
    case 'packStepQuantity':
      return s.packStepQuantity;
    case 'packStepQuantitySub':
      return s.packStepQuantitySub;
    case 'packStepShape':
      return s.packStepShape;
    case 'packStepShapeSub':
      return s.packStepShapeSub;
    case 'packStepSize':
      return s.packStepSize;
    case 'packStepSizeSub':
      return s.packStepSizeSub;
    case 'packSubmitCta':
      return s.packSubmitCta;
    case 'packSubmitError':
      return s.packSubmitError;
    case 'packSubmitting':
      return s.packSubmitting;
    case 'packSuccessBody':
      return s.packSuccessBody;
    case 'packSuccessHome':
      return s.packSuccessHome;
    case 'packSuccessNewQuote':
      return s.packSuccessNewQuote;
    case 'packSuccessRef':
      return s.packSuccessRef;
    case 'packSuccessTitle':
      return s.packSuccessTitle;
    case 'packSummaryEmpty':
      return s.packSummaryEmpty;
    case 'packSummaryTitle':
      return s.packSummaryTitle;
    case 'packUspSection':
      return s.packUspSection;
    case 'packUsps':
      return s.packUsps.map((e) => '${e.$1}\u0000${e.$2}').join('\u0001');
    case 'packViewCatalog':
      return s.packViewCatalog;
    case 'packWebWidth':
      return s.packWebWidth;
    case 'password':
      return s.password;
    case 'passwordMismatch':
      return s.passwordMismatch;
    // IMP-3 (2026-10-14): passwordToggle joined (owner-granted pin bump).
    case 'passwordToggle':
      return s.passwordToggle;
    case 'passwordTooShort':
      return s.passwordTooShort;
    case 'passkeyDelete':
      return s.passkeyDelete;
    case 'passkeyDeleteConfirmBody':
      return s.passkeyDeleteConfirmBody;
    case 'passkeyDeleteConfirmTitle':
      return s.passkeyDeleteConfirmTitle;
    case 'passkeyDeleted':
      return s.passkeyDeleted;
    case 'passkeyLastUsed':
      return s.passkeyLastUsed;
    case 'passkeyLastWarning':
      return s.passkeyLastWarning;
    case 'passkeyNeverUsed':
      return s.passkeyNeverUsed;
    case 'passkeyRename':
      return s.passkeyRename;
    case 'passkeyRenamed':
      return s.passkeyRenamed;
    case 'passkeyRenameSave':
      return s.passkeyRenameSave;
    case 'patternDots':
      return s.patternDots;
    case 'patternLockHint':
      return s.patternLockHint;
    case 'patternLockTitle':
      return s.patternLockTitle;
    case 'patternSetupHint':
      return s.patternSetupHint;
    case 'patternSetupTitle':
      return s.patternSetupTitle;
    case 'pdfCode':
      return s.pdfCode;
    case 'pdfCustomer':
      return s.pdfCustomer;
    case 'pdfDate':
      return s.pdfDate;
    case 'pdfItem':
      return s.pdfItem;
    case 'pdfPreview':
      return s.pdfPreview;
    case 'pdfPrice':
      return s.pdfPrice;
    case 'pdfQty':
      return s.pdfQty;
    case 'pdfShare':
      return s.pdfShare;
    case 'pdfShareFail':
      return s.pdfShareFail;
    case 'printAdminColDate':
      return s.printAdminColDate;
    case 'printAdminColName':
      return s.printAdminColName;
    case 'printAdminColProduct':
      return s.printAdminColProduct;
    case 'printAdminColRef':
      return s.printAdminColRef;
    case 'printAdminContactSection':
      return s.printAdminContactSection;
    case 'printAdminCopied':
      return s.printAdminCopied;
    case 'printAdminCopyEmail':
      return s.printAdminCopyEmail;
    case 'printAdminCopyPhone':
      return s.printAdminCopyPhone;
    case 'printAdminDetails':
      return s.printAdminDetails;
    case 'printAdminEmailLabel':
      return s.printAdminEmailLabel;
    case 'printAdminEmpty':
      return s.printAdminEmpty;
    case 'printAdminEntry':
      return s.printAdminEntry;
    case 'printAdminLoadError':
      return s.printAdminLoadError;
    case 'printAdminNoProduct':
      return s.printAdminNoProduct;
    case 'printAdminPasswordLabel':
      return s.printAdminPasswordLabel;
    case 'printAdminSignIn':
      return s.printAdminSignIn;
    case 'printAdminSignOut':
      return s.printAdminSignOut;
    case 'printAdminSpecSection':
      return s.printAdminSpecSection;
    case 'printAdminTitle':
      return s.printAdminTitle;
    case 'printAboutStoryP1':
      return s.printAboutStoryP1;
    case 'printAboutStoryTitle':
      return s.printAboutStoryTitle;
    case 'printAboutVision':
      return s.printAboutVision;
    case 'printAboutVisionLabel':
      return s.printAboutVisionLabel;
    case 'printAppName':
      return s.printAppName;
    case 'printBack':
      return s.printBack;
    case 'printBuilderFrom':
      return s.printBuilderFrom;
    case 'printCatDigital':
      return s.printCatDigital;
    case 'printCatOffset':
      return s.printCatOffset;
    case 'printCatSignage':
      return s.printCatSignage;
    case 'printCtaQuote':
      return s.printCtaQuote;
    case 'printCustomSizeHint':
      return s.printCustomSizeHint;
    case 'printCustomSizeLabel':
      return s.printCustomSizeLabel;
    case 'printDetailSpecs':
      return s.printDetailSpecs;
    case 'printErrEmail':
      return s.printErrEmail;
    case 'printErrPhone':
      return s.printErrPhone;
    case 'printErrRequired':
      return s.printErrRequired;
    case 'printFieldCompany':
      return s.printFieldCompany;
    case 'printFieldEmail':
      return s.printFieldEmail;
    case 'printFieldFirstName':
      return s.printFieldFirstName;
    case 'printFieldLastName':
      return s.printFieldLastName;
    case 'printFieldNotes':
      return s.printFieldNotes;
    case 'printFieldPhone':
      return s.printFieldPhone;
    case 'printFilters':
      return s.printFilters;
    case 'printFooterTagline':
      return s.printFooterTagline;
    case 'printHomeHeroSub':
      return s.printHomeHeroSub;
    case 'printHomeHeroTitle':
      return s.printHomeHeroTitle;
    case 'printMarkAllRead':
      return s.printMarkAllRead;
    case 'printNavAbout':
      return s.printNavAbout;
    case 'printNavBuilder':
      return s.printNavBuilder;
    case 'printNavCatalog':
      return s.printNavCatalog;
    case 'printNavHome':
      return s.printNavHome;
    case 'printNext':
      return s.printNext;
    case 'printNoResults':
      return s.printNoResults;
    case 'printNotifSubmitted':
      return s.printNotifSubmitted;
    case 'printNotifMarkedAllRead':
      return s.printNotifMarkedAllRead;
    case 'printNotifications':
      return s.printNotifications;
    case 'printNotificationsEmpty':
      return s.printNotificationsEmpty;
    case 'printProductsSection':
      return s.printProductsSection;
    case 'printSearchHint':
      return s.printSearchHint;
    case 'printSpecColors':
      return s.printSpecColors;
    case 'printSpecFinish':
      return s.printSpecFinish;
    case 'printSpecPaper':
      return s.printSpecPaper;
    case 'printSpecSizes':
      return s.printSpecSizes;
    case 'printSpecTurnaround':
      return s.printSpecTurnaround;
    case 'printStepContact':
      return s.printStepContact;
    case 'printStepContactSub':
      return s.printStepContactSub;
    case 'printStepFinish':
      return s.printStepFinish;
    case 'printStepFinishSub':
      return s.printStepFinishSub;
    case 'printStepOf':
      return s.printStepOf;
    case 'printStepPaper':
      return s.printStepPaper;
    case 'printStepPaperSub':
      return s.printStepPaperSub;
    case 'printStepQuantity':
      return s.printStepQuantity;
    case 'printStepQuantitySub':
      return s.printStepQuantitySub;
    case 'printStepSize':
      return s.printStepSize;
    case 'printStepSizeSub':
      return s.printStepSizeSub;
    case 'printSubmitCta':
      return s.printSubmitCta;
    case 'printSubmitError':
      return s.printSubmitError;
    case 'printSubmitNetwork':
      return s.printSubmitNetwork;
    case 'printSubmitRateLimited':
      return s.printSubmitRateLimited;
    case 'printSubmitRejected':
      return s.printSubmitRejected;
    case 'printSubmitting':
      return s.printSubmitting;
    case 'printSuccessBody':
      return s.printSuccessBody;
    case 'printSuccessHome':
      return s.printSuccessHome;
    case 'printSuccessNewQuote':
      return s.printSuccessNewQuote;
    case 'printSuccessRef':
      return s.printSuccessRef;
    case 'printSuccessTitle':
      return s.printSuccessTitle;
    case 'printSummaryEmpty':
      return s.printSummaryEmpty;
    case 'printSummaryTitle':
      return s.printSummaryTitle;
    case 'printViewCatalog':
      return s.printViewCatalog;
    case 'privacyTitle':
      return s.privacyTitle;
    case 'privacyIntroTitle':
      return s.privacyIntroTitle;
    case 'privacyIntroBody':
      return s.privacyIntroBody;
    case 'privacyDataCollectedTitle':
      return s.privacyDataCollectedTitle;
    case 'privacyDataCollectedBody':
      return s.privacyDataCollectedBody;
    case 'privacyPermissionsTitle':
      return s.privacyPermissionsTitle;
    case 'privacyPermissionsBody':
      return s.privacyPermissionsBody;
    case 'privacyUsageTitle':
      return s.privacyUsageTitle;
    case 'privacyUsageBody':
      return s.privacyUsageBody;
    case 'privacySharingTitle':
      return s.privacySharingTitle;
    case 'privacySharingBody':
      return s.privacySharingBody;
    case 'privacyRetentionTitle':
      return s.privacyRetentionTitle;
    case 'privacyRetentionBody':
      return s.privacyRetentionBody;
    case 'privacyRightsTitle':
      return s.privacyRightsTitle;
    case 'privacyRightsBody':
      return s.privacyRightsBody;
    case 'privacyContactTitle':
      return s.privacyContactTitle;
    case 'privacyContactBody':
      return s.privacyContactBody;
    case 'privacyUpdatesNote':
      return s.privacyUpdatesNote;
    case 'productShare':
      return s.productShare;
    case 'productZoomClose':
      return s.productZoomClose;
    case 'phoneHint':
      return s.phoneHint;
    case 'qtyDecrease':
      return s.qtyDecrease;
    case 'qtyIncrease':
      return s.qtyIncrease;
    case 'quoteCustomerName':
      return s.quoteCustomerName;
    case 'quoteCustomerPhone':
      return s.quoteCustomerPhone;
    case 'quoteEditQueued':
      return s.quoteEditQueued;
    case 'quoteEditSave':
      return s.quoteEditSave;
    case 'quoteEditTitle':
      return s.quoteEditTitle;
    case 'quoteEmpty':
      return s.quoteEmpty;
    case 'quoteIdCopied':
      return s.quoteIdCopied;
    case 'quotePdfTitle':
      return s.quotePdfTitle;
    case 'quoteSend':
      return s.quoteSend;
    case 'quoteSent':
      return s.quoteSent;
    case 'quoteSentQueued':
      return s.quoteSentQueued;
    case 'quoteShareCover':
      return s.quoteShareCover;
    case 'quoteTitle':
      return s.quoteTitle;
    // TIPS-2 RATING (2026-10-11): the 5 joined getters below,
    // owner-granted append-only pin bump.
    case 'ratingPromptTitle':
      return s.ratingPromptTitle;
    case 'ratingPromptBody':
      return s.ratingPromptBody;
    case 'ratingPromptYes':
      return s.ratingPromptYes;
    case 'ratingPromptLater':
      return s.ratingPromptLater;
    case 'ratingPromptNever':
      return s.ratingPromptNever;
    case 'recentSearches':
      return s.recentSearches;
    case 'relatedTitle':
      return s.relatedTitle;
    case 'remove':
      return s.remove;
    case 'reorder':
      return s.reorder;
    case 'reorderMissing':
      return s.reorderMissing;
    case 'resendCode':
      return s.resendCode;
    case 'resetCodeHint':
      return s.resetCodeHint;
    case 'retail':
      return s.retail;
    case 'retry':
      return s.retry;
    case 'scanDone':
      return s.scanDone;
    case 'scanManual':
      return s.scanManual;
    case 'scanManualAdd':
      return s.scanManualAdd;
    case 'scanManualHint':
      return s.scanManualHint;
    case 'scanOpenQuote':
      return s.scanOpenQuote;
    case 'scanTitle':
      return s.scanTitle;
    case 'scanTorch':
      return s.scanTorch;
    case 'scanUnavailable':
      return s.scanUnavailable;
    case 'scanUnknown':
      return s.scanUnknown;
    case 'search':
      return s.search;
    case 'searchQuotes':
      return s.searchQuotes;
    case 'sendCode':
      return s.sendCode;
    case 'sessionExpired':
      return s.sessionExpired;
    case 'shopCoachCategorySwitcher':
      return s.shopCoachCategorySwitcher;
    case 'shopFilters':
      return s.shopFilters;
    case 'shopMarkAllRead':
      return s.shopMarkAllRead;
    case 'shopNavAccount':
      return s.shopNavAccount;
    case 'shopNavCart':
      return s.shopNavCart;
    case 'shopNavHome':
      return s.shopNavHome;
    case 'shopNavInvoices':
      return s.shopNavInvoices;
    case 'shopNavStore':
      return s.shopNavStore;
    case 'shopNoResults':
      return s.shopNoResults;
    case 'shopNotifQuoteStatus':
      return s.shopNotifQuoteStatus;
    case 'shopNotifQuoteSubmitted':
      return s.shopNotifQuoteSubmitted;
    case 'shopNotifUnread':
      return s.shopNotifUnread;
    case 'cartAdded':
      return s.cartAdded;
    case 'cartView':
      return s.cartView;
    case 'notifMarkedAllRead':
      return s.notifMarkedAllRead;
    case 'productShareFailed':
      return s.productShareFailed;
    case 'signedOutDone':
      return s.signedOutDone;
    case 'shopNotifYesterday':
      return s.shopNotifYesterday;
    case 'shopNotifications':
      return s.shopNotifications;
    case 'shopNotificationsEmpty':
      return s.shopNotificationsEmpty;
    case 'shopQuoteReceiptFailed':
      return s.shopQuoteReceiptFailed;
    case 'shopQuoteReceiptQueued':
      return s.shopQuoteReceiptQueued;
    case 'shopQuoteReceiptSynced':
      return s.shopQuoteReceiptSynced;
    case 'shopQuoteReceiptTitle':
      return s.shopQuoteReceiptTitle;
    case 'shopQuoteRetry':
      return s.shopQuoteRetry;
    case 'shopQuotesEmpty':
      return s.shopQuotesEmpty;
    case 'shopQuotesTitle':
      return s.shopQuotesTitle;
    case 'shopSyncJustNow':
      return s.shopSyncJustNow;
    case 'shopTitle':
      return s.shopTitle;
    case 'signOut':
      return s.signOut;
    case 'signOutConfirmAction':
      return s.signOutConfirmAction;
    case 'signOutConfirmBody':
      return s.signOutConfirmBody;
    case 'signOutConfirmTitle':
      return s.signOutConfirmTitle;
    case 'signUpAction':
      return s.signUpAction;
    case 'signUpCheckInbox':
      return s.signUpCheckInbox;
    case 'skip':
      return s.skip;
    case 'sortBestSellers':
      return s.sortBestSellers;
    case 'sortDefault':
      return s.sortDefault;
    case 'sortPriceAsc':
      return s.sortPriceAsc;
    case 'sortPriceDesc':
      return s.sortPriceDesc;
    case 'storeOpenFailed':
      return s.storeOpenFailed;
    case 'syncFailed':
      return s.syncFailed;
    case 'syncNow':
      return s.syncNow;
    case 'tabs':
      return s.tabs.join('\u0001');
    case 'thankYouBack':
      return s.thankYouBack;
    case 'thankYouOrderNumber':
      return s.thankYouOrderNumber;
    case 'thankYouTitle':
      return s.thankYouTitle;
    case 'thankYouWhatsApp':
      return s.thankYouWhatsApp;
    case 'themeDark':
      return s.themeDark;
    case 'themeLabel':
      return s.themeLabel;
    case 'themeLight':
      return s.themeLight;
    case 'themeSystem':
      return s.themeSystem;
    case 'tierMixed':
      return s.tierMixed;
    case 'total':
      return s.total;
    case 'undo':
      return s.undo;
    // TIPS-4 FORCE-UPDATE (2026-10-11): 5 update-gate getters joined,
    // owner-granted append-only pin bump (185 -> 190, see _pinnedCountShop).
    case 'updateAvailableBanner':
      return s.updateAvailableBanner;
    case 'updateLater':
      return s.updateLater;
    case 'updateNow':
      return s.updateNow;
    case 'updateRequiredBody':
      return s.updateRequiredBody;
    case 'updateRequiredTitle':
      return s.updateRequiredTitle;
    case 'verifyCode':
      return s.verifyCode;
    case 'voiceSearchDenied':
      return s.voiceSearchDenied;
    case 'voiceSearchError':
      return s.voiceSearchError;
    case 'voiceSearchHint':
      return s.voiceSearchHint;
    case 'voiceSearchListening':
      return s.voiceSearchListening;
    case 'voiceSearchOpenSettings':
      return s.voiceSearchOpenSettings;
    case 'wholesale':
      return s.wholesale;
    case 'wholesaleCheaper':
      return s.wholesaleCheaper;
    case 'wholesaleItem':
      return s.wholesaleItem;
  }
  throw StateError('getter not wired into the l10n parity net switch: $name');
}

final app = _scan('lib/app_strings.dart');
final groupScan = _scan('lib/app_strings_group.dart');
final packScan = _scan('lib/app_strings_pack.dart');
final printScan = _scan('lib/app_strings_print.dart');
final shopScan = _scan('lib/app_strings_shop.dart');

void main() {
  group('L10N-PARITY net (source scan + pinned names + exhaustive switch)', () {
    test('source scan matches the pinned getter name sets', () {
      expect(
        app.lists,
        _pinnedAppListGetters,
        reason: 'app_strings.dart list getters drifted',
      );
      expect(
        app.strings,
        _pinnedAppStringGetters,
        reason: 'app_strings.dart string getters drifted',
      );
      expect(
        groupScan.strings,
        _pinnedGroupGetters,
        reason: 'app_strings_group.dart getters drifted',
      );
      expect(
        groupScan.lists,
        // ONBOARDING-S2c (2026-10-11): was isEmpty  onboardingSlides is
        // group's first list getter; the empty-pin converted to a set.
        {'onboardingSlides'},
        reason: 'app_strings_group.dart list getters drifted',
      );
      expect(
        packScan.strings,
        _pinnedPackGetters,
        reason: 'app_strings_pack.dart getters drifted',
      );
      expect(
        printScan.strings,
        _pinnedPrintGetters,
        reason: 'app_strings_print.dart getters drifted',
      );
      expect(
        shopScan.strings,
        _pinnedShopGetters,
        reason: 'app_strings_shop.dart getters drifted',
      );
      expect(
        packScan.lists,
        _pinnedPackListGetters,
        reason: 'app_strings_pack.dart list getters drifted',
      );
      expect(
        printScan.lists,
        // ONBOARDING-S2c (2026-10-11): was isEmpty  onboardingSlides is
        // print's first list getter; the empty-pin converted to a set.
        {'onboardingSlides'},
        reason: 'app_strings_print.dart list getters drifted',
      );
      expect(
        shopScan.lists,
        _pinnedShopListGetters,
        reason: 'app_strings_shop.dart list getters drifted',
      );
    });

    test(
      'pinned total-getter counts per file (append-only drift detector)',
      () {
        expect(
          app.strings.length + app.lists.length,
          _pinnedCountAppStrings,
          reason: 'app_strings.dart getter count drifted',
        );
        expect(
          groupScan.strings.length + groupScan.lists.length,
          _pinnedCountGroup,
          reason: 'app_strings_group.dart getter count drifted',
        );
        expect(
          packScan.strings.length + packScan.lists.length,
          _pinnedCountPack,
          reason: 'app_strings_pack.dart getter count drifted',
        );
        expect(
          printScan.strings.length + printScan.lists.length,
          _pinnedCountPrint,
          reason: 'app_strings_print.dart getter count drifted',
        );
        expect(
          shopScan.strings.length + shopScan.lists.length,
          _pinnedCountShop,
          reason: 'app_strings_shop.dart getter count drifted',
        );
      },
    );

    test('PARITY: every getter yields non-empty AR and non-empty EN', () {
      final ar = const AppStrings('ar');
      final en = const AppStrings('en');
      final empty = <String, List<String>>{};
      for (final name in [
        ...app.strings,
        ...app.lists,
        ...groupScan.strings,
        ...packScan.strings,
        ...printScan.strings,
        ...shopScan.strings,
      ]) {
        final arValue = _invoke(ar, name);
        final enValue = _invoke(en, name);
        if (arValue.trim().isEmpty || enValue.trim().isEmpty) {
          empty[name] = [
            if (arValue.trim().isEmpty) 'AR',
            if (enValue.trim().isEmpty) 'EN',
          ];
        }
      }
      expect(
        empty,
        isEmpty,
        reason:
            'getters with an empty localization side: '
            '${empty.entries.map((e) => '${e.key} missing ${e.value.join('+')}').join(', ')}',
      );
    });

    test(
      'NO NEW duplicate-values: byte-identical (AR, EN) pairs beyond the pinned allow-list',
      () {
        final ar = const AppStrings('ar');
        final en = const AppStrings('en');
        final byPair = <String, Set<String>>{};
        for (final name in [
          ...app.strings,
          ...app.lists,
          ...groupScan.strings,
          ...packScan.strings,
          ...printScan.strings,
          ...shopScan.strings,
        ]) {
          final key = '${_invoke(ar, name)}\u0000${_invoke(en, name)}';
          (byPair[key] ??= {}).add(name);
        }
        final actualDupes = Map.fromEntries(
          byPair.entries.where((e) => e.value.length > 1),
        );
        final unexpected = <String, Set<String>>{};
        for (final entry in actualDupes.entries) {
          final pinnedNames =
              _knownDuplicatePairs[entry.key] ?? const <String>{};
          if (!pinnedNames.containsAll(entry.value)) {
            unexpected[entry.key] = entry.value;
          }
        }
        // Full inventory in the reason so new groups can be pinned in review.
        final inventory = actualDupes.entries
            .map(
              (e) =>
                  '[${e.value.join(', ')}] => '
                  '"${e.key.split('\u0000')[0]}" / "${e.key.split('\u0000')[1]}"',
            )
            .join('\n');
        expect(
          unexpected,
          isEmpty,
          reason:
              'byte-identical AR+EN pairs outside the pinned allow-list.\n'
              'FULL current duplicate inventory:\n$inventory',
        );
      },
    );
  });
}
