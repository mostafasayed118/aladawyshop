import 'package:adawy_l10n/l10n_x.dart';
import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'package:shop_app/shared/theme/shop_identity_theme.dart';
import 'package:shop_app/shared/theme/shop_identity_tokens.dart';
import 'package:shop_app/shared/theme/shop_identity_type.dart';
import 'package:shop_app/shared/widgets/shop_brand_mark.dart';

/// SHOP-F2 ABOUT  the identity-native about page (handoff README §9-13).
/// ARGS-ONLY static content: no cubit, no network. Copy mined verbatim
/// from the handoff l10n JSON (the about* getters); the 4 photos reuse the
/// BUNDLED catalogue assets (assets/products/{code}.webp  no new assets).
/// Reachability is the flag gate at the caller: /home/about is registered
/// but linked ONLY from the account hub behind SHOP_IDENTITY (else no
/// entry), so inside the page there is nothing to flag-gate  no flag-off
/// design exists for it.
///
/// Anatomy (§9-13): title block (eyebrow + display headline + lead) → the
/// two text sections (2 columns on wide ≥ ShopSpace.md / stacked on phone,
/// a LOCAL LayoutBuilder flow decision) → the black 'Who we serve' band
/// ([ShopSurface.field]: 4 numbered items, mono 01–04 LATIN, 1 px rules) →
/// the 4-photo hairline grid (1 px `line` separations, the §7.2 signature
/// look) → the red closing CTA ([ShopSurface.brand]: on red the primary
/// button inverts to WHITE with red text, §2.2) → the catalogue tab root.
class AboutPage extends StatelessWidget {
  /// The bundled product shots for the hairline grid  mirror of the §9-13
  /// screenshot's mix (skewers · tea cup · straws · tape). Codes into
  /// assets/products/{code}.webp (all four verified bundled).
  static const List<String> _photoCodes = ['198', '59', '216', '242'];

  const AboutPage({super.key});

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    final isAr = Directionality.of(context) == TextDirection.rtl;
    final mq = MediaQuery.sizeOf(context);
    final type = ShopType(isArabic: isAr, screenWidth: mq.width);
    return Scaffold(
      appBar: AdawyAppBar(
        title: str.aboutNav,
        mark: const ShopBrandMark(variant: ShopBrandMarkVariant.onDark),
      ),
      body: AdawyContentWidth(
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            // ── Title block ──
            Padding(
              padding: EdgeInsets.all(ShopSpace.gutter(mq.width)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    isAr ? str.aboutNav : str.aboutNav.toUpperCase(),
                    style: type.eyebrow.copyWith(
                      color: ShopSurface.of(context).inkFaint,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Text(str.aboutHeadline, style: type.headline),
                  const SizedBox(height: AppSpacing.lg),
                  Text(
                    str.aboutLead,
                    style: type.body.copyWith(
                      color: ShopSurface.of(context).inkMuted,
                    ),
                  ),
                ],
              ),
            ),
            // ── The two text sections: 2 columns on wide / stacked ──
            _textColumns(context, type, mq.width),
            // ── Black 'Who we serve' band ──
            ShopSurface.field(
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: ShopSpace.gutter(mq.width),
                  vertical: ShopSpace.section(mq.width),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(str.aboutServeTitle, style: type.headline),
                    const SizedBox(height: AppSpacing.xl),
                    _serveItem(
                      context,
                      type,
                      1,
                      str.aboutServe1Title,
                      str.aboutServe1Body,
                    ),
                    _serveItem(
                      context,
                      type,
                      2,
                      str.aboutServe2Title,
                      str.aboutServe2Body,
                    ),
                    _serveItem(
                      context,
                      type,
                      3,
                      str.aboutServe3Title,
                      str.aboutServe3Body,
                    ),
                    _serveItem(
                      context,
                      type,
                      4,
                      str.aboutServe4Title,
                      str.aboutServe4Body,
                    ),
                  ],
                ),
              ),
            ),
            // ── 4-photo hairline grid ──
            _photoGrid(context),
            // ── Red closing CTA ──
            ShopSurface.brand(
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: ShopSpace.gutter(mq.width),
                  vertical: ShopSpace.section(mq.width),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(str.aboutCtaTitle, style: type.headline),
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      str.aboutCtaBody,
                      style: type.body.copyWith(
                        color: ShopSurface.of(context).inkMuted,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xl),
                    FilledButton(
                      style: FilledButton.styleFrom(
                        // On red the primary inverts: WHITE fill, red label.
                        backgroundColor: ShopSurface.of(context).signal,
                        foregroundColor: ShopSurface.of(context).signalInk,
                        minimumSize: const Size(0, ShopSize.touchTarget),
                        shape: const RoundedRectangleBorder(
                          borderRadius: BorderRadius.zero,
                        ),
                      ),
                      onPressed: () => context.go('/home'),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(str.aboutCtaButton),
                          const SizedBox(width: AppSpacing.sm),
                          Icon(
                            isAr
                                ? Icons.arrow_back_rounded
                                : Icons.arrow_forward_rounded,
                            size: ShopSize.icon,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// The two text sections  'Built on reorders' + 'Why both prices are
  /// published'  side by side from the handoff's md breakpoint (768),
  /// stacked below it. LOCAL flow decision (LayoutBuilder), per the
  /// responsive standard (grids/flows are local, not window).
  Widget _textColumns(BuildContext context, ShopType type, double width) {
    final str = context.str;
    final colA = _textSection(context, type, str.aboutReordersTitle, [
      str.aboutReordersBody,
    ]);
    final colB = _textSection(context, type, str.aboutPricesTitle, [
      str.aboutPricesBody1,
      str.aboutPricesBody2,
    ]);
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= ShopSpace.md;
        if (!wide) {
          return Padding(
            padding: EdgeInsets.all(ShopSpace.gutter(width)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                colA,
                const SizedBox(height: AppSpacing.xl),
                colB,
              ],
            ),
          );
        }
        return Padding(
          padding: EdgeInsets.all(ShopSpace.gutter(width)),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: colA),
              const SizedBox(width: AppSpacing.xl),
              Expanded(child: colB),
            ],
          ),
        );
      },
    );
  }

  /// One text section: a title-style heading over its muted body
  /// paragraphs.
  Widget _textSection(
    BuildContext context,
    ShopType type,
    String title,
    List<String> bodies,
  ) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(title, style: type.title),
      const SizedBox(height: AppSpacing.sm),
      for (final b in bodies) ...[
        Text(
          b,
          style: type.body.copyWith(color: ShopSurface.of(context).inkMuted),
        ),
        const SizedBox(height: AppSpacing.md),
      ],
    ],
  );

  /// A 'Who we serve' item: 1 px top rule, mono number (01–04, LATIN —
  /// the digits decision), 18/600 title, 14 muted text.
  Widget _serveItem(
    BuildContext context,
    ShopType type,
    int n,
    String title,
    String body,
  ) {
    final c = ShopSurface.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 20),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: c.line)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '$n'.padLeft(2, '0'),
            style: type.eyebrow.copyWith(color: c.inkFaint),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(title, style: type.stepTitle),
          const SizedBox(height: AppSpacing.xs),
          Text(body, style: type.bodySm.copyWith(color: c.inkMuted)),
        ],
      ),
    );
  }

  /// The 4-photo hairline grid: 2×2 on phone, 4 across on wide, every
  /// separation a 1 px `line` hairline (§7.2). Cells are square,
  /// cover-fit bundled product shots with the house icon fallback.
  Widget _photoGrid(BuildContext context) {
    final c = ShopSurface.of(context);
    Widget cell(String code) => Expanded(
      child: AspectRatio(
        aspectRatio: 1,
        child: Image.asset(
          'assets/products/$code.webp',
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => ColoredBox(
            color: c.surfaceRaised,
            child: Icon(Icons.image_outlined, color: c.inkFaint),
          ),
        ),
      ),
    );
    Widget vHair() => Container(width: ShopSpace.hairline, color: c.line);
    Widget hHair() => Container(height: ShopSpace.hairline, color: c.line);
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= ShopSpace.md;
        if (wide) {
          return Row(
            children: [
              cell(_photoCodes[0]),
              vHair(),
              cell(_photoCodes[1]),
              vHair(),
              cell(_photoCodes[2]),
              vHair(),
              cell(_photoCodes[3]),
            ],
          );
        }
        return Column(
          children: [
            Row(
              children: [cell(_photoCodes[0]), vHair(), cell(_photoCodes[1])],
            ),
            hHair(),
            Row(
              children: [cell(_photoCodes[2]), vHair(), cell(_photoCodes[3])],
            ),
          ],
        );
      },
    );
  }
}
