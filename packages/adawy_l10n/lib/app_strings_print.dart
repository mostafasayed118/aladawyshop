import 'app_strings.dart';

/// Print-app strings (apps/print_app) — PRINT-R1.
///
/// Owned by the print session: print-specific getters live here as an
/// extension so `app_strings.dart` stays shared-app neutral (PM ownership
/// contract, same pattern as app_strings_group.dart). Import this file
/// wherever `AppStrings` print getters are used:
///
/// ```dart
/// import 'package:adawy_l10n/app_strings_print.dart';
/// final str = context.str;
/// Text(str.printErrEmail);
/// ```
extension PrintStrings on AppStrings {
  // ── Print PRINT-R1: per-step validate-on-leave error copy ──
  String get printErrRequired => isAr ? 'ده مطلوب' : 'This is required';
  String get printErrEmail =>
      isAr ? 'اكتب بريد إلكتروني صحيح' : 'Enter a valid email';
  String get printErrPhone => isAr
      ? 'اكتب رقم موبايل صحيح — ٦ أرقام على الأقل'
      : 'Enter a valid phone — at least 6 digits';

  // ── Print PRINT-BACKEND-SEAM: stable failure-code copy (PM rulings 2+3).
  // `server` keeps the legacy printSubmitError fallback — no fourth getter.
  String get printSubmitNetwork => isAr
      ? 'مشكلة في الاتصال — اتأكد من النت وجرب تاني'
      : 'Connection problem — check your network and try again';
  String get printSubmitRateLimited => isAr
      ? 'في محاولات كتير من الجهاز ده — استنى شوية وجرب تاني'
      : 'Too many attempts from this device — wait a moment and try again';
  String get printSubmitRejected => isAr
      ? 'الطلب اتأخر أو اترفض — راجع البيانات وجرب تاني'
      : 'The request was rejected — review the details and try again';

  // ── L10N-SPLIT: the inline sections below moved here VERBATIM from app_strings.dart
  // (zero text change; same ownership contract, append-only). ──

  // ── print_app (PRINT phase 1-2, append-only) ──
  // Aladawy Print — company app 3 (print business line). All getters are
  // print*-prefixed; existing getters above are never renamed or reordered
  // (byte-safety lesson).
  String get printAppName => isAr ? 'الأدوي برنت' : 'Aladawy Print';
  String get printNavHome => isAr ? 'الرئيسية' : 'Home';
  String get printNavCatalog => isAr ? 'المطبوعات' : 'Catalog';
  String get printNavBuilder => isAr ? 'صمّم طبعتك' : 'Builder';
  String get printNavAbout => isAr ? 'من نحن' : 'About';
  String get printHomeHeroTitle =>
      isAr ? 'من الملف للمطبوع' : 'From file to finished print';
  String get printHomeHeroSub => isAr
      ? 'أوفست وديجيتال ولافتات تحت سقف واحد — جودة مطبعية بتشوفها في كل نسخة.'
      : 'Offset, digital and signage under one roof — press-grade quality in every copy.';
  String get printViewCatalog =>
      isAr ? 'استعرض الكتالوج' : 'Browse the catalog';
  String get printProductsSection => isAr ? 'الأكثر طلبًا' : 'Most requested';
  String get printFooterTagline => isAr
      ? 'جزء من مجموعة الأدوي — ستوديو · باك · برنت.'
      : 'Part of the Adawy Group — Studio · Pack · Print.';
  String get printBuilderSoon => isAr
      ? 'معالج عرض السعر تحت الإنشاء — استعرض الكتالوج واطلب من صفحة المنتج.'
      : 'The quote wizard is under construction — browse the catalog and order from a product page.';
  String get printAboutStoryTitle => isAr ? 'قصتنا' : 'Our story';
  String get printAboutStoryP1 => isAr
      ? 'مطبعة الأدوي شغالة مع الشركات والمطاعم والمتاجر من أكتر من عشرين سنة — من الكارت الشخصي للّافتة الكبيرة على الواجهة.'
      : 'The Adawy press has served companies, restaurants and stores for over twenty years — from a business card to the big sign on the facade.';
  String get printAboutVisionLabel => isAr ? 'رؤيتنا' : 'Our vision';
  String get printAboutVision => isAr
      ? 'نكون المطبعة اللي بتستشارك قبل ما تطبع — خامة صح، مقاس صح، وسعر بلا مفاجآت.'
      : 'To be the press that consults before it prints — the right stock, the right size, and a price with no surprises.';

  // ── print_app catalog (PRINT phase 3, append-only) ──
  String get printSearchHint => isAr ? 'دوّر على منتج…' : 'Search products…';
  String get printFilters => isAr ? 'الفلاتر' : 'Filters';
  String get printNoResults =>
      isAr ? 'مفيش نتائج مطابقة' : 'No matching results';
  String get printCatOffset => isAr ? 'أوفست' : 'Offset';
  String get printCatDigital => isAr ? 'ديجيتال' : 'Digital';
  String get printCatSignage => isAr ? 'لافتات' : 'Signage';
  String get printDetailSpecs => isAr ? 'المواصفات' : 'Specifications';
  String get printSpecPaper => isAr ? 'الورق' : 'Paper stock';
  String get printSpecSizes => isAr ? 'المقاسات' : 'Sizes';
  String get printSpecColors => isAr ? 'ألوان الطباعة' : 'Print colours';
  String get printSpecFinish => isAr ? 'التشطيب' : 'Finish';
  String get printSpecTurnaround => isAr ? 'مدة التنفيذ' : 'Turnaround';
  String get printCtaQuote => isAr ? 'اطلب عرض سعر' : 'Get a quote';

  // ── print_app quote wizard (PRINT-WIZARD, append-only) ──
  // 5 steps: paper → size → finish → quantity → merged contact. Reuses the
  // existing printCtaQuote / printSpec* getters above. Success copy is
  // deliberately NEUTRAL — nothing implies a human received the request.
  String get printStepPaper => isAr ? 'الورقة' : 'Paper';
  String get printStepPaperSub => isAr
      ? 'اختار الخامة المناسبة لطباعتك'
      : 'Choose the stock that fits your job';
  String get printStepSize => isAr ? 'المقاس' : 'Size';
  String get printStepSizeSub => isAr
      ? 'مقاس جاهز أو اكتب مقاسك المخصوص'
      : 'Pick a standard size or describe your own';
  String get printStepFinish => isAr ? 'التشطيب' : 'Finish';
  String get printStepFinishSub =>
      isAr ? 'شكل وملمس سطح الطباعة' : 'How the surface looks and feels';
  String get printStepQuantity => isAr ? 'الكمية' : 'Quantity';
  String get printStepQuantitySub =>
      isAr ? 'عدد النسخ المطلوبة' : 'How many copies you need';
  String get printStepContact => isAr ? 'بيانات التواصل' : 'Contact details';
  String get printStepContactSub => isAr
      ? 'اكتب بياناتك لإتمام الطلب'
      : 'Enter your details to complete the request';
  String get printStepOf => isAr ? 'من' : 'of';
  String get printBack => isAr ? 'رجوع' : 'Back';
  String get printNext => isAr ? 'التالي' : 'Next';
  String get printSubmitCta => isAr ? 'إرسال الطلب' : 'Submit request';
  String get printSubmitting => isAr ? 'جاري الإرسال…' : 'Sending…';
  String get printSubmitError =>
      isAr ? 'تعذر الإرسال — جرب تاني' : 'Could not send — please try again';
  String get printSummaryTitle => isAr ? 'ملخص الطلب' : 'Request summary';
  String get printSummaryEmpty => isAr
      ? 'لسه مفيش اختيارات — ابدأ من أول خطوة'
      : 'Nothing selected yet — start at step one';
  String get printBuilderFrom => isAr ? 'مستوحى من' : 'Based on';
  String get printCustomSizeLabel =>
      isAr ? 'اكتب المقاس المطلوب' : 'Describe your size';
  String get printCustomSizeHint => isAr ? 'مثال: 30×40 سم' : 'e.g. 30 × 40 cm';
  String get printFieldFirstName => isAr ? 'الاسم الأول' : 'First name';
  String get printFieldLastName => isAr ? 'اسم العائلة' : 'Last name';
  String get printFieldCompany =>
      isAr ? 'الشركة (اختياري)' : 'Company (optional)';
  String get printFieldEmail => isAr ? 'البريد الإلكتروني' : 'Email';
  String get printFieldPhone => isAr ? 'رقم الموبايل' : 'Phone number';
  String get printFieldNotes => isAr ? 'ملاحظات (اختياري)' : 'Notes (optional)';
  String get printSuccessTitle =>
      isAr ? 'تم إرسال طلب عرض السعر' : 'Your quote request was sent';
  String get printSuccessBody => isAr
      ? 'احتفظ برقم الطلب ده لمتابعته لاحقًا.'
      : 'Keep this reference to follow up on your request.';
  String get printSuccessRef => isAr ? 'رقم المرجع' : 'Reference';
  String get printSuccessNewQuote => isAr ? 'مواصفات جديدة' : 'New request';
  String get printSuccessHome => isAr ? 'الرئيسية' : 'Home';

  // ── print_app admin console (PRINT-ADMIN, append-only) ──
  // Byte-identical clone of the pack admin copy (Task 5.7 pattern): the
  // print console reads print_quotes via RLS with the admin's own JWT.
  String get printAdminEntry => isAr ? 'لوحة الإدارة' : 'Admin console';
  String get printAdminTitle =>
      isAr ? 'عروض الأسعار الواردة' : 'Incoming quote requests';
  String get printAdminEmailLabel => isAr ? 'البريد الإلكتروني' : 'Email';
  String get printAdminPasswordLabel => isAr ? 'كلمة المرور' : 'Password';
  String get printAdminSignIn => isAr ? 'تسجيل الدخول' : 'Sign in';
  String get printAdminSignOut => isAr ? 'تسجيل الخروج' : 'Sign out';
  String get printAdminEmpty => isAr ? 'مفيش طلبات لسه' : 'No requests yet';
  String get printAdminColRef => isAr ? 'المرجع' : 'Reference';
  String get printAdminColName => isAr ? 'العميل' : 'Customer';
  String get printAdminColDate => isAr ? 'التاريخ' : 'Date';
  String get printAdminColProduct => isAr ? 'المنتج' : 'Product';
  String get printAdminLoadError =>
      isAr ? 'تعذر التحميل — جرب تاني' : 'Failed to load — try again';
  String get printAdminDetails => isAr ? 'تفاصيل الطلب' : 'Request details';
  String get printAdminSpecSection => isAr ? 'المواصفات' : 'Spec';
  String get printAdminContactSection => isAr ? 'بيانات التواصل' : 'Contact';
  String get printAdminCopyPhone => isAr ? 'نسخ الرقم' : 'Copy phone';
  String get printAdminCopyEmail => isAr ? 'نسخ البريد' : 'Copy email';
  String get printAdminCopied => isAr ? 'تم النسخ' : 'Copied';
  String get printAdminNoProduct =>
      isAr ? 'بدون منتج محدد' : 'No product linked';

  // ── NOTIF 2B-0 (2026-10-06): notification center — mirrors the shop
  // wording (print-admin voice). AppBar title + empty state + mark-all CTA;
  // the quote_submitted row title is print's producer type.
  String get printNotifications => isAr ? 'الإشعارات' : 'Notifications';
  String get printNotificationsEmpty =>
      isAr ? 'مفيش إشعارات لسه' : 'No notifications yet';
  String get printMarkAllRead => isAr ? 'تحديد الكل كمقروء' : 'Mark all read';
  String get printNotifSubmitted => isAr ? 'عرض جديد' : 'New quote';

  // ── ONBOARDING-S2c (2026-10-11, append-only): cold-entry onboarding copy ──
  // Three slides; icons are app-side constants (the print router), copy
  // frozen by the approved brief.
  List<(String, String)> get onboardingSlides => isAr
      ? const [
          (
            'مطابع Adawy',
            'طباعة تجارية وتغليف مطبوع بمعايير المصنع.',
          ),
          (
            'حدد مواصفاتك',
            'خامات وورق وكميات — وعرض السعر يتكتب قدامك.',
          ),
          (
            'طلب منظّم من الأول',
            'رقم مرجعي وتأكيد فوري وتتبع لحد التسليم.',
          ),
        ]
      : const [
          (
            'Adawy print house',
            'Commercial printing & printed packaging at factory standards.',
          ),
          (
            'Specify your job',
            'Materials, paper, quantities — the quote writes itself.',
          ),
          (
            'An ordered job from day one',
            'Reference number, instant confirmation, tracking to delivery.',
          ),
        ];
}
