/// Full AR/EN strings for the whole demo app.
/// Usage: `context.str.login` via [L10nX] extension (reads MaterialApp locale,
/// so the AR/EN floating button rebuilds every screen automatically + RTL).
class AppStrings {
  final String locale; // 'ar' | 'en'
  const AppStrings(this.locale);
  bool get isAr => locale.toLowerCase().startsWith('ar');

  // ── Common ──
  String get appName => isAr ? 'عدوي سوبر آب' : 'Adawy Super App';
  String get brandName => 'ADAWY GROUP';
  String get brandTagline => 'Move As One';
  String get bestSeller => isAr ? 'الأكثر مبيعا' : 'Best seller';
  String get newItem => isAr ? 'جديد' : 'New';
  String get retry => isAr ? 'إعادة المحاولة' : 'Retry';
  String get viewAll => isAr ? 'عرض الكل' : 'View all';
  String get back => isAr ? 'رجوع' : 'Back';
  String get search => isAr ? 'بحث' : 'Search';
  String get all => isAr ? 'الكل' : 'All';
  String get total => isAr ? 'الإجمالي' : 'Total';
  String get cancel => isAr ? 'إلغاء' : 'Cancel';
  String get save => isAr ? 'حفظ' : 'Save';
  String get send => isAr ? 'إرسال' : 'Send';
  String get skip => isAr ? 'تخطي' : 'Skip';
  String get start => isAr ? 'ابدأ' : 'Start';
  String get egp => isAr ? 'ج.م' : 'EGP';
  String get themeLabel => isAr ? 'المظهر' : 'Theme';
  String get themeSystem => isAr ? 'النظام' : 'System';
  String get themeLight => isAr ? 'فاتح' : 'Light';
  String get themeDark => isAr ? 'داكن' : 'Dark';
  String get languageLabel => isAr ? 'اللغة' : 'Language';

  // ── Auth ──
  String get loginTitle =>
      isAr ? 'دخول آمن — Layer 1' : 'Secure Login — Layer 1';
  String get email => isAr ? 'الإيميل' : 'Email';
  String get password => isAr ? 'كلمة السر' : 'Password';
  String get loginCta => isAr ? 'دخول → إرسال OTP' : 'Login → Send OTP';
  // Single source of truth: values come from the app's AuthConfig —
  // never hardcode credentials here (T6: demoHint/otpHint are templates).
  String demoHint(String email, String password) => 'Demo: $email / $password';
  String get otpTitle =>
      isAr ? 'تحقق بخطوتين — Layer 2' : 'Two-Factor — Layer 2';
  String get otpSubtitle => isAr
      ? 'دخل كود الـ OTP المرسل لموبايلك'
      : 'Enter the OTP sent to your phone';
  String otpHint(String code) =>
      isAr ? 'الكود التجريبي: $code' : 'Demo code: $code';
  String get otpResend => isAr ? 'إعادة إرسال الكود' : 'Resend code';
  String get otpSecureNote => isAr
      ? 'الكود صالح لدقائق — لا تشاركه مع أي حد'
      : 'Code expires in minutes — never share it';
  String get patternDots => isAr ? 'النقاط' : 'Dots';
  String get patternSetupTitle =>
      isAr ? 'إنشاء نمط القفل — Layer 3' : 'Create Pattern — Layer 3';
  String get patternSetupHint => isAr
      ? 'ارسم نمط من ٤ نقط على الأقل — هيستخدم في كل الموديولات الحساسة'
      : 'Draw a 4+ dot pattern — used in every sensitive module';
  String get patternLockTitle =>
      isAr ? 'أكد النمط — Layer 3' : 'Confirm Pattern — Layer 3';
  String get patternLockHint =>
      isAr ? 'ارسم نفس النمط للمتابعة' : 'Redraw the same pattern';
  String get bioTitle =>
      isAr ? 'Passkey / بصمة — Layer 4' : 'Passkey / Biometric — Layer 4';
  String get bioSubtitle => isAr
      ? 'فعّل الدخول بالبصمة أو Passkey للحماية الكاملة'
      : 'Enable biometric or Passkey for full protection';
  String get bioCta =>
      isAr ? 'تحقق بالبصمة / Passkey' : 'Verify with Biometric / Passkey';
  String get bioSkip => isAr ? 'تخطي (وضع الديمو)' : 'Skip (demo mode)';
  // Auth failure codes (TASK 34-S7): the repository/cubit emit stable codes;
  // pages map them here — backend text and credentials never reach the UI.
  String get authInvalidCredentials => isAr
      ? 'البريد الإلكتروني أو كلمة السر غلط — حاول تاني'
      : 'Wrong email or password — try again';
  String get authSignupUnavailable =>
      isAr ? 'التسجيل غير متاح الآن' : 'Sign-up unavailable right now';
  String get authSignupFailed => isAr
      ? 'تعذر إنشاء الحساب — راجع البيانات وحاول تاني'
      : "Couldn't create the account — check the details and try again";
  String get authNetworkFallback => isAr
      ? 'مفيش اتصال بالسيرفر — اتأكد من الإنترنت وحاول تاني'
      : 'No server connection — check your internet and try again';
  String get authOtpWrong => isAr ? 'كود OTP غلط' : 'Wrong OTP code';
  String get authPatternTooShort =>
      isAr ? 'ارسم ٤ نقط على الأقل' : 'Draw at least 4 dots';
  String get authPatternWrong => isAr ? 'النمط غلط' : 'Wrong pattern';
  String get authBiometricFailed =>
      isAr ? 'فشل التحقق البيومتري' : 'Biometric verification failed';
  String get authBiometricUnsupported => isAr
      ? 'الجهاز لا يدعم البصمة'
      : 'This device does not support biometrics';

  // ── Onboarding ──
  List<(String, String)> get onboarding => isAr
      ? const [
          (
            'One Ecosystem',
            'براند + تغليف + طباعة + ماركتنج + AI في مكان واحد.',
          ),
          ('AlAdawy Shop B2B', 'قطاعي وجملة — نفس كود المحل، نفس سعر القائمة.'),
          ('Factory Offline', 'QC و QR يشتغلوا من غير نت ويعملوا Sync بعدين.'),
        ]
      : const [
          (
            'One Ecosystem',
            'Brand + packaging + print + marketing + AI in one place.',
          ),
          (
            'AlAdawy Shop B2B',
            'Retail & wholesale — same store code, same list price.',
          ),
          ('Factory Offline', 'QC & QR work offline and sync later.'),
        ];
  String get onboardingCta =>
      isAr ? 'ابدأ — تسجيل الدخول الآمن' : 'Start — Secure Login';

  // ── Ecosystem ──
  String get ecosystemTitle =>
      isAr ? 'Ecosystem — 10 شركات' : 'Ecosystem — 10 Companies';
  String get ecosystemHero => 'Move As One';
  String get ecosystemSub => isAr
      ? 'One Brief. Connected Execution. — 56+ سنة • 1600+ عميل'
      : 'One Brief. Connected Execution. — 56+ years • 1600+ clients';
  String get ecosystemSearch => isAr ? 'دوّر على شركة…' : 'Search companies…';
  String get ecosystemSection => isAr ? 'الشركات العشر' : 'The Ten Companies';
  String get statsYears => isAr ? '56+ سنة خبرة' : '56+ years';
  String get statsClients => isAr ? '1600+ عميل' : '1600+ clients';
  String get statsCompanies => isAr ? '10 شركات' : '10 companies';
  String projects(int n) => isAr ? '$n مشروع' : '$n projects';
  String companyRole(String ar, String en) => isAr
      ? '$ar داخل الإيكوسيستم: تستلم من الشركة اللي قبلها وتسلم للي بعدها — من الاستراتيجية لحد التوسع.'
      : '$en in the ecosystem: receives from the previous company and hands off to the next — from strategy to expansion.';
  String executed(int n) => isAr ? 'مشاريع منفذة: $n' : 'Delivered: $n';

  // ── Shop ──
  // No item count in the title: the shelf size is data (seed: 48, real
  // site: 53) — a hardcoded number here would lie after every sync/seed.
  String get shopTitle => isAr ? 'العدوي شوب' : 'AlAdawy Shop';
  String get wholesale => isAr ? 'جملة' : 'Wholesale';
  String get retail => isAr ? 'قطاعي' : 'Retail';
  String get quoteTitle => isAr ? 'طلب عرض سعر' : 'Request Quote';
  String get quoteEmpty => isAr
      ? 'فاضي — ضيف أصناف من الكتالوج\nبدون حساب، بدون دفع (زي الموقع)'
      : 'Empty — add items from the catalog\nNo account, no payment (like the site)';
  String get quoteSend =>
      isAr ? 'أرسل الطلب (بدون دفع)' : 'Send request (no payment)';
  String get quoteSent => isAr
      ? 'اترسل! هنأكد التوفر ونرد في نفس يوم العمل ✅'
      : 'Sent! We confirm stock within the same business day ✅';
  // TASK 33-S2: local-first send with nothing pushed yet (offline or pending
  // rows) — honest queue wording instead of promising an office reply.
  String get quoteSentQueued => isAr
      ? 'تم الحفظ — هيتزامن أول ما النت يرجع'
      : 'Saved — will sync when online';
  String get wholesaleCheaper =>
      isAr ? 'سعر الجملة أقل ✔' : 'Wholesale cheaper ✔';

  /// Shelf badge: this item has a real wholesale tier (wholesale < retail).
  String get wholesaleItem => isAr ? 'صنف جملة' : 'Wholesale item';
  String get addToQuote => isAr ? 'أضف للعرض' : 'Add to quote';
  String get remove => isAr ? 'حذف' : 'Remove';
  // Catalog empty state (TASK 33-S1): zero search hits or zero products.
  String get noResults => isAr
      ? 'مفيش نتائج مطابقة — عدّل البحث أو امسح الفلاتر'
      : 'No matching results — adjust the search or clear the filters';
  String get clearFilters => isAr ? 'مسح الفلاتر' : 'Clear filters';
  // ── Quote PDF (T11: bundled Amiri TTF, RTL via pdf pkg bidi) ──
  String get quotePdfTitle => isAr ? 'عرض سعر' : 'Quotation';
  String get pdfCode => isAr ? 'الكود' : 'Code';
  String get pdfItem => isAr ? 'الصنف' : 'Item';
  String get pdfQty => isAr ? 'الكمية' : 'Qty';
  String get pdfPrice => isAr ? 'السعر' : 'Price';
  String get pdfDate => isAr ? 'التاريخ' : 'Date';
  String get pdfPreview => isAr ? 'معاينة PDF' : 'Preview PDF';
  String get pdfShare => isAr ? 'مشاركة PDF' : 'Share PDF';

  /// Share sheet cover text accompanying the quote PDF file (share_plus).
  String get quoteShareCover => isAr
      ? 'طلب عرض سعر من العدوي شوب — مرفق PDF بالأصناف والأسعار'
      : 'Quote request from AlAdawy Shop — PDF attached with items and prices';
  String get online => isAr ? 'متصل' : 'Online';
  String get offline => isAr ? 'غير متصل' : 'Offline';
  String get syncNow => isAr ? 'مزامنة الآن' : 'Sync now';
  String pendingSync(int n) => isAr ? '$n بانتظار المزامنة' : '$n pending sync';
  String lastSync(String time) =>
      isAr ? 'آخر مزامنة ناجحة: $time' : 'Last synced: $time';
  String get syncFailed => isAr ? 'تعذرت المزامنة' : 'Sync failed';
  // TASK 33-S3: terminally failed outbox rows (quotes here) — shown on their
  // own red line in the sync banner; the retry button reuses str.retry.
  String failedSync(int n) =>
      isAr ? 'فشل مزامنة $n عنصر' : '$n item(s) failed to sync';
  // TASK L10N-RENAME: shop-scoped copies of the pack getters shop screens
  // used to reuse (packNoResults/packNavHome stay for pack_app consumers —
  // values are byte-identical, only the getter names are shop-scoped).
  String get shopNotFound => isAr ? 'مفيش نتائج مطابقة' : 'No matching results';
  String get shopGoHome => isAr ? 'الرئيسية' : 'Home';

  String categoryLabel(String arKey) {
    if (isAr) return arKey;
    return const {
          'الكل': 'All',
          'مستلزمات المائدة': 'Disposables',
          'أكياس وتغليف': 'Bags & Packaging',
          'فويل وورق': 'Foil & Paper',
          'لواصق': 'Tapes',
          'أدوات المطبخ': 'Kitchen Tools',
          'العناية بالمنزل': 'Home Care',
        }[arKey] ??
        arKey;
  }

  String productName(String ar, String en) => isAr ? ar : en;
  String unitLabel(String ar) {
    if (isAr) return ar;
    return const {
          'باكو': 'pack',
          'كيلو': 'kg',
          'رول': 'roll',
          'قطعة': 'pc',
          'طقم': 'set',
          'متر': 'm',
        }[ar] ??
        ar;
  }

  // ── Orders ──
  String get ordersTitle =>
      '#AD-2091 ${isAr ? 'تتبع الأوردر' : 'Order Tracking'}';
  String get ordersName => isAr
      ? 'تغليف قهوة مختصة — 10,000 علبة'
      : 'Specialty coffee packaging — 10,000 boxes';
  String get ordersNow => isAr ? '  ← جاري الآن' : '  ← in progress';
  String get weekProd => isAr ? 'إنتاج الأسبوع' : 'Weekly production';
  String get ordersProgress => isAr ? 'نسبة الإنجاز' : 'Progress';
  String get ordersDelivery =>
      isAr ? 'التسليم خلال ٤ أيام' : 'Delivery in 4 days';
  String stageTitle(String ar, String en) => isAr ? ar : en;

  // ── Factory ──
  String get factoryTitle =>
      isAr ? 'المصنع — Offline QC' : 'Factory — Offline QC';
  String get factoryShift => isAr ? 'QC وردية الصبح' : 'Morning shift QC';
  String get factorySyncNote => isAr
      ? 'شغال Offline وهيعمل Sync لما النت يرجع'
      : 'Works offline, syncs when back online';
  String get factorySave => isAr ? 'حفظ + Sync' : 'Save + Sync';
  String get factorySaved => isAr
      ? 'اتحفظ محليا (sqflite) وهيتبعت للـ ERP ✅'
      : 'Saved locally (sqflite), will push to ERP ✅';
  String get qrTitle => isAr ? 'Scan بكرة التغليف' : 'Scan Packaging Roll';
  String get qrHint => isAr
      ? 'وجّه الكاميرا على QR البكرة لعرض تاريخ الإنتاج والـ QC'
      : 'Point at the roll QR to see batch & QC history';
  String qrFound(String v) => 'Batch: $v — food-grade ✔';
  List<String> get qcChecks => isAr
      ? const [
          'نظافة المكن',
          'حرارة اللامينيشن',
          'جودة الطباعة (روتو)',
          'مقاس القص',
        ]
      : const [
          'Machine hygiene',
          'Lamination heat',
          'Roto print quality',
          'Cut size',
        ];

  // ── Media ──
  String get mediaTitle => isAr ? 'اعتماد الميديا' : 'Media Approval';
  String get mediaPreviewTitle =>
      isAr ? 'تصوير المنتج — نسخة ٣' : 'Product Shoot — V3';
  String get mediaPreviewSub =>
      isAr ? 'مراجعة العميل قبل النشر' : 'Client review before publishing';
  String get mediaPending => isAr ? 'بانتظار مراجعتك' : 'Awaiting your review';
  String get mediaApproved => isAr ? 'تم الاعتماد ✅' : 'Approved ✅';
  String get mediaRejected =>
      isAr ? 'مرفوض — محتاج تعديل ❌' : 'Rejected — needs edits ❌';
  String get approve => isAr ? 'اعتماد' : 'Approve';
  String get reject => isAr ? 'رفض' : 'Reject';
  String get commentHint =>
      isAr ? 'علّق على حتة معينة…' : 'Comment on a detail…';

  // ── AI ──
  String get aiTitle => isAr ? 'مساعد عدوي AI' : 'Adawy AI Assistant';
  String get aiSuggestions => isAr ? 'جرّب تسأل' : 'Try asking';
  List<String> get aiChips => isAr
      ? const ['فين الأوردر؟', 'اقترح إعادة طلب', 'أسعار الجملة']
      : const ['Where is my order?', 'Suggest reorder', 'Wholesale prices'];
  String get aiHello => isAr
      ? 'أهلا! أنا مساعد عدوي 🤖 اسألني: فين الأوردر؟ أو اقترح إعادة طلب.'
      : 'Hi! I am Adawy assistant 🤖 Ask: where is my order? or suggest a reorder.';
  String get aiHint => isAr ? 'اسأل…' : 'Ask…';
  String aiBrain(String q) {
    if (isAr) {
      if (q.contains('فين') || q.contains('أوردر')) {
        return 'أوردر #AD-2091 في مرحلة الطباعة والتصنيع (70%) — التسليم خلال ٤ أيام ✅';
      }
      if (q.contains('إعادة') || q.contains('طلب')) {
        return 'بناء على استهلاكك: رول فويل ١٠م هيخلص خلال ٩ أيام — أضيفه لطلب السعر؟';
      }
      if (q.contains('سعر') || q.contains('جملة')) {
        return 'اللاصق الكريستال: قطاعي ٤٨ / جملة ٤٠ — الجملة أوفر لو فوق ٢٠ قطعة.';
      }
      return 'فهمتك ✔ — حولتك لأفضل شركة في الإيكوسيستم للطلب ده (Studio → Pack → Print).';
    }
    if (q.toLowerCase().contains('where') ||
        q.toLowerCase().contains('order')) {
      return 'Order #AD-2091 is in print & manufacturing (70%) — delivery in 4 days ✅';
    }
    if (q.toLowerCase().contains('reorder') ||
        q.toLowerCase().contains('suggest')) {
      return 'Based on usage: 10m foil roll runs out in 9 days — add it to the quote?';
    }
    if (q.toLowerCase().contains('price')) {
      return 'Crystal tape: retail 48 / wholesale 40 — wholesale wins above 20 pcs.';
    }
    return 'Got it ✔ — routed to the best ecosystem company (Studio → Pack → Print).';
  }

  // ── Shell tabs ──
  List<String> get tabs => isAr
      ? const ['الإيكوسيستم', 'الشوب', 'الأوردرات', 'المصنع', 'الميديا', 'AI']
      : const ['Ecosystem', 'Shop', 'Orders', 'Factory', 'Media', 'AI'];

  // ── Pack (aladawypack.com — apps/pack_app) ──
  String get packAppName => isAr ? 'العدوي باك' : 'Aladawy Pack';
  String get packHeroEyebrow =>
      isAr ? 'تغليف مرن · مصر' : 'Flexible packaging · Egypt';
  String get packHeroTitle => isAr ? 'نُغلّف المستقبل' : 'Packaging the future';
  String get packHeroSub => isAr
      ? 'العدوي باك تتصدّر المنطقة في تصنيع وطباعة مواد تغليف مبتكرة وعالية الجودة، يثق بها شركاؤنا محليًا وعالميًا.'
      : 'Aladawy Pack leads the region in manufacturing and printing innovative, high-quality packaging materials, trusted by global and local partners alike.';
  String get packCtaCapabilities =>
      isAr ? 'استكشف الإمكانيات' : 'Explore capabilities';
  String get packCtaQuote => isAr ? 'اطلب عرض سعر' : 'Get a quote';
  String get packNumbersSection => isAr ? 'بالأرقام' : 'By the numbers';
  String get packFounded => isAr ? 'سنة التأسيس' : 'Founded';
  String get packCapacity => isAr ? 'الطاقة الإنتاجية' : 'Plant capacity';
  String get packPrintColors => isAr ? 'ألوان الطباعة' : 'Print colours';
  String get packWebWidth => isAr ? 'أقصى عرض للفيلم' : 'Max web width';
  String get packProcessSection =>
      isAr ? 'أربع خطوات، خط واحد' : 'Four steps, one line';
  String get packProcessSub => isAr
      ? 'من التصميم إلى الكيس الجاهز، دون أن يغادر المبنى.'
      : 'Artwork to finished bag, without leaving the building.';
  String get packPartnersSection => isAr ? 'يثق بنا' : 'Trusted by';
  String get packPartnersSub => isAr
      ? 'خمسون علامة تجارية تُطبع أغلفتها هنا.'
      : 'Fifty brands whose packaging is printed here.';
  String get packProductsSection => isAr ? 'الكتالوج' : 'The catalogue';
  String get packProductsSub => isAr
      ? 'رولات وأكياس وأشكال متخصصة — مطبوعة بأكثر من 10 ألوان.'
      : 'Rolls, bags and specialty formats — printed to 10+ colours.';
  String get packViewCatalog =>
      isAr ? 'شاهد الكتالوج كاملًا' : 'See the full catalogue';
  String get packCtaSection => isAr
      ? 'غلّف منتجاتك مع العدوي باك'
      : 'Pack your products with Aladawy Pack';
  String get packCtaSectionSub => isAr
      ? 'أرسل لنا التصميم والمواصفات، أو صمّم منتجك خطوة بخطوة ودعنا نسعّره لك.'
      : 'Send us your artwork and your spec, or build your bag step by step and let us quote it.';
  String get packBuildYourBag => isAr ? 'صمّم منتجك' : 'Build your bag';
  String get packTalkToUs => isAr ? 'تحدّث إلينا' : 'Talk to us';
  String get packFooterTagline => isAr
      ? 'نُغلّف المستقبل — تغليف مرن يُصنع ويُطبع في مصر منذ 1971.'
      : 'Packaging the future — flexible packaging manufactured and printed in Egypt since 1971.';
  String get packComingSoon =>
      isAr ? 'قيد الإنشاء — المرحلة الجاية' : 'Under construction — next phase';
  String get packNavHome => isAr ? 'الرئيسية' : 'Home';
  String get packNavCatalog => isAr ? 'المنتجات' : 'Catalog';
  String get packNavBuilder => isAr ? 'صمّم منتجك' : 'Builder';
  String get packNavAbout => isAr ? 'من نحن' : 'About';
  String get packCatRolls => isAr ? 'رولات مرنة' : 'Flexible rolls';
  String get packCatBags => isAr ? 'أكياس مخصصة' : 'Custom bags';
  String get packCatSpecialty => isAr ? 'أشكال متخصصة' : 'Specialty';

  // ── Pack phase 2: catalog / detail / about ──
  String get packSearchHint => isAr ? 'دوّر على منتج…' : 'Search products…';
  String get packFilters => isAr ? 'الفلاتر' : 'Filters';
  String get packNoResults =>
      isAr ? 'مفيش نتائج مطابقة' : 'No matching results';
  String get packSpecLayers => isAr ? 'الطبقات' : 'Layers';
  String get packSpecMaterials => isAr ? 'الخامات' : 'Materials';
  String get packSpecColors => isAr ? 'ألوان الطباعة' : 'Print colours';
  String get packSpecFinish => isAr ? 'التشطيب' : 'Finish';
  String get packSpecClosure => isAr ? 'الغلق' : 'Closure';
  String get packDetailSpecs => isAr ? 'المواصفات' : 'Specifications';
  String get packLaminateTitle =>
      isAr ? 'كل كيس هو طبقات' : 'Every bag is a stack';
  String get packLaminateSub => isAr
      ? 'العبوة المرنة ليست فيلمًا واحدًا — بل حتى خمسة أفلام، كل منها يمنح خاصية لا يملكها أيٌّ منها منفردًا.'
      : 'A flexible pack is not one film — it is up to five, each bonded for a property none of them has alone.';
  String get packAboutStoryTitle => isAr
      ? 'شركة عائلية، 55 عامًا في الفيلم'
      : 'A family business, 55 years in film';
  String get packAboutStoryP1 => isAr
      ? 'أسّس ثروت العدوي الشركة عام 1971 و هو بيطبع أفلام لمنتجي الأغذية في الدلتا. المعدات كانت متواضعة والسوق صغير، لكن المعيار اتحدد بدري: لو التغليف فشل، المنتج فشل.'
      : 'Tharwat Aladawy started the company in 1971, printing film for the food producers of the Nile Delta. The equipment was modest and the market was small, but the standard was set early: if the pack fails, the product fails.';
  String get packAboutStoryP2 => isAr
      ? 'المعيار ده هو اللي أخد الشركة من مصنع واحد لثلاثة، ومن مطبعة واحدة لخطوط روتوجرافير بـ10 ألوان على 1270 ملم، ومن المنصورة لأرفف السعودية والكويت والبحرين وليبيا. والجيل التاني شغّال بنفس القناعة.'
      : 'That standard took the company from one plant to three, from a single press to rotogravure lines running 10 colours at 1270 mm, and from Mansoura to shelves in Saudi Arabia, Kuwait, Bahrain and Libya. The second generation runs it on the same bet.';
  String get packAboutVisionLabel => isAr ? 'الرؤية' : 'Vision';
  String get packAboutVision => isAr
      ? '«تعزيز الثقة المتبادلة مع العملاء بتقديم حلول طباعة وتغليف متقدمة قائمة على الاستدامة والنجاح المشترك.»'
      : '“To foster mutual trust with clients by offering advanced printing and packaging solutions anchored in sustainability and shared success.”';
  String get packIsoSection =>
      isAr ? 'معتمدون، مش متزعمون' : 'Audited, not asserted';
  String get packIsoSub => isAr
      ? 'أربع معايير دولية، مطبّقة في المصانع الثلاثة.'
      : 'Four international standards, maintained across all three plants.';
  List<(String, String)> get packCerts => isAr
      ? const [
          ('ISO 9001:2015', 'إدارة الجودة'),
          ('ISO 14001:2015', 'الإدارة البيئية'),
          ('ISO 22000:2018', 'سلامة الغذاء'),
          ('ISO 45001:2018', 'الصحة والسلامة المهنية'),
        ]
      : const [
          ('ISO 9001:2015', 'Quality management'),
          ('ISO 14001:2015', 'Environmental management'),
          ('ISO 22000:2018', 'Food safety management'),
          ('ISO 45001:2018', 'Occupational health & safety'),
        ];
  String get packUspSection =>
      isAr ? 'تسعة أسباب يفضل بيها المشترون' : 'Nine reasons buyers stay';
  List<(String, String)> get packUsps => isAr
      ? const [
          (
            'التصميم والطباعة والتحويل في مكان واحد',
            'مورد واحد من أول بروفة تصميم إلى الرول الجاهز — مفيش حاجة بتضيع في تسليم بين تلاتة موردين.',
          ),
          (
            'بنحدد المواصفات قبل ما تلتزم',
            'التركيبة (structure) بتتحدد معاك قبل التسعير — أرخص من اكتشاف إن الحاجز غلط بعد أول تشغيلة.',
          ),
          (
            'فريق pre-press مش طابور ملفات',
            'تصميمك بيتعامل معاه كشغل تصميم. الفصل والتراب والبروفات هنا، وعلى ناس هتقولك لما لون ميشتغلش.',
          ),
          (
            'تسعير على التشغيلة مش القائمة',
            'الروتوجرافير أرخص بشكل ملموس فوق 25,000 وحدة — وهنقولها بدل ما نسعّر نفس السعر على كل حجم.',
          ),
          (
            'أربعة أسواق تصدير',
            'السعودية والكويت والبحرين وليبيا إلى جانب مصر. الأوراق وعادات الرف في كل سوق معروفة هنا.',
          ),
          (
            '55 سنة من الخبرة',
            'نفس العائلة، نفس المصانع، وقايمة عملاء علاقاتها الطويلة هي اللي تستاهل القراءة.',
          ),
          (
            'المصنع بيتجدد باستمرار',
            'سرعات طباعة حتى 350 م/د وتلدين بدون مذيبات حتى 400 م/د — حديثة، مش أصلية. قايمة المعدات في حركة دايمة.',
          ),
          (
            'إشراف بعد التسليم',
            'عبوة مش شغالة كويس على خط التعبئة دي مشكلتنا كمان. بنكمل الشغلة على الخط مش عند البوابة.',
          ),
          (
            'موردون مسمّون، مش مخزون مجهول',
            'ألصاق Henkel وأحبار Sun Chemicals وSigwerk وأفلام Uflex وGindal. كل مدخل شغّالنا تقدر تتحقق منه.',
          ),
        ]
      : const [
          (
            'Design, print and convert in one place',
            'One supplier from the first artwork proof to the finished roll — nothing lost in a handover between three of them.',
          ),
          (
            'We specify before you commit',
            'The structure gets worked out with you before anything is quoted — cheaper than discovering the barrier was wrong after the first run.',
          ),
          (
            'A pre-press team, not a file queue',
            'Your artwork is treated as design work. Separation, trapping and proofing happen here, by people who will tell you when a colour will not hold.',
          ),
          (
            'Priced against the run, not the list',
            'Rotogravure gets materially cheaper above 25,000 units — and we say so rather than quoting the same rate at every volume.',
          ),
          (
            'Four export markets',
            'Saudi Arabia, Kuwait, Bahrain and Libya alongside Egypt. The paperwork and shelf conventions of each are known quantities here.',
          ),
          (
            '55 years of it',
            'The same family, the same plants, and a client list where the long relationships are the ones worth reading.',
          ),
          (
            'The plant keeps being rebuilt',
            'Press speeds to 350 m/min and solventless lamination to 400 m/min are recent, not original. The equipment list is a moving one.',
          ),
          (
            'Supervision after delivery',
            'A pack that runs badly on your filling line is our problem too. We follow the job onto the line rather than closing it at the gate.',
          ),
          (
            'Named suppliers, not anonymous stock',
            'Henkel adhesives, Sun Chemicals and Sigwerk inks, Uflex and Gindal films. Every input we run can be checked.',
          ),
        ];
  String get packLeadershipSection => isAr ? 'من يديرها' : 'Who runs it';
  String get packManagementSection =>
      isAr ? 'اللي هتتعامل معاهم فعلًا' : 'Who you will actually deal with';
  String get packPlantsSection =>
      isAr ? 'ثلاثة مصانع، محافظتان' : 'Three plants, two governorates';
  List<(String, String)> get packPlants => isAr
      ? const [('مدينة العاشر من رمضان', 'مصنع واحد'), ('المنصورة', 'مصنعان')]
      : const [
          ('10th of Ramadan City', 'One factory'),
          ('Mansoura', 'Two factories'),
        ];
  String get packExportSection => isAr ? 'أسواق التصدير' : 'Export markets';
  List<String> get packExportMarkets => isAr
      ? const ['السعودية', 'الكويت', 'البحرين', 'ليبيا']
      : const ['Saudi Arabia', 'Kuwait', 'Bahrain', 'Libya'];
  String get packContactSection => isAr ? 'تواصل مباشر' : 'Direct';

  // ── Bag Builder wizard (phase 3) ──────────────────────────────────────
  String get packBuilderFrom => isAr ? 'مستوحى من' : 'Based on';
  String get packStepLayers => isAr ? 'عدد الطبقات' : 'How many layers';
  String get packStepLayersSub => isAr
      ? 'كل كيس عبارة عن رقائق ملحومة مع بعض — اختار العمق اللي منتجك محتاجه'
      : 'Every bag is a stack of bonded films — pick the depth your product needs';
  String get packStepShape => isAr ? 'شكل الكيس' : 'Bag shape';
  String get packStepShapeSub => isAr
      ? 'الشكل بيحدد طريقة الوقوف والاستخدام على الرف'
      : 'The format decides how it stands and how it is used on the shelf';
  String get packStepSize => isAr ? 'المقاس' : 'Size';
  String get packStepSizeSub => isAr
      ? 'من أكياس القهوة الصغيرة لحد أكياس 20 كجم'
      : 'From small coffee pouches up to 20 kg sacks';
  String get packStepMaterial => isAr ? 'عائلة الخامة' : 'Material family';
  String get packStepMaterialSub => isAr
      ? 'الخامة بتحدد مدة الصلاحية وقابلية التدوير'
      : 'The film family decides shelf life and end-of-life story';
  String get packStepFinish => isAr ? 'التشطيب' : 'Finish';
  String get packStepFinishSub => isAr
      ? 'إحساس السطح وشكل الطباعة'
      : 'How the surface feels and how the print reads';
  String get packStepExtras => isAr ? 'إضافات' : 'Extras';
  String get packStepExtrasSub => isAr
      ? 'اختار كل اللي ينطبق — اختياري'
      : 'Select all that apply — optional';
  String get packStepQuantity => isAr ? 'الكمية' : 'Quantity';
  String get packStepQuantitySub => isAr
      ? 'التسعير بيتحسن جذريًا فوق 25,000 وحدة'
      : 'Pricing improves materially above 25,000 units';
  String get packStepAbout => isAr ? 'بيانات صاحب الطلب' : 'Your details';
  String get packStepAboutSub =>
      isAr ? 'عشان نعرف نرجع لك بمين' : 'So we know who to come back to';
  String get packStepContact => isAr ? 'التواصل' : 'Contact';
  String get packStepContactSub => isAr
      ? 'راجع البيانات وابعت — هنرد خلال يوم عمل'
      : 'Review and send — we reply within one business day';
  String get packFieldFirstName => isAr ? 'الاسم الأول' : 'First name';
  String get packFieldLastName => isAr ? 'اسم العائلة' : 'Last name';
  String get packFieldCompany =>
      isAr ? 'الشركة (اختياري)' : 'Company (optional)';
  String get packFieldCountry => isAr ? 'البلد' : 'Country';
  String get packFieldEmail => isAr ? 'البريد الإلكتروني' : 'Email';
  String get packFieldPhone => isAr ? 'رقم الموبايل' : 'Phone number';
  String get packFieldNotes => isAr
      ? 'ملاحظات عن المنتج (اختياري)'
      : 'Notes about your product (optional)';
  String get packFieldRequired => isAr ? 'مطلوب' : 'Required';
  String get packFieldEmailInvalid => isAr ? 'بريد غير صالح' : 'Invalid email';
  String get packNext => isAr ? 'التالي' : 'Next';
  String get packBack => isAr ? 'رجوع' : 'Back';
  String get packStepOf => isAr ? 'من' : 'of';
  String get packSummaryTitle => isAr ? 'ملخص المواصفات' : 'Your spec';
  String get packSummaryEmpty => isAr
      ? 'لسه مفيش اختيارات — ابدأ من أول خطوة'
      : 'Nothing selected yet — start at step one';
  String get packSubmitCta => isAr ? 'ابعت طلب عرض السعر' : 'Request a quote';
  String get packSubmitting => isAr ? 'جاري الإرسال…' : 'Sending…';
  String get packSubmitError =>
      isAr ? 'تعذر الإرسال — جرب تاني' : 'Could not send — please try again';
  String get packSuccessTitle => isAr ? 'استلمنا طلبك' : 'We have your request';
  String get packSuccessBody => isAr
      ? 'فريق العروض هيراجع المواصفات ويرجع لك بعرض سعر خلال يوم عمل.'
      : 'Our quoting team will review the spec and come back with a price within one business day.';
  String get packSuccessRef => isAr ? 'رقم المرجع' : 'Reference';
  String get packSuccessNewQuote => isAr ? 'مواصفات جديدة' : 'Build another';
  String get packSuccessHome => isAr ? 'الرئيسية' : 'Home';

  // Admin quotes screen (Task 5.7: Supabase Auth login; the demo PIN is
  // deleted — identity is the admin's user account + RLS).
  String get packAdminEntry => isAr ? 'لوحة الإدارة' : 'Admin console';
  String get packAdminTitle =>
      isAr ? 'عروض الأسعار الواردة' : 'Incoming quote requests';
  String get packAdminEmailLabel => isAr ? 'البريد الإلكتروني' : 'Email';
  String get packAdminPasswordLabel => isAr ? 'كلمة المرور' : 'Password';
  String get packAdminSignIn => isAr ? 'تسجيل الدخول' : 'Sign in';
  String get packAdminSignOut => isAr ? 'تسجيل الخروج' : 'Sign out';
  String get packAdminEmpty => isAr ? 'مفيش طلبات لسه' : 'No requests yet';
  String get packAdminColRef => isAr ? 'المرجع' : 'Reference';
  String get packAdminColName => isAr ? 'العميل' : 'Customer';
  String get packAdminColDate => isAr ? 'التاريخ' : 'Date';
  String get packAdminColProduct => isAr ? 'المنتج' : 'Product';
  String get packAdminLoadError =>
      isAr ? 'تعذر التحميل — جرب تاني' : 'Failed to load — try again';
  String get packAdminDetails => isAr ? 'تفاصيل الطلب' : 'Request details';
  String get packAdminSpecSection => isAr ? 'المواصفات' : 'Spec';
  String get packAdminContactSection => isAr ? 'بيانات التواصل' : 'Contact';
  String get packAdminCopyPhone => isAr ? 'نسخ الرقم' : 'Copy phone';
  String get packAdminCopyEmail => isAr ? 'نسخ البريد' : 'Copy email';
  String get packAdminCopied => isAr ? 'تم النسخ' : 'Copied';
  String get packAdminNoProduct =>
      isAr ? 'بدون منتج محدد' : 'No product linked';

  // Contact tab (PACK NEXT): message form mirroring the quote flow
  // (Mock-first, ref CT-<year>-<seq>; real backend is a later task).
  String get packNavContact => isAr ? 'تواصل' : 'Contact';
  String get packContactHeading => isAr ? 'ابعتلنا رسالة' : 'Send us a message';
  String get packContactHeadingSub => isAr
      ? 'الفريق بيراجع رسالتك ويرجع لك خلال يوم عمل.'
      : 'Our team will review your message and get back within one business day.';
  String get packContactFieldName => isAr ? 'الاسم بالكامل' : 'Full name';
  String get packContactFieldEmail => isAr ? 'البريد الإلكتروني' : 'Email';
  String get packContactFieldPhone => isAr ? 'رقم الموبايل' : 'Phone number';
  String get packContactFieldMessage =>
      isAr ? 'رسالتك (اختياري)' : 'Your message (optional)';
  String get packContactSendCta => isAr ? 'ابعت الرسالة' : 'Send message';
  String get packContactSending => isAr ? 'جاري الإرسال…' : 'Sending…';
  String get packContactError =>
      isAr ? 'تعذر الإرسال — جرب تاني' : 'Could not send — please try again';
  String get packContactSuccessTitle =>
      isAr ? 'وصلتنا رسالتك' : 'We got your message';
  String get packContactSuccessBody => isAr
      ? 'فريق التواصل هيراجع رسالتك ويرجع لك خلال يوم عمل.'
      : 'Our contact team will review your message and get back within one business day.';
  String get packContactSuccessRef => isAr ? 'رقم المرجع' : 'Reference';
  String get packContactSuccessNew => isAr ? 'رسالة جديدة' : 'Send another';
  String get packContactSuccessHome => isAr ? 'الرئيسية' : 'Home';

  // Admin contact messages section (TASK CONTACT-ADMIN): the messages
  // console inside the admin screen, reading `pack_contact_messages` via
  // the pack_contact_admin_select RLS policy. Tab labels + section strings;
  // field/copy/error labels reuse the existing packAdmin*/packField* getters.
  String get packContactAdminQuotesTab => isAr ? 'عروض الأسعار' : 'Quotes';
  String get packContactAdminMessagesTab => isAr ? 'الرسايل' : 'Messages';
  String get packContactAdminEmpty =>
      isAr ? 'مفيش رسايل لسه' : 'No messages yet';
  String get packContactAdminDetails =>
      isAr ? 'تفاصيل الرسالة' : 'Message details';
  String get packContactAdminMessageSection => isAr ? 'نص الرسالة' : 'Message';

  // Quote receipt + local history (TASK SHOP-RECEIPT): client-only screens
  // reading the locally-persisted quotes/quote_items rows. Sync-state badge
  // labels mirror the outbox statuses (queued/synced/failed); date + total
  // formatting reuses the existing str.total/retail/wholesale/egp getters.
  String get shopQuoteReceiptTitle =>
      isAr ? 'إيصال عرض السعر' : 'Quote receipt';
  String get shopQuotesTitle => isAr ? 'عروضي السابقة' : 'My quotes';
  String get shopQuotesEmpty => isAr ? 'مفيش عروض لسه' : 'No quotes yet';
  String get shopQuoteReceiptQueued => isAr ? 'قيد المزامنة' : 'Syncing…';
  String get shopQuoteReceiptSynced => isAr ? 'تم التأكيد' : 'Synced';
  String get shopQuoteReceiptFailed => isAr ? 'تعذر الإرسال' : 'Push failed';

  // TASK SHOP-QUOTE-RETRY: the failed receipt's way out — hands the stranded
  // outbox row back to SyncCubit.retryFailed (manualRetry → one push).
  String get shopQuoteRetry => isAr ? 'إعادة المحاولة' : 'Retry sync';

  // CART-SUBMIT (S-15 G3/G4/G5/G7): submit-path guards. Fresh prices are the
  // money path (CartLine snapshots may go stale across a pull); soft-deleted
  // rows block with the codes named; vanished codes are auto-stripped with
  // the stripped codes named for review; floors name code + required qty.
  String quoteBlockedDeleted(String codes) => isAr
      ? 'تعذر الإرسال — أصناف موقوفة: $codes'
      : 'Cannot submit — discontinued items: $codes';
  String quoteStrippedVanished(String codes) => isAr
      ? 'اتشالت أصناف مش موجودة: $codes — راجع السلة قبل الإرسال'
      : 'Removed unavailable items: $codes — review the cart before sending';
  String quoteFloor(String code, int minQty, int multiple) => isAr
      ? 'الصنف $code محتاج $minQty على الأقل وبمضاعفات $multiple'
      : 'Item $code needs at least $minQty in multiples of $multiple';
}
