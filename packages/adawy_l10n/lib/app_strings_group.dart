import 'app_strings.dart';

/// Group-app strings (apps/group_app)  G2/G3/G4a.
///
/// Owned by the group session: group-specific getters live here as an
/// extension so `app_strings.dart` stays shared-app neutral (PM ownership
/// contract). Import this file wherever `AppStrings` group getters are used:
///
/// ```dart
/// import 'package:adawy_l10n/app_strings_group.dart';
/// final str = context.str;
/// Text(str.groupNavChat);
/// ```
extension GroupStrings on AppStrings {
  // ── Group (apps/group_app  group portfolio shell) ──
  String get groupAppName => isAr ? 'مجموعة العدوي' : 'Adawy Group';
  String get groupNavHome => isAr ? 'الرئيسية' : 'Home';
  String get groupNavCompanies => isAr ? 'الشركات' : 'Companies';
  String get groupNavChat => isAr ? 'المحادثة' : 'Chat';

  // ── Group G2: home + ecosystem UI ──
  String get groupHeroEyebrow =>
      isAr ? 'مجموعة عدوي · مصر منذ 1971' : 'Adawy Group · Egypt since 1971';
  String get groupCtaExplore =>
      isAr ? 'استكشف الشركات' : 'Explore the companies';
  String get groupCtaContact => isAr ? 'تواصل معنا' : 'Get in touch';
  String get groupStatsSection => isAr ? 'بالأرقام' : 'By the numbers';
  String get groupStatFounded => isAr ? 'سنة التأسيس' : 'Founded';
  String get groupStatYears => isAr ? 'سنة خبرة' : 'Years of experience';
  String get groupStatCompanies => isAr ? 'شركة عامة' : 'Public companies';
  String get groupStatBusinesses => isAr ? 'نشاط تجاري' : 'Businesses';
  String get groupStatClients => isAr ? 'عميل' : 'Clients';
  String get groupCompaniesSection =>
      isAr ? 'شركات المجموعة' : 'The group companies';
  String get groupCompaniesSub => isAr
      ? 'ست شركات عامة + المجموعة  من الاستراتيجية لحد التوسع'
      : 'Six public companies + the group  from strategy to expansion';
  String get groupViewCompanies => isAr ? 'الشركات كلها' : 'All the companies';
  String get groupTimelineSection =>
      isAr ? 'من الجذور لليوم' : 'From roots to today';
  String get groupTimelineSub =>
      isAr ? 'مرّر وشاهد القصة تتفتّح' : 'Scroll and watch the story unfold';
  String get groupFactoriesSection =>
      isAr ? 'مصانعنا ومقراتنا' : 'Our plants & headquarters';
  String get groupLocationHq => isAr ? 'المقر الرئيسي' : 'Headquarters';
  String get groupLocationPlant => isAr ? 'مصنع' : 'Plant';
  String get groupOpenMaps => isAr ? 'افتح الخريطة' : 'Open map';
  String get groupContactSection => isAr ? 'تواصل معنا' : 'Get in touch';
  String get groupContactSub => isAr
      ? 'فريق المجموعة جاهز لطلبك  اختار الطريقة اللي تناسبك'
      : 'The group team is ready for your request  pick the way that suits you';
  String get groupContactCall => isAr ? 'اتصل بنا' : 'Call us';
  String get groupContactWhatsapp => isAr ? 'واتساب' : 'WhatsApp';
  String get groupContactEmail => isAr ? 'راسلنا' : 'Email us';
  String get groupDetailStory => isAr ? 'القصة' : 'The story';
  String get groupDetailFactories =>
      isAr ? 'مواقع الشركة' : 'Company locations';
  String get groupShare => isAr ? 'مشاركة' : 'Share';
  String get groupDetailNotFound =>
      isAr ? 'الشركة غير معروفة' : 'Unknown company';
  String get groupLoadError => isAr
      ? 'تعذر تحميل المحتوى  جرب تاني'
      : 'Failed to load content  try again';
  // G3  business portfolio (pack catalogue + shop shelf + search).
  String get groupOurWorkSection => isAr ? 'أعمالنا' : 'Our work';
  String get groupSearchAll =>
      isAr ? 'استعرض كل المنتجات' : 'Browse all products';
  String get groupSearchTitle => isAr ? 'البحث في المنتجات' : 'Search products';
  String get groupSearchHint => isAr ? 'اسم المنتج…' : 'Product name…';
  String get groupSearchEmpty =>
      isAr ? 'مفيش نتائج مطابقة' : 'No matching results';
  String get groupProductsSection => isAr ? 'المنتجات' : 'Products';
  String get groupProductNotFound =>
      isAr ? 'المنتج غير معروف' : 'Unknown product';
  String get groupShopMinQty => isAr ? 'أقل كمية' : 'Min qty';
  String get groupShopQtyMultiple => isAr ? 'المضاعف' : 'Multiple';
  String get groupOrderShop =>
      isAr ? 'اطلب من العدوي شوب' : 'Order on AlAdawy Shop';
  String get groupShareProduct => isAr ? 'مشاركة المنتج' : 'Share product';
  // ── Group G4a: chat accounts (customer auth  no 4-layer gate here) ──
  String get groupAuthSignedOutTitle =>
      isAr ? 'اتكلم مع المجموعة' : 'Talk to the group';
  String get groupAuthSignedOutBody => isAr
      ? 'سجّل دخولك أو اعمل حساب عشان تبدأ محادثة مع فريق المجموعة.'
      : 'Sign in or create an account to start a chat with the group team.';
  String get groupAuthLoginCta => isAr ? 'تسجيل الدخول' : 'Sign in';
  String get groupAuthCreateAccountCta =>
      isAr ? 'إنشاء حساب' : 'Create account';
  String get groupAuthLoginTitle =>
      isAr ? 'الدخول للمحادثة' : 'Sign in to chat';
  String get groupAuthSignupTitle =>
      isAr ? 'حساب جديد للمحادثة' : 'Create your chat account';
  String get groupAuthNameLabel => isAr ? 'الاسم الظاهر' : 'Display name';
  String get groupAuthEmailLabel => isAr ? 'البريد الإلكتروني' : 'Email';
  String get groupAuthPasswordLabel => isAr ? 'كلمة المرور' : 'Password';
  String get groupAuthNoAccount =>
      isAr ? 'معندكش حساب؟ اعمل واحد' : 'No account? Create one';
  String get groupAuthHaveAccount =>
      isAr ? 'عندك حساب؟ سجّل دخول' : 'Have an account? Sign in';
  String get groupAuthVerifyTitle =>
      isAr ? 'أكّد إيميلك' : 'Confirm your email';
  String groupAuthVerifyBody(String email) => isAr
      ? 'بعتنا رسالة تأكيد على $email  افتح الرابط وارجع للمحادثة.'
      : 'We sent a confirmation link to $email  open it and come back to chat.';
  String get groupAuthSignOut => isAr ? 'تسجيل الخروج' : 'Sign out';
  String get groupAuthStaffChip => isAr ? 'فريق المجموعة' : 'Group staff';
  String get groupAuthGenericError =>
      isAr ? 'حصل خطأ  جرب تاني' : 'Something went wrong  try again';
  String get groupAuthNetworkError =>
      isAr ? 'تعذّر الاتصال  جرب تاني' : 'Network unreachable  try again';
  // ── Group G4c: chat inbox (read path) ──
  String get groupChatInboxTitle => isAr ? 'المحادثات' : 'Conversations';
  String get groupChatInboxEmpty =>
      isAr ? 'لا توجد محادثات بعد' : 'No conversations yet';
  String get groupChatInboxLoading =>
      isAr ? 'جارٍ تحميل المحادثات…' : 'Loading conversations…';
  // 2026-11-06 (RESPONSIVE wave): tablet+ two-pane chat has no thread
  // selected yet  the right pane invites a pick from the list.
  String get groupChatPickConversation =>
      isAr ? 'اختار محادثة من القائمة' : 'Pick a conversation from the list';
  // L10N-FOLLOWUP (2026-10-02): tooltip for the icon-only load-more
  // affordance at the head of a paged thread (G4c paging).
  String get groupChatLoadEarlier =>
      isAr ? 'تحميل الرسائل الأقدم' : 'Load earlier messages';
  // ── Group G4c: staff queue (RLS-mirrored) ──
  String get groupChatStaffQueueTitle => isAr ? 'قائمة الفريق' : 'Staff queue';
  String get groupChatStaffQueueEmpty =>
      isAr ? 'لا توجد محادثات في قائمتك' : 'Nothing in your queue';
  // ── Group G4b: send path (composer) ──
  String get groupChatSendHint => isAr ? 'اكتب رسالة…' : 'Write a message…';
  String get groupChatSendTooltip => isAr ? 'إرسال' : 'Send';
  String get groupChatSendError => isAr
      ? 'تعذّر إرسال الرسالة  جرب تاني'
      : 'Message failed to send  try again';
  // ── Group G4b: staff thread actions (assign/close  Mock-first) ──
  String get groupChatAssignToMe => isAr ? 'أسندها إليّ' : 'Assign to me';
  String get groupChatCloseThread => isAr ? 'إغلاق المحادثة' : 'Close thread';
  String get groupChatStaffActionDone =>
      isAr ? 'تم التنفيذ  حدّثنا القائمة' : 'Done  queue refreshed';
  String get groupChatStaffActionError =>
      isAr ? 'تعذّر تنفيذ الإجراء  جرب تاني' : 'Action failed  try again';
  // ── Group G3 (audit#4): not-found view copy  retires the pack*
  // borrowing (build_group_router.dart errorBuilder + _UnknownProductView).
  // AR/EN byte-identical to packNoResults/packNavHome.
  String get groupNotFound =>
      isAr ? 'مفيش نتائج مطابقة' : 'No matching results';
  String get groupGoHome => isAr ? 'الرئيسية' : 'Home';

  // ── Group G2 (audit 2026-10-04 l10n hygiene): timeline present-badge ──
  String get groupTimelineToday => isAr ? 'اليوم' : 'Present';

  // ── Group R1: richer share text (availability line under the price) ──
  String get groupShareSiteLine =>
      isAr ? 'متوفر في aladawygroup.com' : 'Available at aladawygroup.com';

  // ── Group UX3b: localized inbox tiles (tile vocabulary + last-message
  // previews). Status/mode names mirror the server check constraints in
  // 20261003000006_group_chat_schema.sql (status: open/queued/active/closed;
  // mode: ai/human)  groupChatStatus<Val>/groupChatMode<Val> per value.
  String get groupChatUntitled =>
      isAr ? 'محادثة بدون عنوان' : 'Untitled conversation';
  String get groupChatNoMessages => isAr ? 'لا رسائل بعد' : 'No messages yet';
  String get groupChatStatusOpen => isAr ? 'مفتوحة' : 'Open';
  String get groupChatStatusQueued => isAr ? 'قيد الانتظار' : 'Queued';
  String get groupChatStatusActive => isAr ? 'نشطة' : 'Active';
  String get groupChatStatusClosed => isAr ? 'مغلقة' : 'Closed';
  String get groupChatModeAi => isAr ? 'آلي' : 'AI';
  String get groupChatModeHuman => isAr ? 'بشري' : 'Human';

  // ── NOTIF 2B-0 (2026-10-06): notification center  mirrors the shop
  // wording (group voice). AppBar title + empty state + mark-all CTA;
  // the chat_message row title is group's own producer type.
  String get groupNotifications => isAr ? 'الإشعارات' : 'Notifications';
  String get groupNotificationsEmpty =>
      isAr ? 'مفيش إشعارات لسه' : 'No notifications yet';
  String get groupMarkAllRead => isAr ? 'تحديد الكل كمقروء' : 'Mark all read';
  String get groupNotifChatMessage => isAr ? 'رد جديد' : 'New reply';

  // ── ONBOARDING-S2c (2026-10-11, append-only): cold-entry onboarding copy ──
  // Three slides; icons are app-side constants (the group router), copy
  // frozen by the approved brief.
  List<(String, String)> get onboardingSlides => isAr
      ? const [
          ('منظومة Adawy', 'براند وتغليف وطباعة وماركتنج في مكان واحد.'),
          ('شات الفريق', 'كلم فريق أي شركة وتابع المهام من موبايلك.'),
          ('كل الشركات معاك', 'شركات عاملة كتيرة  منظومة واحدة بتتحرك كواحد.'),
        ]
      : const [
          (
            'The Adawy ecosystem',
            'Brand, packaging, print, marketing  one place.',
          ),
          (
            'Team chat',
            "Reach any company's team and follow tasks from your phone.",
          ),
          (
            'Every company with you',
            'Many working companies  one ecosystem moving as one.',
          ),
        ];
}
