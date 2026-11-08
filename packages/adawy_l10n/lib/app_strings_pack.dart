import 'app_strings.dart';

/// Pack-app strings (apps/pack_app)  PACK-R1 builder UX.
///
/// Owned by the pack session: pack-specific getters live here as an
/// extension so `app_strings.dart` stays shared-app neutral (PM ownership
/// contract). Append-only  never rename/merge existing getters. Import
/// this file wherever `AppStrings` pack getters are used:
///
/// ```dart
/// import 'package:adawy_l10n/app_strings_pack.dart';
/// final str = context.str;
/// Text(str.packErrRequired);
/// ```
extension PackStrings on AppStrings {
  // ── PACK-R1: builder validate-on-leave (mirrors the canProceed gates) ──
  String get packErrRequired =>
      isAr ? 'الحقل ده مطلوب' : 'This field is required';
  String get packErrEmail =>
      isAr ? 'اكتب بريد إلكتروني صحيح' : 'Enter a valid email address';
  String get packErrPhone => isAr
      ? 'ادخل رقم موبايل مصري صحيح (01xxxxxxxxx)'
      : 'Enter a valid Egyptian mobile number (01xxxxxxxxx)';

  // ── L10N-SPLIT: the inline sections below moved here VERBATIM from app_strings.dart
  // (zero text change; same ownership contract, append-only). ──

  // ── Pack (aladawypack.com  apps/pack_app) ──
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
  String get packViewCatalog =>
      isAr ? 'شاهد الكتالوج كاملًا' : 'See the full catalogue';
  String get packCtaSection => isAr
      ? 'غلّف منتجاتك مع العدوي باك'
      : 'Pack your products with Aladawy Pack';
  String get packCtaSectionSub => isAr
      ? 'أرسل لنا التصميم والمواصفات، أو صمّم منتجك خطوة بخطوة ودعنا نسعّره لك.'
      : 'Send us your artwork and your spec, or build your bag step by step and let us quote it.';
  String get packBuildYourBag => isAr ? 'صمّم منتجك' : 'Build your bag';
  String get packFooterTagline => isAr
      ? 'نُغلّف المستقبل  تغليف مرن يُصنع ويُطبع في مصر منذ 1971.'
      : 'Packaging the future  flexible packaging manufactured and printed in Egypt since 1971.';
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
      ? 'العبوة المرنة ليست فيلمًا واحدًا  بل حتى خمسة أفلام، كل منها يمنح خاصية لا يملكها أيٌّ منها منفردًا.'
      : 'A flexible pack is not one film  it is up to five, each bonded for a property none of them has alone.';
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
            'مورد واحد من أول بروفة تصميم إلى الرول الجاهز  مفيش حاجة بتضيع في تسليم بين تلاتة موردين.',
          ),
          (
            'بنحدد المواصفات قبل ما تلتزم',
            'التركيبة (structure) بتتحدد معاك قبل التسعير  أرخص من اكتشاف إن الحاجز غلط بعد أول تشغيلة.',
          ),
          (
            'فريق pre-press مش طابور ملفات',
            'تصميمك بيتعامل معاه كشغل تصميم. الفصل والتراب والبروفات هنا، وعلى ناس هتقولك لما لون ميشتغلش.',
          ),
          (
            'تسعير على التشغيلة مش القائمة',
            'الروتوجرافير أرخص بشكل ملموس فوق 25,000 وحدة  وهنقولها بدل ما نسعّر نفس السعر على كل حجم.',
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
            'سرعات طباعة حتى 350 م/د وتلدين بدون مذيبات حتى 400 م/د  حديثة، مش أصلية. قايمة المعدات في حركة دايمة.',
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
            'One supplier from the first artwork proof to the finished roll  nothing lost in a handover between three of them.',
          ),
          (
            'We specify before you commit',
            'The structure gets worked out with you before anything is quoted  cheaper than discovering the barrier was wrong after the first run.',
          ),
          (
            'A pre-press team, not a file queue',
            'Your artwork is treated as design work. Separation, trapping and proofing happen here, by people who will tell you when a colour will not hold.',
          ),
          (
            'Priced against the run, not the list',
            'Rotogravure gets materially cheaper above 25,000 units  and we say so rather than quoting the same rate at every volume.',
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
      ? 'كل كيس عبارة عن رقائق ملحومة مع بعض  اختار العمق اللي منتجك محتاجه'
      : 'Every bag is a stack of bonded films  pick the depth your product needs';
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
  String get packStepExtrasSub =>
      isAr ? 'اختار كل اللي ينطبق  اختياري' : 'Select all that apply  optional';
  String get packStepQuantity => isAr ? 'الكمية' : 'Quantity';
  String get packStepQuantitySub => isAr
      ? 'التسعير بيتحسن جذريًا فوق 25,000 وحدة'
      : 'Pricing improves materially above 25,000 units';
  String get packStepAbout => isAr ? 'بيانات صاحب الطلب' : 'Your details';
  String get packStepAboutSub =>
      isAr ? 'عشان نعرف نرجع لك بمين' : 'So we know who to come back to';
  String get packStepContact => isAr ? 'التواصل' : 'Contact';
  String get packStepContactSub => isAr
      ? 'راجع البيانات وابعت  هنرد خلال يوم عمل'
      : 'Review and send  we reply within one business day';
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
  String get packNext => isAr ? 'التالي' : 'Next';
  String get packBack => isAr ? 'رجوع' : 'Back';
  String get packStepOf => isAr ? 'من' : 'of';
  String get packSummaryTitle => isAr ? 'ملخص المواصفات' : 'Your spec';
  String get packSummaryEmpty => isAr
      ? 'لسه مفيش اختيارات  ابدأ من أول خطوة'
      : 'Nothing selected yet  start at step one';
  String get packSubmitCta => isAr ? 'ابعت طلب عرض السعر' : 'Request a quote';
  String get packSubmitting => isAr ? 'جاري الإرسال…' : 'Sending…';
  String get packSubmitError =>
      isAr ? 'تعذر الإرسال  جرب تاني' : 'Could not send  please try again';
  String get packSuccessTitle => isAr ? 'استلمنا طلبك' : 'We have your request';
  String get packSuccessBody => isAr
      ? 'فريق العروض هيراجع المواصفات ويرجع لك بعرض سعر خلال يوم عمل.'
      : 'Our quoting team will review the spec and come back with a price within one business day.';
  String get packSuccessRef => isAr ? 'رقم المرجع' : 'Reference';
  String get packSuccessNewQuote => isAr ? 'مواصفات جديدة' : 'Build another';
  String get packSuccessHome => isAr ? 'الرئيسية' : 'Home';

  // Admin quotes screen (Task 5.7: Supabase Auth login; the demo PIN is
  // deleted  identity is the admin's user account + RLS).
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
      isAr ? 'تعذر التحميل  جرب تاني' : 'Failed to load  try again';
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
      isAr ? 'تعذر الإرسال  جرب تاني' : 'Could not send  please try again';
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

  // ── Pack: builder spec summary (audit 2026-10-04 l10n hygiene) ──
  String get packSpecSeparator => isAr ? '، ' : ', ';

  // ── NOTIF 2B-0 (2026-10-06): notification center  mirrors the shop
  // wording (pack-admin voice). AppBar title + empty state + mark-all CTA;
  // the quote_submitted row title is pack's producer type.
  String get packNotifications => isAr ? 'الإشعارات' : 'Notifications';
  String get packNotificationsEmpty =>
      isAr ? 'مفيش إشعارات لسه' : 'No notifications yet';
  String get packMarkAllRead => isAr ? 'تحديد الكل كمقروء' : 'Mark all read';
  String get packNotifSubmitted => isAr ? 'عرض جديد' : 'New quote';

  // ── ONBOARDING-S2c (2026-10-11, append-only): cold-entry onboarding copy ──
  // Three slides; icons are app-side constants (the pack router), copy frozen
  // by the approved brief.
  List<(String, String)> get onboardingSlides => isAr
      ? const [
          (
            'مصنع أكياس Adawy',
            'أكياس تغليف صناعية وتجارية بجودة ISO من مصنعنا مباشرة.',
          ),
          (
            'صمم كيسك في 9 خطوات',
            'طبقات وشكل ومقاس وخامات  وكوت فوري على الموبايل.',
          ),
          (
            'من الفكرة للإنتاج',
            'كوتك بيوصل فريق البيع فورًا والتأكيد في نفس اليوم.',
          ),
        ]
      : const [
          (
            'Adawy bag factory',
            'Industrial & commercial packaging, ISO-grade, straight from our plants.',
          ),
          (
            'Design your bag in 9 steps',
            'Layers, shape, size, materials  an instant quote on your phone.',
          ),
          (
            'From idea to production',
            'Your quote reaches sales instantly  same-day confirmation.',
          ),
        ];

  // TOAST wave (2026-11-08, append-only): the admin inbox now confirms the
  // mark-all-read receipt (the shared page had no copy for it).
  String get packNotifMarkedAllRead =>
      isAr ? 'تم تحديد الكل كمقروء' : 'All notifications marked read';
}
