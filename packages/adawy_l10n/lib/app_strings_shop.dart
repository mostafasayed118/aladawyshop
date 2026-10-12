import 'app_strings.dart';

/// Shop-app strings (apps/shop_app)  SHOP-R1.
///
/// Owned by the shop session: shop-specific NEW getters live here as an
/// extension so `app_strings.dart` stays shared-app neutral (PM ownership
/// contract  append-only, same pattern as `app_strings_group.dart`).
/// Import this file wherever `AppStrings` shop getters are used:
///
/// ```dart
/// import 'package:adawy_l10n/app_strings_shop.dart';
/// final str = context.str;
/// Text(str.shopSyncJustNow);
/// ```
extension ShopStrings on AppStrings {
  // ── SHOP-R1: calm sync presence ──
  String get shopSyncJustNow =>
      isAr ? 'آخر مزامنة: الآن' : 'Last synced: just now';
  String shopLastSyncAgo(String ago) =>
      isAr ? 'آخر مزامنة: $ago' : 'Last synced: $ago';
  String shopAgoMin(int n) => isAr ? 'قبل $n د' : '${n}m ago';
  String shopAgoHours(int n) => isAr ? 'قبل $n س' : '${n}h ago';
  String shopAgoDays(int n) => isAr ? 'قبل $n ي' : '${n}d ago';

  // ── L10N-SPLIT: the inline sections below moved here VERBATIM from app_strings.dart
  // (zero text change; same ownership contract, append-only). ──

  // ── Shop ──
  // No item count in the title: the shelf size is data (seed: 48, real
  // site: 53)  a hardcoded number here would lie after every sync/seed.
  String get shopTitle => isAr ? 'العدوي شوب' : 'AlAdawy Shop';

  String get quoteTitle => isAr ? 'طلب عرض سعر' : 'Request Quote';
  String get quoteEmpty => isAr
      ? 'فاضي  ضيف أصناف من الكتالوج\nبدون حساب، بدون دفع (زي الموقع)'
      : 'Empty  add items from the catalog\nNo account, no payment (like the site)';
  String get quoteSend =>
      isAr ? 'أرسل الطلب (بدون دفع)' : 'Send request (no payment)';
  String get quoteSent => isAr
      ? 'اترسل! هنأكد التوفر ونرد في نفس يوم العمل ✅'
      : 'Sent! We confirm stock within the same business day ✅';
  // TASK 33-S2: local-first send with nothing pushed yet (offline or pending
  // rows)  honest queue wording instead of promising an office reply.
  String get quoteSentQueued => isAr
      ? 'تم الحفظ  هيتزامن أول ما النت يرجع'
      : 'Saved  will sync when online';
  String get wholesaleCheaper =>
      isAr ? 'سعر الجملة أقل ✔' : 'Wholesale cheaper ✔';

  /// E4-PERLINE (L10N-PERLINE 2026-10-12): the mixed-cart tier label  the
  /// footer chip / receipt pill when a quote's resolved line tiers disagree.
  String get tierMixed => isAr ? 'مختلط' : 'Mixed';

  /// Shelf badge: this item has a real wholesale tier (wholesale < retail).
  String get wholesaleItem => isAr ? 'صنف جملة' : 'Wholesale item';
  String get addToQuote => isAr ? 'أضف للعرض' : 'Add to quote';

  // CARD-UX: retail-mode card hint  the item's real wholesale price,
  // advertised under the retail price without opening the detail page
  // ([price] is pre-formatted by formatEgp + str.egp at the call site).
  String wholesalePriceHint(String price) =>
      isAr ? 'سعر الجملة: $price' : 'Wholesale: $price';

  /// CARD-UX: screen-reader merge for the product card  one actionable
  /// label (name + price line) instead of scattered per-Text nodes.
  String productSemanticLabel(String name, String priceLine) =>
      isAr ? '$name، $priceLine' : '$name, $priceLine';

  // ── CATALOG-UX (2026-10-03): shelf sort menu + end-of-shelf footer ──
  String get sortDefault => isAr ? 'الترتيب الافتراضي' : 'Default order';
  String get sortPriceAsc => isAr ? 'السعر: من الأقل' : 'Price: low to high';
  String get sortPriceDesc => isAr ? 'السعر: من الأعلى' : 'Price: high to low';
  String get sortBestSellers =>
      isAr ? 'الأكثر مبيعا أولا' : 'Best sellers first';

  /// End-of-shelf footer shown once the whole filtered shelf is revealed —
  /// count is DATA (passed in), never a frozen number.
  String shelfEnd(int n) =>
      isAr ? 'ده كل الرف ($n)' : "That's the whole shelf ($n)";

  /// Detail page: B2B order floor + multiples (rendered only when they
  /// exceed 1  "min order: 1 pc" on every card is noise).
  String minOrder(String qty, String unit) =>
      isAr ? 'أقل أوردر: $qty $unit' : 'Min order: $qty $unit';
  String qtyMultipleOf(String n) => isAr ? 'بمضاعفات $n' : 'multiples of $n';
  String get descriptionTitle => isAr ? 'الوصف' : 'Description';

  // ── CATALOG-UX round 2 (2026-10-03): savings, stepper, related, share ──
  /// The wholesale tier speaks in SAVINGS  the rounded percent the
  /// wholesale price folds off retail (hidden below 1%: fóil 60/60).
  String savePercent(int pct) => isAr ? 'وفّر $pct%' : 'Save $pct%';

  /// Detail page quantity stepper  the value line is data ($qty + unit).
  String get qtyDecrease => isAr ? 'أنقص الكمية' : 'Decrease quantity';
  String get qtyIncrease => isAr ? 'زود الكمية' : 'Increase quantity';

  /// Detail page: same-category horizontal shelf.
  String get relatedTitle => isAr ? 'من نفس الفئة' : 'From the same category';

  /// Detail page AppBar share button + its OS-sheet text.
  String get productShare => isAr ? 'مشاركة المنتج' : 'Share product';
  String productShareText(String name, String code, String price) =>
      isAr ? '$name\n$code\nالسعر: $price' : '$name\n$code\nPrice: $price';

  /// CATALOG-UX round 3 (2026-10-03): barcode scan entry + draft restore.
  String get scanTitle => isAr ? 'امسح كود المنتج' : 'Scan product code';
  String get scanUnavailable => isAr
      ? 'الكاميرا مش متاحة على الجهاز ده'
      : 'The camera is not available on this device';

  /// Shown once after a boot draft-restore put lines back in the cart.
  String draftRestored(int n) =>
      isAr ? 'رجّعنا عرضك السابق ($n أصناف)' : 'Restored your draft ($n items)';

  /// The restore snackbar's action: discard the restored draft entirely.
  String get draftClear => isAr ? 'تفريغ' : 'Clear';

  /// Language toggle (AppBar): shows the OTHER language's self-name.
  String get langToggle => isAr ? 'EN' : 'ع';

  /// Re-order (receipt): push a past quote's items back into the cart.
  String get reorder => isAr ? 'أعد الطلب' : 'Re-order';
  String reorderAdded(int n) =>
      isAr ? 'رجّعنا $n صنف في عربتك' : 'Put $n items back in your cart';
  String get reorderMissing => isAr
      ? 'الأصناف دي مش موجودة في الرفوف دلوقتي'
      : 'None of those items are on the shelves now';

  /// Cart page: clear-all + undo (S-11).
  String get cartClearAll => isAr ? 'تفريغ الكل' : 'Clear all';
  String get cartCleared => isAr ? 'اتفرّغت العربة' : 'Cart cleared';
  String get undo => isAr ? 'تراجع' : 'Undo';

  /// CATALOG-UX round 8: single-line delete + undo (mirrors the S-11
  /// clear-all flow, one row at a time).
  String quoteLineRemoved(String name) =>
      isAr ? 'اتمسح «$name»' : 'Removed "$name"';

  /// CATALOG-UX round 8: PDF generation/share failure  the old flow was
  /// fail-silent and the worker never knew the tap did nothing.
  String get pdfShareFail =>
      isAr ? 'تعذر إنشاء الـPDF' : 'Could not create the PDF';

  /// Quotes history search field.
  String get searchQuotes => isAr ? 'ابحث في العروض' : 'Search quotes';

  /// Scan session: added-item confirmation strip / unknown-code strip.
  String scanAdded(String name, int qty) =>
      isAr ? 'اتضاف: $name ×$qty' : 'Added: $name ×$qty';
  String get scanUnknown =>
      isAr ? 'الكود ده مش موجود في الرفوف' : 'This code is not on the shelves';

  /// Scan session AppBar torch toggle (tooltip).
  String get scanTorch => isAr ? 'الفلاش' : 'Torch';

  /// Scan coach mark (first use): the session contract in one line.
  String get coachScan => isAr
      ? 'امسح كود المنتج  يتضاف للعربة لوحده، والكاميرا تفضل شغالة'
      : 'Scan a code  it lands in the cart by itself; the camera keeps rolling';

  /// CATALOG-UX round 6: product photo fullscreen viewer.
  String get productZoom => isAr ? 'اعرض الصورة' : 'View image';
  String get productZoomClose => isAr ? 'إغلاق الصورة' : 'Close image';

  /// CATALOG-UX round 7: the detail's "already in the cart" hint (hidden
  /// when the product isn't in the cart).
  String cartHasItem(int n) => isAr ? 'في العربة: $n' : 'In cart: $n';

  /// CATALOG-UX round 7: manual code entry  the scratched-barcode
  /// fallback inside the scan session.
  String get scanManual => isAr ? 'إدخال الكود' : 'Enter code';
  String get scanManualHint =>
      isAr ? 'اكتب كود المنتج' : 'Type the product code';
  String get scanManualAdd => isAr ? 'إضافة' : 'Add';

  /// CATALOG-UX round 7: the search-aware empty state  the query echoes
  /// back so the worker sees WHAT found nothing.
  String searchNoResultsFor(String q) =>
      isAr ? 'مفيش نتائج لـ"$q"' : 'No results for "$q"';

  /// CATALOG-UX round 7: the persisted recent-searches chips row label.
  String get recentSearches => isAr ? 'آخر عمليات البحث' : 'Recent searches';

  /// Scan session bottom bar: jump to the quote / back to the shelf.
  String get scanOpenQuote => isAr ? 'العرض' : 'The quote';

  /// With a non-empty cart: the distinct-item count rides the CTA.
  String scanOpenQuoteN(int n) => isAr ? 'العرض ($n)' : 'The quote ($n)';
  String get scanDone => isAr ? 'خلصت' : 'Done';

  /// Sync banner retry action.
  String get syncRetry => isAr ? 'إعادة المحاولة' : 'Retry';

  // Catalog empty state (TASK 33-S1): zero search hits or zero products.
  String get noResults => isAr
      ? 'مفيش نتائج مطابقة  عدّل البحث أو امسح الفلاتر'
      : 'No matching results  adjust the search or clear the filters';
  String get clearFilters => isAr ? 'مسح الفلاتر' : 'Clear filters';

  /// Catalog filter entry (UX2): the tablet drawer's tune button tooltip +
  /// semantic label (sibling of packFilters/printFilters).
  String get shopFilters => isAr ? 'الفلاتر' : 'Filters';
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
      ? 'طلب عرض سعر من العدوي شوب  مرفق PDF بالأصناف والأسعار'
      : 'Quote request from AlAdawy Shop  PDF attached with items and prices';
  String get online => isAr ? 'متصل' : 'Online';
  String get offline => isAr ? 'غير متصل' : 'Offline';
  String get syncNow => isAr ? 'مزامنة الآن' : 'Sync now';
  String pendingSync(int n) => isAr ? '$n بانتظار المزامنة' : '$n pending sync';
  String lastSync(String time) =>
      isAr ? 'آخر مزامنة ناجحة: $time' : 'Last synced: $time';
  String get syncFailed => isAr ? 'تعذرت المزامنة' : 'Sync failed';
  // TASK 33-S3: terminally failed outbox rows (quotes here)  shown on their
  // own red line in the sync banner; the retry button reuses str.retry.
  String failedSync(int n) =>
      isAr ? 'فشل مزامنة $n عنصر' : '$n item(s) failed to sync';
  // TASK L10N-RENAME: shop-scoped copies of the pack getters shop screens
  // used to reuse (packNoResults/packNavHome stay for pack_app consumers —
  // values are byte-identical, only the getter names are shop-scoped).
  // CATALOG-UX round 7: renamed to match what they SAY (a "no results"
  // message + a nav-home label)  shopNotFound/shopGoHome dropped.
  String get shopNoResults =>
      isAr ? 'مفيش نتائج مطابقة' : 'No matching results';
  String get shopNavHome => isAr ? 'الرئيسية' : 'Home';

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
  String stageTitle(String ar, String en) => isAr ? ar : en;

  // ── Factory ──
  String qrFound(String v) => 'Batch: $v  food-grade ✔';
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

  // ── AI ──
  List<String> get aiChips => isAr
      ? const ['فين الأوردر؟', 'اقترح إعادة طلب', 'أسعار الجملة']
      : const ['Where is my order?', 'Suggest reorder', 'Wholesale prices'];
  String aiBrain(String q) {
    if (isAr) {
      if (q.contains('فين') || q.contains('أوردر')) {
        return 'أوردر #AD-2091 في مرحلة الطباعة والتصنيع (70%)  التسليم خلال ٤ أيام ✅';
      }
      if (q.contains('إعادة') || q.contains('طلب')) {
        return 'بناء على استهلاكك: رول فويل ١٠م هيخلص خلال ٩ أيام  أضيفه لطلب السعر؟';
      }
      if (q.contains('سعر') || q.contains('جملة')) {
        return 'اللاصق الكريستال: قطاعي ٤٨ / جملة ٤٠  الجملة أوفر لو فوق ٢٠ قطعة.';
      }
      return 'فهمتك ✔  حولتك لأفضل شركة في الإيكوسيستم للطلب ده (Studio → Pack → Print).';
    }
    if (q.toLowerCase().contains('where') ||
        q.toLowerCase().contains('order')) {
      return 'Order #AD-2091 is in print & manufacturing (70%)  delivery in 4 days ✅';
    }
    if (q.toLowerCase().contains('reorder') ||
        q.toLowerCase().contains('suggest')) {
      return 'Based on usage: 10m foil roll runs out in 9 days  add it to the quote?';
    }
    if (q.toLowerCase().contains('price')) {
      return 'Crystal tape: retail 48 / wholesale 40  wholesale wins above 20 pcs.';
    }
    return 'Got it ✔  routed to the best ecosystem company (Studio → Pack → Print).';
  }

  // Quote receipt + local history (TASK SHOP-RECEIPT): client-only screens
  // reading the locally-persisted quotes/quote_items rows. Sync-state badge
  // labels mirror the outbox statuses (queued/synced/failed); date + total
  // formatting reuses the existing str.total/retail/wholesale/egp getters.
  String get shopQuoteReceiptTitle =>
      isAr ? 'إيصال عرض السعر' : 'Quote receipt';
  String get shopQuotesTitle => isAr ? 'عروضي السابقة' : 'My quotes';
  String get shopQuotesEmpty => isAr ? 'مفيش عروض لسه' : 'No quotes yet';
  String get historyAll => isAr ? 'الكل' : 'All';

  // CATALOG-UX round 9: history date-window chips (orthogonal to the status
  // chips  DISTINCT copy so find.text can never collide with historyAll).
  String get historyToday => isAr ? 'اليوم' : 'Today';
  String get historyWeek => isAr ? 'هذا الأسبوع' : 'This week';
  String get historyAnytime => isAr ? 'كل التواريخ' : 'All dates';

  // CATALOG-UX round 10: history month-group headers (B10-2). Calendar
  // month names live here (not intl) to keep the zero-intl date policy.
  String monthHeader(int year, int month) {
    const ar = [
      'يناير',
      'فبراير',
      'مارس',
      'أبريل',
      'مايو',
      'يونيو',
      'يوليو',
      'أغسطس',
      'سبتمبر',
      'أكتوبر',
      'نوفمبر',
      'ديسمبر',
    ];
    const en = [
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December',
    ];
    final names = isAr ? ar : en;
    return '${names[month - 1]} $year';
  }

  // CATALOG-UX round 9: copy the quote reference id (history long-press +
  // receipt copy button)  the id is the key a worker carries to WhatsApp.
  String get quoteIdCopied => isAr ? 'تم نسخ رقم العرض' : 'Quote id copied';
  String get copyQuoteId => isAr ? 'نسخ رقم العرض' : 'Copy quote id';

  // CATALOG-UX round 10: PDF customer identity (B10-1) + most-ordered row.
  String get pdfCustomer => isAr ? 'العميل' : 'Customer';
  String get quoteCustomerName =>
      isAr ? 'اسم العميل (اختياري)' : 'Customer name (optional)';
  String get quoteCustomerPhone =>
      isAr ? 'تليفون العميل (اختياري)' : 'Customer phone (optional)';
  String get mostOrdered => isAr ? 'الأكثر طلباً' : 'Most ordered';

  String get shopQuoteReceiptQueued => isAr ? 'قيد المزامنة' : 'Syncing…';
  String get shopQuoteReceiptSynced => isAr ? 'تم التأكيد' : 'Synced';
  String get shopQuoteReceiptFailed => isAr ? 'تعذر الإرسال' : 'Push failed';

  // TASK SHOP-QUOTE-RETRY: the failed receipt's way out  hands the stranded
  // outbox row back to SyncCubit.retryFailed (manualRetry → one push).
  String get shopQuoteRetry => isAr ? 'إعادة المحاولة' : 'Retry sync';

  // B11-6: quote-level edit (update_quote)  the receipt's edit sheet for
  // synced, still-'sent' quotes. Reuses str.quoteCustomerName /
  // str.quoteCustomerPhone / str.deliveryAddress / str.deliverySlot for the
  // field labels; only the sheet chrome is new.
  String get quoteEditTitle =>
      isAr ? 'تعديل بيانات الطلب' : 'Edit order details';
  String get quoteEditSave => isAr ? 'حفظ التعديل' : 'Save changes';
  String get quoteEditQueued =>
      isAr ? 'تم إرسال التعديل  قيد المزامنة' : 'Edit sent  syncing';

  // CART-SUBMIT (S-15 G3/G4/G5/G7): submit-path guards. Fresh prices are the
  // money path (CartLine snapshots may go stale across a pull); soft-deleted
  // rows block with the codes named; vanished codes are auto-stripped with
  // the stripped codes named for review; floors name code + required qty.
  String quoteBlockedDeleted(String codes) => isAr
      ? 'تعذر الإرسال  أصناف موقوفة: $codes'
      : 'Cannot submit  discontinued items: $codes';
  String quoteStrippedVanished(String codes) => isAr
      ? 'اتشالت أصناف مش موجودة: $codes  راجع السلة قبل الإرسال'
      : 'Removed unavailable items: $codes  review the cart before sending';
  String quoteFloor(String code, int minQty, int multiple) => isAr
      ? 'الصنف $code محتاج $minQty على الأقل وبمضاعفات $multiple'
      : 'Item $code needs at least $minQty in multiples of $multiple';

  String get shopCoachCategorySwitcher =>
      isAr ? 'بدّل بين الأقسام من هنا' : 'Switch categories from here';

  // ── Cart line notes (TASK T2b) ──
  // The 280 cap is CartLine.maxNoteLength and the counter is numeric
  // (TextField maxLength)  deliberately no string for either.
  String get cartAddNote => isAr ? 'إضافة ملاحظة' : 'Add note';
  String get cartNoteHint => isAr
      ? 'ملاحظة للصنف  بتظهر في عرض السعر'
      : 'Note for this item  shows on the quote';

  // ── Voice search (TASK T3) ──
  // The mic tooltip + the three inline strip states under the search field.
  // Recognized words themselves are never a string literal  they come from
  // the recognizer.
  String get voiceSearchHint => isAr ? 'بحث بالصوت' : 'Search by voice';
  String get voiceSearchListening =>
      isAr ? 'بتسمع… اتكلم دلوقتي' : 'Listening… speak now';
  String get voiceSearchDenied =>
      isAr ? 'صلاحية المايك مش مفعّلة' : 'Microphone permission is off';
  String get voiceSearchOpenSettings => isAr ? 'الإعدادات' : 'Open settings';
  String get voiceSearchError => isAr
      ? 'التعرف على الصوت فشل  اكتب بدلها'
      : 'Voice recognition failed  type instead';

  // L10N-FOLLOWUP (2026-10-02): label for the delivery fee line in the
  // quote PDF footer (SHOP-CLIENT task 3 left it a bare signed amount).
  String get deliveryFee => isAr ? 'رسوم التوصيل' : 'Delivery fee';
  String get orderConfirmed => isAr ? 'تم تأكيد الأوردر' : 'Order confirmed';
  String get orderCancelled => isAr ? 'تم إلغاء الأوردر' : 'Order cancelled';
  // L10N-FOLLOWUP (2026-10-02): dedicated badge copy for the `ordered`
  // lifecycle state  the shop badge used the orders-tab label before.
  String get orderOrdered => isAr ? 'تم الطلب' : 'Order placed';

  // ── SHOP-CLOSE-LOOP (append-only) ──
  // The server's 280-char delivery caps are mirrored client-side: an
  // oversized draft BLOCKS the submit (zero writes) and this message names
  // the offending field  the label itself rides in as [field]
  // (str.deliveryAddress / str.deliverySlot), so one getter covers both.
  String deliveryTooLong(String field) => isAr
      ? '$field أطول من الحد المسموح (٢٨٠ حرفًا)'
      : '$field is too long (280 characters max)';

  // ── NAV N3 (2026-10-06): the shop bottom-nav destination labels ──
  // shopNavHome stays pinned ('الرئيسية'/'Home') for the error-page +
  // receipt go-home CTAs; the home TAB label is its own getter (PM ruling,
  // option C  append-only, zero existing copy changed).
  String get shopNavStore => isAr ? 'المتجر' : 'Store';
  String get shopNavCart => isAr ? 'السلة' : 'Cart';
  String get shopNavInvoices => isAr ? 'الفواتير' : 'Invoices';
  String get shopNavAccount => isAr ? 'حسابي' : 'Account';

  // ── NOTIF N-UI (2026-10-06): the notification center + app-bar bell ──
  // The bell tooltip + center AppBar title.
  String get shopNotifications => isAr ? 'الإشعارات' : 'Notifications';
  String get shopNotificationsEmpty =>
      isAr ? 'مفيش إشعارات لسه' : 'No notifications yet';
  // Center AppBar TextButton (visible only while unreadCount > 0).
  String get shopMarkAllRead => isAr ? 'تحديد الكل كمقروء' : 'Mark all read';
  // The quote_status row title (2B: status-change push notifications).
  String get shopNotifQuoteStatus => isAr ? 'تحديث عرض' : 'Quote update';
  // The quote_submitted row title (phase 1's only producer type).
  String get shopNotifQuoteSubmitted => isAr ? 'عرض جديد' : 'New quote';
  // Day-group header  today reuses historyToday and older groups reuse
  // monthHeader; yesterday is the one date word the grouping needs that
  // no getter carried.
  String get shopNotifYesterday => isAr ? 'أمس' : 'Yesterday';

  // ── SHOP-F1 CHECKOUT (append-only, handoff README §8 row 12) ──
  // The identity checkout page's labels + validation copy. Reused instead
  // of added: address label = str.deliveryAddress, total = str.total.
  String get checkoutName => isAr ? 'اسمك' : 'Your name';
  String get checkoutMobile => isAr ? 'رقم الموبايل' : 'Mobile number';
  String get phoneHint => '01X XXXX XXXX';
  String get checkoutGovernorate => isAr ? 'المحافظة' : 'Governorate';
  String get checkoutSelectGovernorate =>
      isAr ? 'اختر المحافظة' : 'Select a governorate';
  String get checkoutEmailOptional =>
      isAr ? 'الإيميل (اختياري)' : 'Email (optional)';
  String get checkoutBusinessOptional =>
      isAr ? 'اسم النشاط التجاري (اختياري)' : 'Business name (optional)';
  String get checkoutNotes => isAr ? 'ملاحظات الطلب' : 'Order notes';
  String get checkoutOrderSummary => isAr ? 'ملخص الطلب' : 'Your order';
  String get checkoutPaymentQuote =>
      isAr ? 'اطلب عرض سعر' : 'Request a quote';
  String get checkoutPaymentCod =>
      isAr ? 'الدفع عند الاستلام' : 'Cash on delivery';
  String get checkoutPlaceOrder => isAr ? 'إتمام الطلب' : 'Place order';
  String get checkoutInvalidMobile => isAr
      ? 'رقم الموبايل غير صحيح  اكتب رقم مصري زي 01012345678'
      : 'Invalid Egyptian mobile  e.g. 01012345678';
  String get checkoutNameLength => isAr
      ? 'الاسم لازم يكون من ٢ لـ ٨٠ حرفًا'
      : 'Name must be 2–80 characters';

  /// Summary lines count  the count is DATA (passed in), never a frozen
  /// number (draftRestored precedent).
  String checkoutLinesCount(int n) => isAr ? '$n أصناف' : '$n items';

  // ── SHOP-F2 THANK YOU (append-only, handoff README §9 'Thank you' row) ──
  // Copy mined verbatim from the handoff l10n/strings-en-ar.json (entries
  // 198/200/201/202/203). thankYouCounterCall/thankYouShareText are
  // parameterized METHODS  the parity net's documented blind spot
  // (checkoutLinesCount precedent), so only the getters join the pins.
  String get thankYouTitle => isAr ? 'تم إرسال الطلب.' : 'Request sent.';
  String get thankYouOrderNumber => isAr ? 'رقم الطلب' : 'Order number';
  String get thankYouWhatsApp => isAr ? 'أرسل على واتساب' : 'Send on WhatsApp';
  String get thankYouBack =>
      isAr ? 'العودة إلى الكتالوج' : 'Back to the catalogue';
  String thankYouCounterCall(String name, String phone) => isAr
      ? 'استلمنا أصنافك. سيتصل المحل بـ$name على $phone في نفس يوم العمل.'
      : 'We have your lines. The counter will call $name on $phone '
          'the same working day.';

  /// Composed here, NOT in the handoff JSON  the website prefills the
  /// wa.me message from the live quote, but the app's cart is cleared
  /// post-submit and the page takes args only, so the prefill carries the
  /// order number (disclosed in the F2 report).
  String thankYouShareText(String orderNo) => isAr
      ? 'طلبي من العدوي شوب  رقم الطلب $orderNo'
      : 'My Aladawy Shop order  order number $orderNo';

  // ── TIPS-2 RATING (append-only, PM grant 2026-10-11): the in-app rating
  // pre-screen over the quote-submit success state. 5 getters, shop pin
  // bump 180 -> 185 (see the parity net's _pinnedCountShop).
  String get ratingPromptTitle =>
      isAr ? 'تحب تقيّم التطبيق؟' : 'Enjoying the app?';
  String get ratingPromptBody =>
      isAr ? 'تقييمك بيساعدنا نطور خدمة العدوي' : 'Your rating helps us improve AlAdawy';
  String get ratingPromptYes => isAr ? 'قيّم الآن' : 'Rate now';
  String get ratingPromptLater => isAr ? 'مش الآن' : 'Later';
  String get ratingPromptNever => isAr ? 'مش هقيّم' : 'No thanks';

  // ── TIPS-4 FORCE-UPDATE (append-only, PM grant 2026-10-11): the
  // server-driven minimum-version gate over the home entry. 5 getters,
  // shop pin bump 185 -> 190 (see the parity net's _pinnedCountShop).
  String get updateAvailableBanner => isAr
      ? 'نسخة جديدة من العدوي شوب متاحة'
      : 'A new version of Adawy Shop is available';
  String get updateNow => isAr ? 'حدّث الآن' : 'Update now';
  String get updateLater => isAr ? 'لاحقًا' : 'Later';
  String get updateRequiredTitle =>
      isAr ? 'حدّث التطبيق للمتابعة' : 'Update required to continue';
  String get updateRequiredBody =>
      isAr ? 'الإصدار الحالي لم يعد مدعومًا' : 'This version is no longer supported';

  // ── SHOP-F2 ABOUT (append-only, handoff README §9-13) ──
  // Copy mined verbatim from the handoff l10n/strings-en-ar.json (entries
  // 6/20/101-118). aboutNav doubles as the account-hub entry label
  // (flag ON only) and the page eyebrow.
  String get aboutNav => isAr ? 'من نحن' : 'About';
  String get aboutHeadline =>
      isAr ? 'المحل الذي وراء الكتالوج.' : 'The counter behind the catalogue.';
  String get aboutLead => isAr
      ? 'العدوي شوب يورّد التغليف والمستلزمات وأدوات المطابخ للمطاعم والمخابز '
          'والبقالات والبيوت في مصر. ما تراه هنا هو نفس قائمة المخزون التي '
          'يعمل بها المحل.'
      : 'Aladawy Shop supplies packaging, disposables and kitchen lines to '
          'restaurants, bakeries, groceries and households across Egypt. '
          'What you see here is the same stock list the counter works from.';
  String get aboutReordersTitle =>
      isAr ? 'قائم على إعادة الطلب' : 'Built on reorders';
  String get aboutReordersBody => isAr
      ? 'تقريبًا لا شيء في هذا الكتالوج يُشترى مرة واحدة. أطباق الفويل '
          'وأكواب الورق واللاصق والأعواد تخرج كل أسبوع لنفس المطابخ، ومعنى '
          'ذلك أن الشيء الوحيد المهم فعلًا هو أن تكون البضاعة موجودة وقت '
          'الطلب. هذا ما نركّز عليه: عمق في الأصناف المتحركة، وتصنيف صادق، '
          'وعرض سعر يُرد في يومه.'
      : 'Almost nothing in this catalogue is bought once. Foil plates, paper '
          'cups, tape and skewers go out every week to the same kitchens, '
          'which means the only thing that really matters is whether the '
          'goods are there when the order comes in. That is what we optimise '
          'for: depth on the lines that move, honest grading, and a quote '
          'answered the same day.';
  String get aboutPricesTitle =>
      isAr ? 'لماذا نعلن السعرين' : 'Why both prices are published';
  String get aboutPricesBody1 => isAr
      ? 'السعر الذي تضطر لطلبه سعر لا تستطيع مقارنته. لذلك قائمة المحل موجودة '
          'على الموقع كما هي: قطاعي، وجملة حيث تكون الجملة أقل فعلًا.'
      : 'A price you have to ask for is a price you cannot compare. So the '
          'counter list goes on the site as it is: retail, and wholesale '
          'where wholesale is genuinely lower.';
  String get aboutPricesBody2 => isAr
      ? 'وفي الباقي العمودان متساويان، وقول ذلك بصراحة يهمنا أكثر من تقديم '
          'رقم واحد في صورة اختيار.'
      : 'On the rest the two columns agree, and saying so plainly is worth '
          'more to us than dressing one number up as a choice.';
  String get aboutServeTitle => isAr ? 'من نخدم' : 'Who we serve';
  String get aboutServe1Title =>
      isAr ? 'المطابخ والمطاعم' : 'Kitchens and restaurants';
  String get aboutServe1Body => isAr
      ? 'تغليف التيك أواي والفويل والمستلزمات والأدوات الصغيرة التي تضيع كل '
          'شيفت.'
      : 'Takeaway packaging, foil, disposables and the small tools that go '
          'missing every service.';
  String get aboutServe2Title =>
      isAr ? 'البقالات والتجزئة' : 'Groceries and retail';
  String get aboutServe2Body => isAr
      ? 'باكوات جاهزة للرف من أصناف المنزل  مشابك، سلك، جوانتيات، مناديل  '
          'بحدود دنيا منخفضة.'
      : 'Shelf-ready packs of household lines  clothespins, scourers, '
          'gloves, tissues  in low minimums.';
  String get aboutServe3Title =>
      isAr ? 'المخابز والحلواني' : 'Bakeries and confectioners';
  String get aboutServe3Body => isAr
      ? 'ورق الكات كيك وقواعد التورت والشنط والأصناف الموسمية التي ترتفع قبل '
          'رمضان.'
      : 'Cupcake liners, cake boards, carriers and the seasonal lines that '
          'spike before Ramadan.';
  String get aboutServe4Title => isAr ? 'البيوت' : 'Households';
  String get aboutServe4Body => isAr
      ? 'نفس المخزون، ونفس التصنيف، وبدون حد أدنى للجملة يصعب الوصول إليه.'
      : 'The same stock, the same grading, no wholesale minimum you cannot '
          'meet.';
  String get aboutCtaTitle => isAr ? 'محتاج رقم؟' : 'Need a figure?';
  String get aboutCtaBody => isAr
      ? 'ابنِ طلب سعر من الكتالوج، أو اتصل بالمحل واقرأ الأكواد.'
      : 'Build a quote from the catalogue, or call the counter and read out '
          'the codes.';
  String get aboutCtaButton => isAr ? 'افتح الكتالوج' : 'Open the catalogue';

  // ── SHOP-F3 MARKETING HOME (append-only, handoff README §9-01 + §8) ──
  // Copy mined verbatim from the handoff l10n/strings-en-ar.json (entries
  // 6/24/33-38/40-42/43-54/55-63/91-95). The page is identity-native (no
  // flag-off design exists) and is reachable ONLY behind SHOP_IDENTITY;
  // homeCategoriesEyebrow(int) is a parameterized METHOD  the parity net's
  // documented blind spot (checkoutLinesCount precedent); its count is DATA
  // (seed: 6 categories), never a frozen number. homeCtaButton repeats the
  // handoff's entry-6 pair byte-identically (see the duplicate allow-list).
  String get homeEyebrow =>
      isAr ? 'تغليف · مستلزمات · أدوات مطابخ' : 'Packaging · Disposables · Kitchen supply';
  String get homeHeadline =>
      isAr ? 'توريد يخلّي المطبخ شغّال.' : 'Supply that keeps the kitchen moving.';
  String get homeLead => isAr
      ? 'العدوي شوب يوفّر أصناف التغليف والمطابخ التي تعيد أنشطة الأغذية في مصر '
          'طلبها كل أسبوع. قل لنا الكمية  ونؤكد ونرد في نفس يوم العمل.'
      : 'Aladawy Shop stocks the packaging and kitchen lines Egyptian food '
          'businesses reorder every week. Tell us the quantity  we confirm '
          'and reply the same working day.';
  String get homeBrowseCta =>
      isAr ? 'تصفّح الكتالوج' : 'Browse the catalogue';
  String get homePricingCta =>
      isAr ? 'كيف نحسب السعر' : 'How pricing works';
  String get homeScroll => isAr ? 'انزل' : 'Scroll';

  String get homeStatLines =>
      isAr ? 'صنف في الكتالوج' : 'Catalogue lines';
  String get homeStatCategories => isAr ? 'الأقسام' : 'Categories';
  String get homeStat24h => isAr ? '24 س' : '24h';
  String get homeStatSameDay =>
      isAr ? 'عرض سعر في يومه' : 'Same-day quotes';

  /// Categories-section eyebrow: the count is DATA (passed in).
  String homeCategoriesEyebrow(int n) =>
      isAr ? '$n أقسام' : '$n categories';
  String get homeCategoriesHeadline =>
      isAr ? 'كل ما يحمله المحل.' : 'Everything the counter carries.';
  String get homeCategoriesLead => isAr
      ? 'من أطباق الفويل وأكواب الورق إلى اللاصق المسلح المُباع بالكيلو.'
      : 'From foil plates and paper cups to reinforced tape sold by the kilo.';
  String get homeViewAll => isAr ? 'عرض الكل' : 'View all';

  String get homePricingHeadline =>
      isAr ? 'سعران. قطاعي وجملة.' : 'Two prices. Retail and wholesale.';
  String get homePricingLead => isAr
      ? 'كل صنف يحمل الرقم المكتوب في قائمة المحل، بالجنيه للوحدة. حيث يكون '
          'سعر الجملة أقل نعرض الاثنين وتختار. وحيث لا يكون، السعر واحد '
          'ونقولها  نفضّل ذلك على تقديم رقم واحد في صورة اختيار.'
      : 'Every line carries the figure printed on the counter list, in EGP '
          'per unit. Where wholesale is lower, both are shown and you pick. '
          'Where it is not, there is one price and we say so  we would '
          'rather state that than dress one number up as a choice.';
  String get homeStep1Title => isAr ? 'اختر الصنف' : 'Pick the line';
  String get homeStep1Body => isAr
      ? 'صفِّ حسب القسم أو السعر أو طريقة البيع حتى تجده. كل صنف يعرض كوده  '
          'نفس الكود المطبوع في قائمة أسعار المحل.'
      : 'Filter by category, price or how it is sold until you find it. Every '
          'line shows its code  the same one printed on the counter price '
          'list.';
  String get homeStep2Title => isAr ? 'راجع السعر' : 'Check the price';
  String get homeStep2Body => isAr
      ? 'قطاعي، وجملة حيث تكون أقل، محسوبة بالقطعة أو الباكو أو الرول أو '
          'الكيلو أو الطقم. بعض الأصناف لها سعر واحد للاثنين.'
      : 'Retail, and wholesale where it is lower, quoted per piece, pack, '
          'roll, kilo or set. Some lines quote one price for both.';
  String get homeStep3Title => isAr ? 'حدد الكمية' : 'Set a quantity';
  String get homeStep3Body => isAr
      ? 'لكل صنف حد أدنى للطلب ومضاعفات. الإجمالي يتحدث معك أولًا بأول، '
          'بالأسعار المعروضة.'
      : 'Each line has a minimum order and a step. Your running total updates '
          'as you go, at the prices shown.';
  String get homeStep4Title => isAr ? 'أرسل الطلب' : 'Send the request';
  String get homeStep4Body => isAr
      ? 'نؤكد التوفر ونرد في نفس يوم العمل. بدون حساب.'
      : 'We confirm stock and reply the same working day. No account needed.';

  String get homeRailEyebrow =>
      isAr ? 'الأكثر إعادة طلب' : 'Reordered most';
  String get homeRailHeadline =>
      isAr ? 'ما يتحرك كل أسبوع.' : 'What moves every week.';

  String get homeTrustEyebrow => isAr ? 'لماذا العدوي' : 'Why the counter';
  String get homeTrustHeadline =>
      isAr ? 'بضاعة تقدر تجيبها فعلًا.' : 'Stock you can actually get.';
  String get homeTrustLead => isAr
      ? 'السعر لا ينفع إلا إذا كانت البضاعة وراءه. نحتفظ بعمق في الأصناف التي '
          'تتحرك، ونقول لك بصراحة لما يكون صنف ناقصًا.'
      : 'A price is only useful if the goods are behind it. We hold depth on '
          'the lines that move and we tell you plainly when something is '
          'short.';
  String get homeTrust1Title =>
      isAr ? 'عمق في الأصناف السريعة' : 'Depth on the fast lines';
  String get homeTrust1Body => isAr
      ? 'أطباق الفويل وأكواب الورق واللاصق الكريستال والأعواد متوفرة بكميات '
          'طول السنة، وبكثافة أكبر قبل رمضان.'
      : 'Foil plates, paper cups, crystal tape and skewers are held in volume '
          'year-round, and heavier before Ramadan.';
  String get homeTrust2Title =>
      isAr ? 'أسعار معلنة' : 'Priced in the open';
  String get homeTrust2Body => isAr
      ? 'الأسعار هنا هي أسعار قائمة المحل، وليست نقطة بداية للتفاوض. وحيث يكون '
          'سعر الجملة مثل القطاعي نقولها، بدل أن نخترع خصمًا.'
      : 'The prices here are the ones on the counter list, not a starting '
          'position. Where wholesale is the same as retail we say so rather '
          'than invent a discount.';
  String get homeTrust3Title =>
      isAr ? 'جملة وقطاعي' : 'Wholesale and single';
  String get homeTrust3Body => isAr
      ? 'الحدود الدنيا منخفضة. بقالة تطلب عشرة باكوات تُخدم بنفس شروط مطبخ '
          'يطلب عشرة كيلو.'
      : 'Minimums are low. A grocery ordering ten packs is served on the same '
          'terms as a kitchen ordering ten kilos.';

  String get homeCtaHeadline => isAr ? 'ابنِ طلب سعر.' : 'Build a quote.';
  String get homeCtaBody => isAr
      ? 'أضف الأصناف التي تحتاجها، حدد الكميات، وأرسلها. بدون حساب، بدون دفع، '
          'وبدون انتظار مكالمة.'
      : 'Add the lines you need, set your quantities, and send it over. No '
          'account, no payment, no waiting on a callback.';
  String get homeCtaButton =>
      isAr ? 'افتح الكتالوج' : 'Open the catalogue';

  // ── ONBOARDING-S2c (2026-10-11, append-only): cold-entry onboarding copy ──
  // Three slides; icons are app-side constants (the shop router), copy frozen
  // by the approved brief.
  List<(String, String)> get onboardingSlides => isAr
      ? const [
          (
            'كاتالوج Adawy كامل',
            '53 صنف بأسعار حقيقية  قطاعي وجملة بنفس كود المحل.',
          ),
          (
            'اعمل كوت في دقيقة',
            'حط في السلة، طبّق الخصم، وابعت  PDF جاهز للمشاركة.',
          ),
          (
            'شغال من غير نت',
            'الطلبات تتخزن عندك وتتعمل sync أول ما الشبكة ترجع.',
          ),
        ]
      : const [
          (
            'The full Adawy catalog',
            '53 real products with true prices  retail & wholesale under one store code.',
          ),
          (
            'Make a quote in a minute',
            'Fill the cart, apply the discount, send  a ready PDF to share.',
          ),
          (
            'Works offline',
            'Orders queue locally and sync when the network returns.',
          ),
        ];

  // ── L10N-GRANT-1 (2026-10-12, append-only): N-FIX-16 row half + R-FIX-8 ──
  // The unread-row screen-reader label (the bold/tint alone is visual-only)
  // and the store-launch failure copy (the hard sheet's way out). Both copy
  // separators are the house TWO-space swept-em-dash convention
  // (packSubmitError byte-style).
  String get shopNotifUnread => isAr ? 'غير مقروء' : 'Unread';
  String get storeOpenFailed => isAr
      ? 'تعذر فتح المتجر  جرب تاني'
      : 'Could not open the store  please try again';
}
