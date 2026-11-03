part of 'account_page.dart';

// ── B2: pure verbatim move from account_page.dart (SHOP-W4B6 identity leaf
// widgets + text helpers). Zero logic change: same library scope via
// `part of`, so private names, imports and the caller-visible import
// surface are all untouched.

// ── SHOP-W4B6: identity leaf widgets + text helpers (SHOP_IDENTITY=true
// only; every colour reads the ambient paper surface tokens). ───────────────

/// SHOP-W4B6 identity text style  house twin of the W4B2/W4B3 helper:
/// the body family swaps with the language, mono = Geist Mono with tabular
/// LATIN digits, everything reads the surface ink roles.
TextStyle _identityText(
  BuildContext context,
  ShopSurfaceColors c,
  double size, {
  bool mono = false,
  FontWeight weight = FontWeight.w400,
  Color? color,
  double? height,
}) => TextStyle(
  fontFamily: mono
      ? ShopFonts.mono
      : Directionality.of(context) == TextDirection.rtl
      ? ShopFonts.bodyArabic
      : ShopFonts.bodyLatin,
  fontSize: size,
  fontWeight: weight,
  height: height,
  fontFeatures: mono ? const [FontFeature.tabularFigures()] : null,
  color: color ?? c.ink,
);

/// §7.4: 44 px square primary button (the identity theme styles the theme's
/// buttons too  this keeps the geometry identical in non-theme harnesses).
/// Flag OFF = null (today's default style untouched).
ButtonStyle? _identityButtonStyle() => shopIdentity
    ? FilledButton.styleFrom(
        minimumSize: const Size(0, ShopSize.touchTarget),
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
      )
    : null;

/// The 64 px square identity tile: the dashboard avatar (person glyph on the
/// paper surface) and, with [outline] set, the §8 empty-state square (1 px
/// `line` border, 24 px `inkFaint` icon).
class _IdentityAvatarTile extends StatelessWidget {
  final bool outline;

  const _IdentityAvatarTile({this.outline = false});

  @override
  Widget build(BuildContext context) {
    final c = ShopSurface.of(context);
    return Container(
      width: 64,
      height: 64,
      decoration: BoxDecoration(border: Border.all(color: c.line)),
      child: Icon(
        outline ? Icons.person_outline_rounded : Icons.person_rounded,
        size: 24,
        color: c.inkFaint,
      ),
    );
  }
}

/// §8 spec-list row: label (13, `inkMuted`) with the value (mono 13) at the
/// end, 12 px vertical padding, 1 px bottom rule.
class _IdentityDataRow extends StatelessWidget {
  final String label;
  final String value;

  const _IdentityDataRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final c = ShopSurface.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: c.line)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: _identityText(context, c, 13, color: c.inkMuted),
            ),
          ),
          Text(value, style: _identityText(context, c, 13, mono: true)),
        ],
      ),
    );
  }
}

/// Full-width 44 px action row: 1 px bottom rule, `inkMuted` icon (the
/// destructive row recolors icon+label to `destructive`), 14/500 label and a
/// direction-aware chevron in `inkFaint`. The [onTap] closure is always the
/// caller's flag-off one.
class _IdentityActionRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool destructive;

  const _IdentityActionRow({
    required this.icon,
    required this.label,
    required this.onTap,
    this.destructive = false,
  });

  @override
  Widget build(BuildContext context) {
    final c = ShopSurface.of(context);
    final ink = destructive ? c.destructive : c.ink;
    return InkWell(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: ShopSize.touchTarget),
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: c.line)),
        ),
        child: Row(
          children: [
            Icon(
              icon,
              size: ShopSize.icon,
              color: destructive ? c.destructive : c.inkMuted,
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Text(
                label,
                style: _identityText(
                  context,
                  c,
                  14,
                  weight: FontWeight.w500,
                  color: ink,
                ),
              ),
            ),
            Icon(
              Directionality.of(context) == TextDirection.rtl
                  ? Icons.chevron_left_rounded
                  : Icons.chevron_right_rounded,
              size: ShopSize.icon,
              color: c.inkFaint,
            ),
          ],
        ),
      ),
    );
  }
}

/// SHOP-D1: the tri-state theme switcher (system/light/dark)  the hub's
/// device-level preferences section, in the identity pixel language: a
/// muted 13 px section label over three square 44 px segments (1 px `line`
/// rules; the selected segment sits on `surfaceRaised` in `ink`, the rest
/// in `inkMuted`). Labels are the SHARED theme getters from
/// app_strings.dart (themeLabel/themeSystem/themeLight/themeDark  the D1
/// grant's copy already existed byte-identical in the base class, so
/// REUSED, nothing appended). The cubit read degrades silently when no
/// app-level provider exists (test harnesses)  the same posture as the
/// page's _signOut/_tryRepo seams; MaterialApp rebuilds the selection on
/// every flip through the watch subscription.
class _ThemeModeSwitcher extends StatelessWidget {
  const _ThemeModeSwitcher();

  @override
  Widget build(BuildContext context) {
    final ThemeCubit? cubit = _tryWatchThemeCubit(context);
    if (cubit == null) return const SizedBox.shrink();
    final c = ShopSurface.of(context);
    final str = context.str;
    final mode = cubit.state;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          str.themeLabel,
          style: _identityText(context, c, 13, color: c.inkMuted),
        ),
        const SizedBox(height: AppSpacing.sm),
        Row(
          children: [
            _ThemeSegment(
              label: str.themeSystem,
              selected: mode == ThemeMode.system,
              onTap: () => cubit.set(ThemeMode.system),
            ),
            const SizedBox(width: AppSpacing.xs),
            _ThemeSegment(
              label: str.themeLight,
              selected: mode == ThemeMode.light,
              onTap: () => cubit.set(ThemeMode.light),
            ),
            const SizedBox(width: AppSpacing.xs),
            _ThemeSegment(
              label: str.themeDark,
              selected: mode == ThemeMode.dark,
              onTap: () => cubit.set(ThemeMode.dark),
            ),
          ],
        ),
      ],
    );
  }

  /// Degradation seam: the provider lookup must NEVER crash a composition
  /// that lacks it (account_hub_test's harnesses register only the
  /// bell/banner cubits)  no provider = the switcher stays hidden.
  /// Catching the lookup throw is safe: it fires before any dependency is
  /// registered on the element.
  ThemeCubit? _tryWatchThemeCubit(BuildContext context) {
    try {
      return context.watch<ThemeCubit>();
    } catch (_) {
      return null;
    }
  }
}

/// One square segment of [_ThemeModeSwitcher]: 44 px touch target, 1 px
/// rule border (raised on the selected side), 13 px label  selected reads
/// `ink` on `surfaceRaised`, unselected `inkMuted` on the page surface.
/// Every colour is a Shop slot (no hardcoded colours).
class _ThemeSegment extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _ThemeSegment({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = ShopSurface.of(context);
    return Expanded(
      child: InkWell(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: ShopSize.touchTarget),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? c.surfaceRaised : null,
            border: Border.all(color: selected ? c.lineControl : c.line),
          ),
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: _identityText(
              context,
              c,
              13,
              weight: selected ? FontWeight.w700 : FontWeight.w500,
              color: selected ? c.ink : c.inkMuted,
            ),
          ),
        ),
      ),
    );
  }
}
