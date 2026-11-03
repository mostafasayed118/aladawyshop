import 'package:adawy_l10n/l10n_x.dart';
import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';

import 'package:shop_app/shared/theme/shop_identity_theme.dart';
import 'package:shop_app/shared/theme/shop_identity_tokens.dart';
import 'package:shop_app/shared/theme/shop_identity_type.dart';
import 'package:shop_app/shared/utils/bidi_isolate.dart';
import 'package:shop_app/shared/widgets/shop_brand_mark.dart';

/// SHOP-F2 THANK YOU  the identity-native post-submit screen (handoff
/// README §9 'Thank you' row). ARGS-ONLY: no cubit, no network, no submit
/// logic  the checkout success block is the only navigator here
/// (PM-granted F2 scope: checkout is where the flag-ON submit handoff
/// lives, F1). Reachability is the FLAG GATE at the caller (F1 pattern):
/// the route is inert when SHOP_IDENTITY is OFF and nothing links to it,
/// so inside the page there is nothing to flag-gate  no flag-off design
/// exists for it.
///
/// Anatomy: centred `circle-check` 40 px · headline 'Request sent.' · the
/// counter-call sentence carrying the passed name + phone · the order
/// number in GeistMono (tabular LATIN digits  the id renders verbatim,
/// the receipt's reference-row convention) · [Send on WhatsApp] primary —
/// composes the wa.me text and rides the EXISTING share path (share_plus,
/// the quote-PDF share mechanism; the user picks WhatsApp from the sheet)
/// · [Back to the catalogue] outline → the catalogue tab root (go: tab
/// switch, HARD RULES §3).
///
/// QUEUED HONESTY (TASK 33-S2): the page promises a same-working-day call
///  checkout navigates here ONLY when the submit is NOT queued (online +
/// drained outbox); the queued path keeps today's snackbar landing.
class ThankYouPage extends StatelessWidget {
  final String quoteId;
  final String? customerName;
  final String? customerPhone;

  const ThankYouPage({
    super.key,
    required this.quoteId,
    this.customerName,
    this.customerPhone,
  });

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    final c = ShopSurface.of(context);
    final type = ShopType(
      isArabic: Directionality.of(context) == TextDirection.rtl,
      screenWidth: MediaQuery.sizeOf(context).width,
    );
    return Scaffold(
      appBar: AdawyAppBar(
        title: str.thankYouTitle,
        mark: const ShopBrandMark(variant: ShopBrandMarkVariant.onDark),
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.check_circle_outline_rounded,
                  size: 40,
                  color: c.ink,
                ),
                const SizedBox(height: AppSpacing.lg),
                Text(
                  str.thankYouTitle,
                  textAlign: TextAlign.center,
                  style: type.headline,
                ),
                const SizedBox(height: AppSpacing.md),
                Text(
                  str.thankYouCounterCall(
                    customerName ?? '—',
                    ltrRun(customerPhone ?? '—'),
                  ),
                  textAlign: TextAlign.center,
                  style: type.body.copyWith(color: c.inkMuted),
                ),
                const SizedBox(height: AppSpacing.xl),
                Text(
                  str.thankYouOrderNumber,
                  style: type.eyebrow.copyWith(color: c.inkFaint),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  quoteId,
                  textAlign: TextAlign.center,
                  style: _identityMono(c, 16),
                ),
                const SizedBox(height: AppSpacing.xl),
                // WhatsApp: the wa.me TEXT (order-number prefill  the cart
                // is already cleared, so no lines exist to prefill) through
                // the EXISTING share path. A DIRECT wa.me open needs
                // url_launcher  reported as an approved-dep need, never
                // implemented here.
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: () => _shareOrderText(context),
                    icon: const Icon(
                      Icons.chat_bubble_outline_rounded,
                      size: ShopSize.icon,
                    ),
                    label: Text(str.thankYouWhatsApp),
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(
                    onPressed: () => context.go('/home'),
                    child: Text(str.thankYouBack),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// The EXISTING share path (share_plus v13, quote-PDF mechanism) —
  /// text-only. Fail-silent (receipt convention): an unavailable share
  /// sheet surfaces nothing rather than a dead-end error.
  Future<void> _shareOrderText(BuildContext context) async {
    try {
      await SharePlus.instance.share(
        ShareParams(text: context.str.thankYouShareText(quoteId)),
      );
    } catch (_) {
      // Share sheet unavailable  fail-silent (receipt convention).
    }
  }
}

/// The house mono style (GeistMono, tabular LATIN digits)  the per-file
/// private helper pattern of the W4b identity files.
TextStyle _identityMono(ShopSurfaceColors c, double size) => TextStyle(
  fontFamily: ShopFonts.mono,
  fontSize: size,
  fontFeatures: const [FontFeature.tabularFigures()],
  color: c.ink,
);
