part of '../pages/catalog_page.dart';

/// Search field with the clear suffix (S-5): the suffix tracks the raw
/// controller text; the query itself arrives debounced via [onChanged].
/// CATALOG-UX round 6: pinned search header  fixed extent (M3 field 56 +
/// 4px breathing top and bottom), opaque surface. The field itself fills
/// the SizedBox, so theme density changes can't overflow the header.
/// SHOP-W4B4 (identity branch only): §9-05 toolbar field = 40 tall, square,
/// 1px line-control border  extent 40 + 8. Flag OFF = today's 56/64.
class _SearchHeaderDelegate extends SliverPersistentHeaderDelegate {
  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;
  final VoidCallback onScan;

  static const double _fieldHeight = 56;

  /// SHOP-W4B4: the identity toolbar field height (§9-05 "40 tall").
  static const double _identityFieldHeight = 40;

  const _SearchHeaderDelegate({
    required this.controller,
    required this.onChanged,
    required this.onClear,
    required this.onScan,
  });

  @override
  double get maxExtent =>
      (shopIdentity ? _identityFieldHeight : _fieldHeight) + 8;

  @override
  double get minExtent => maxExtent;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    final scheme = Theme.of(context).colorScheme;
    // ── SHOP-W4B4: website-identity header (SHOP_IDENTITY=true only) ──────
    // Paper surface (§2.2 catalogue surface), same 4px breathing, 40px
    // field. Callbacks unchanged  pixels only.
    if (shopIdentity) {
      return Material(
        color: ShopSurface.of(context).surface,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
          child: SizedBox(
            height: _identityFieldHeight,
            child: _SearchField(
              controller: controller,
              onChanged: onChanged,
              onClear: onClear,
              onScan: onScan,
            ),
          ),
        ),
      );
    }
    return Material(
      color: scheme.surface,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
        child: SizedBox(
          height: _fieldHeight,
          child: _SearchField(
            controller: controller,
            onChanged: onChanged,
            onClear: onClear,
            onScan: onScan,
          ),
        ),
      ),
    );
  }

  @override
  bool shouldRebuild(covariant _SearchHeaderDelegate oldDelegate) =>
      oldDelegate.controller != controller;
}

class _SearchField extends StatelessWidget {
  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;

  /// CATALOG-UX round 3: the barcode-scan entry beside the mic.
  final VoidCallback onScan;

  const _SearchField({
    required this.controller,
    required this.onChanged,
    required this.onClear,
    required this.onScan,
  });

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    // ── SHOP-W4B4: website-identity field (SHOP_IDENTITY=true only) ───────
    if (shopIdentity) return _buildIdentity(context, str);
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: controller,
      builder: (context, value, _) => TextField(
        controller: controller,
        onChanged: onChanged,
        textInputAction: TextInputAction.search,
        decoration: InputDecoration(
          hintText: str.search,
          prefixIcon: const Icon(Icons.search_rounded),
          // T3: the mic is ALWAYS visible (voice is an entry, never a
          // blocker); the clear suffix still only appears with text.
          // Semantics via the existing clearFilters string (the empty state
          // equates query + filters).
          suffixIcon: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (value.text.isNotEmpty)
                IconButton(
                  tooltip: str.clearFilters,
                  icon: const Icon(Icons.close_rounded),
                  onPressed: onClear,
                ),
              IconButton(
                tooltip: str.scanTitle,
                icon: const Icon(Icons.qr_code_scanner_rounded),
                onPressed: onScan,
              ),
              const _VoiceButton(),
            ],
          ),
        ),
      ),
    );
  }

  // ── SHOP-W4B4: website-identity search field (SHOP_IDENTITY=true only) ──
  // §9-05 toolbar field: square, transparent fill, 1 px line-control border
  // (§8 theme contract: focused = 2 px ink). 40px tall with 40×40 icon
  // slots (ShopSize.iconButton) so the suffix actions fit the field.
  // EVERY callback/tooltip/icon is the flag-off one  pixels only; the
  // debounce/folding search logic is untouched (page-owned anyway).
  Widget _buildIdentity(BuildContext context, AppStrings str) {
    final c = ShopSurface.of(context);
    final isAr = Directionality.of(context) == TextDirection.rtl;
    final bodyFamily = isAr ? ShopFonts.bodyArabic : ShopFonts.bodyLatin;
    OutlineInputBorder edge(Color color, double width) => OutlineInputBorder(
      borderRadius: BorderRadius.zero,
      borderSide: BorderSide(color: color, width: width),
    );
    IconButton suffixButton(
      String tooltip,
      IconData icon,
      VoidCallback? onPressed,
    ) => IconButton(
      tooltip: tooltip,
      constraints: const BoxConstraints.tightFor(width: 40, height: 40),
      padding: EdgeInsets.zero,
      icon: Icon(icon, size: ShopSize.iconHeader, color: c.inkMuted),
      onPressed: onPressed,
    );
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: controller,
      builder: (context, value, _) => TextField(
        controller: controller,
        onChanged: onChanged,
        textInputAction: TextInputAction.search,
        cursorColor: c.ink,
        style: TextStyle(fontFamily: bodyFamily, fontSize: 14, color: c.ink),
        decoration: InputDecoration(
          isDense: true,
          filled: false,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 12,
            vertical: 12,
          ),
          hintText: str.search,
          hintStyle: TextStyle(
            fontFamily: bodyFamily,
            fontSize: 14,
            color: c.inkFaint,
          ),
          prefixIcon: const Icon(Icons.search_rounded, size: ShopSize.icon),
          prefixIconConstraints: const BoxConstraints(
            minWidth: 40,
            minHeight: 40,
          ),
          suffixIconConstraints: const BoxConstraints(
            minWidth: 40,
            minHeight: 40,
          ),
          // Same structure as the flag-off suffix: clear-when-text, scan,
          // mic  same tooltips, same callbacks.
          suffixIcon: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (value.text.isNotEmpty)
                suffixButton(str.clearFilters, Icons.close_rounded, onClear),
              suffixButton(
                str.scanTitle,
                Icons.qr_code_scanner_rounded,
                onScan,
              ),
              const _VoiceButton(),
            ],
          ),
          border: edge(c.lineControl, 1),
          enabledBorder: edge(c.lineControl, 1),
          focusedBorder: edge(c.ink, 2),
        ),
      ),
    );
  }
}

/// T3: the mic entry  toggles a voice session; primary-tinted while
/// listening so the live state is visible at the entry point itself.
class _VoiceButton extends StatelessWidget {
  const _VoiceButton();

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    return BlocBuilder<VoiceSearchCubit, VoiceSearchState>(
      builder: (context, vs) {
        final listening = vs.status == VoiceSearchStatus.listening;
        // SHOP-W4B4 (identity): 40×40 slot to fit the identity field;
        // listening tint = brand-red token, idle = inkMuted. Flag OFF =
        // untouched defaults (null constraints/padding, scheme.primary).
        final identity = shopIdentity;
        return IconButton(
          tooltip: str.voiceSearchHint,
          constraints: identity
              ? const BoxConstraints.tightFor(width: 40, height: 40)
              : null,
          padding: identity ? EdgeInsets.zero : null,
          icon: Icon(
            listening ? Icons.mic_rounded : Icons.mic_none_rounded,
            size: identity ? ShopSize.iconHeader : null,
            color: listening
                ? (identity
                      ? ShopSurface.of(context).signal
                      : Theme.of(context).colorScheme.primary)
                : identity
                ? ShopSurface.of(context).inkMuted
                : null,
          ),
          onPressed: () => context.read<VoiceSearchCubit>().toggle(),
        );
      },
    );
  }
}
