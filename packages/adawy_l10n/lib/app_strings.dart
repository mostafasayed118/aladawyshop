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
  String get loginTitle => isAr ? 'دخول آمن — Layer 1' : 'Secure Login — Layer 1';
  String get email => isAr ? 'الإيميل' : 'Email';
  String get password => isAr ? 'كلمة السر' : 'Password';
  String get loginCta => isAr ? 'دخول → إرسال OTP' : 'Login → Send OTP';
  // Single source of truth: values come from the app's AuthConfig —
  // never hardcode credentials here (T6: demoHint/otpHint are templates).
  String demoHint(String email, String password) => 'Demo: $email / $password';
  String get otpTitle => isAr ? 'تحقق بخطوتين — Layer 2' : 'Two-Factor — Layer 2';
  String get otpSubtitle => isAr ? 'دخل كود الـ OTP المرسل لموبايلك' : 'Enter the OTP sent to your phone';
  String otpHint(String code) => isAr ? 'الكود التجريبي: $code' : 'Demo code: $code';
  String get otpResend => isAr ? 'إعادة إرسال الكود' : 'Resend code';
  String get otpSecureNote =>
      isAr ? 'الكود صالح لدقائق — لا تشاركه مع أي حد' : 'Code expires in minutes — never share it';
  String get patternDots => isAr ? 'النقاط' : 'Dots';
  String get patternSetupTitle => isAr ? 'إنشاء نمط القفل — Layer 3' : 'Create Pattern — Layer 3';
  String get patternSetupHint =>
      isAr ? 'ارسم نمط من ٤ نقط على الأقل — هيستخدم في كل الموديولات الحساسة' : 'Draw a 4+ dot pattern — used in every sensitive module';
  String get patternLockTitle => isAr ? 'أكد النمط — Layer 3' : 'Confirm Pattern — Layer 3';
  String get patternLockHint => isAr ? 'ارسم نفس النمط للمتابعة' : 'Redraw the same pattern';
  String get bioTitle => isAr ? 'Passkey / بصمة — Layer 4' : 'Passkey / Biometric — Layer 4';
  String get bioSubtitle =>
      isAr ? 'فعّل الدخول بالبصمة أو Passkey للحماية الكاملة' : 'Enable biometric or Passkey for full protection';
  String get bioCta => isAr ? 'تحقق بالبصمة / Passkey' : 'Verify with Biometric / Passkey';
  String get bioSkip => isAr ? 'تخطي (وضع الديمو)' : 'Skip (demo mode)';

  // ── Onboarding ──
  List<(String, String)> get onboarding => isAr
      ? const [
          ('One Ecosystem', 'براند + تغليف + طباعة + ماركتنج + AI في مكان واحد.'),
          ('AlAdawy Shop B2B', 'قطاعي وجملة — نفس كود المحل، نفس سعر القائمة.'),
          ('Factory Offline', 'QC و QR يشتغلوا من غير نت ويعملوا Sync بعدين.'),
        ]
      : const [
          ('One Ecosystem', 'Brand + packaging + print + marketing + AI in one place.'),
          ('AlAdawy Shop B2B', 'Retail & wholesale — same store code, same list price.'),
          ('Factory Offline', 'QC & QR work offline and sync later.'),
        ];
  String get onboardingCta => isAr ? 'ابدأ — تسجيل الدخول الآمن' : 'Start — Secure Login';

  // ── Ecosystem ──
  String get ecosystemTitle => isAr ? 'Ecosystem — 10 شركات' : 'Ecosystem — 10 Companies';
  String get ecosystemHero => 'Move As One';
  String get ecosystemSub =>
      isAr ? 'One Brief. Connected Execution. — 56+ سنة • 1600+ عميل' : 'One Brief. Connected Execution. — 56+ years • 1600+ clients';
  String get ecosystemSearch => isAr ? 'دوّر على شركة…' : 'Search companies…';
  String get ecosystemSection => isAr ? 'الشركات العشر' : 'The Ten Companies';
  String get statsYears => isAr ? '56+ سنة خبرة' : '56+ years';
  String get statsClients => isAr ? '1600+ عميل' : '1600+ clients';
  String get statsCompanies => isAr ? '10 شركات' : '10 companies';
  String projects(int n) => isAr ? '$n مشروع' : '$n projects';
  String companyRole(String ar, String en) => isAr ? '$ar داخل الإيكوسيستم: تستلم من الشركة اللي قبلها وتسلم للي بعدها — من الاستراتيجية لحد التوسع.' : '$en in the ecosystem: receives from the previous company and hands off to the next — from strategy to expansion.';
  String executed(int n) => isAr ? 'مشاريع منفذة: $n' : 'Delivered: $n';

  // ── Shop ──
  // No item count in the title: the shelf size is data (seed: 48, real
  // site: 53) — a hardcoded number here would lie after every sync/seed.
  String get shopTitle => isAr ? 'العدوي شوب' : 'AlAdawy Shop';
  String get wholesale => isAr ? 'جملة' : 'Wholesale';
  String get retail => isAr ? 'قطاعي' : 'Retail';
  String get quoteTitle => isAr ? 'طلب عرض سعر' : 'Request Quote';
  String get quoteEmpty =>
      isAr ? 'فاضي — ضيف أصناف من الكتالوج\nبدون حساب، بدون دفع (زي الموقع)' : 'Empty — add items from the catalog\nNo account, no payment (like the site)';
  String get quoteSend => isAr ? 'أرسل الطلب (بدون دفع)' : 'Send request (no payment)';
  String get quoteSent =>
      isAr ? 'اترسل! هنأكد التوفر ونرد في نفس يوم العمل ✅' : 'Sent! We confirm stock within the same business day ✅';
  String get wholesaleCheaper => isAr ? 'سعر الجملة أقل ✔' : 'Wholesale cheaper ✔';
  String get addToQuote => isAr ? 'أضف للعرض' : 'Add to quote';
  String get remove => isAr ? 'حذف' : 'Remove';
  // ── Quote PDF (T11: bundled Amiri TTF, RTL via pdf pkg bidi) ──
  String get quotePdfTitle => isAr ? 'عرض سعر' : 'Quotation';
  String get pdfCode => isAr ? 'الكود' : 'Code';
  String get pdfItem => isAr ? 'الصنف' : 'Item';
  String get pdfQty => isAr ? 'الكمية' : 'Qty';
  String get pdfPrice => isAr ? 'السعر' : 'Price';
  String get pdfDate => isAr ? 'التاريخ' : 'Date';
  String get pdfPreview => isAr ? 'معاينة PDF' : 'Preview PDF';
  String get pdfShare => isAr ? 'مشاركة PDF' : 'Share PDF';
  String get online => isAr ? 'متصل' : 'Online';
  String get offline => isAr ? 'غير متصل' : 'Offline';
  String get syncNow => isAr ? 'مزامنة الآن' : 'Sync now';
  String pendingSync(int n) => isAr ? '$n بانتظار المزامنة' : '$n pending sync';
  String lastSync(String time) => isAr ? 'آخر مزامنة ناجحة: $time' : 'Last synced: $time';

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
    }[arKey] ?? arKey;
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
    }[ar] ?? ar;
  }

  // ── Orders ──
  String get ordersTitle => '#AD-2091 ${isAr ? 'تتبع الأوردر' : 'Order Tracking'}';
  String get ordersName => isAr ? 'تغليف قهوة مختصة — 10,000 علبة' : 'Specialty coffee packaging — 10,000 boxes';
  String get ordersNow => isAr ? '  ← جاري الآن' : '  ← in progress';
  String get weekProd => isAr ? 'إنتاج الأسبوع' : 'Weekly production';
  String get ordersProgress => isAr ? 'نسبة الإنجاز' : 'Progress';
  String get ordersDelivery => isAr ? 'التسليم خلال ٤ أيام' : 'Delivery in 4 days';
  String stageTitle(String ar, String en) => isAr ? ar : en;

  // ── Factory ──
  String get factoryTitle => isAr ? 'المصنع — Offline QC' : 'Factory — Offline QC';
  String get factoryShift => isAr ? 'QC وردية الصبح' : 'Morning shift QC';
  String get factorySyncNote =>
      isAr ? 'شغال Offline وهيعمل Sync لما النت يرجع' : 'Works offline, syncs when back online';
  String get factorySave => isAr ? 'حفظ + Sync' : 'Save + Sync';
  String get factorySaved =>
      isAr ? 'اتحفظ محليا (sqflite) وهيتبعت للـ ERP ✅' : 'Saved locally (sqflite), will push to ERP ✅';
  String get qrTitle => isAr ? 'Scan بكرة التغليف' : 'Scan Packaging Roll';
  String get qrHint =>
      isAr ? 'وجّه الكاميرا على QR البكرة لعرض تاريخ الإنتاج والـ QC' : 'Point at the roll QR to see batch & QC history';
  String qrFound(String v) => 'Batch: $v — food-grade ✔';
  List<String> get qcChecks => isAr
      ? const ['نظافة المكن', 'حرارة اللامينيشن', 'جودة الطباعة (روتو)', 'مقاس القص']
      : const ['Machine hygiene', 'Lamination heat', 'Roto print quality', 'Cut size'];

  // ── Media ──
  String get mediaTitle => isAr ? 'اعتماد الميديا' : 'Media Approval';
  String get mediaPreviewTitle => isAr ? 'تصوير المنتج — نسخة ٣' : 'Product Shoot — V3';
  String get mediaPreviewSub => isAr ? 'مراجعة العميل قبل النشر' : 'Client review before publishing';
  String get mediaPending => isAr ? 'بانتظار مراجعتك' : 'Awaiting your review';
  String get mediaApproved => isAr ? 'تم الاعتماد ✅' : 'Approved ✅';
  String get mediaRejected => isAr ? 'مرفوض — محتاج تعديل ❌' : 'Rejected — needs edits ❌';
  String get approve => isAr ? 'اعتماد' : 'Approve';
  String get reject => isAr ? 'رفض' : 'Reject';
  String get commentHint => isAr ? 'علّق على حتة معينة…' : 'Comment on a detail…';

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
      if (q.contains('فين') || q.contains('أوردر')) return 'أوردر #AD-2091 في مرحلة الطباعة والتصنيع (70%) — التسليم خلال ٤ أيام ✅';
      if (q.contains('إعادة') || q.contains('طلب')) return 'بناء على استهلاكك: رول فويل ١٠م هيخلص خلال ٩ أيام — أضيفه لطلب السعر؟';
      if (q.contains('سعر') || q.contains('جملة')) return 'اللاصق الكريستال: قطاعي ٤٨ / جملة ٤٠ — الجملة أوفر لو فوق ٢٠ قطعة.';
      return 'فهمتك ✔ — حولتك لأفضل شركة في الإيكوسيستم للطلب ده (Studio → Pack → Print).';
    }
    if (q.toLowerCase().contains('where') || q.toLowerCase().contains('order')) {
      return 'Order #AD-2091 is in print & manufacturing (70%) — delivery in 4 days ✅';
    }
    if (q.toLowerCase().contains('reorder') || q.toLowerCase().contains('suggest')) {
      return 'Based on usage: 10m foil roll runs out in 9 days — add it to the quote?';
    }
    if (q.toLowerCase().contains('price')) return 'Crystal tape: retail 48 / wholesale 40 — wholesale wins above 20 pcs.';
    return 'Got it ✔ — routed to the best ecosystem company (Studio → Pack → Print).';
  }

  // ── Shell tabs ──
  List<String> get tabs => isAr
      ? const ['الإيكوسيستم', 'الشوب', 'الأوردرات', 'المصنع', 'الميديا', 'AI']
      : const ['Ecosystem', 'Shop', 'Orders', 'Factory', 'Media', 'AI'];
}
