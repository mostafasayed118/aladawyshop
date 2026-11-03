part of '../pages/quote_page.dart';

/// ORG-1: verbatim move of the website-identity quote line + its stepper
/// from quote_page.dart (same part library  private symbols stay visible,
/// no visibility or behavior change; the method family is self-contained).

extension _QuoteIdentityLine on _QuotePageState {
  // SHOP-W4B3: website-identity quote line (SHOP_IDENTITY=true only)
  // Mirror of the handoff README §8 "Quote line" anatomy on the ShopSurface
  // tokens: 80×80 image (1 px line fence, surfaceRaised fallback) · name
  // (14/600) + "Code <code>" (mono 11, inkFaint) · remove `x` at the end ·
  // tier/option tags (mono 10, bordered) · stepper on the start side (40 px
  // hairline box, mono number), line total on the end side (mono 14/500 +
  // currency, with the unit price "30 / pack" in mono 10 below) · 20 px
  // vertical padding · 1 px bottom rule. Every money/qty figure routes
  // through W2's formatMoney (LATIN digits  the §3.1/§12.3 verdict).
  // Behavior is UNTOUCHED  pixels only: the same page-owned controller/
  // focus seeding runs above, the callbacks are the SAME closures (setQty,
  // _removeLineWithUndo, _toggleNote, setNote), the floor hint keeps the
  // exact flag-off expression, and the note section below is the flag-off
  // code verbatim (ambient styling  not part of the handoff anatomy).
  // The per-line tier/option tags are DESCRIPTIVE: the cart carries one
  // cart-wide tier and no per-line option selection yet (W4B2 precedent —
  // cart option wiring = later wave); the tags render the line's tier and
  // the product's W3-DATA option labels.
  // MISSING LABELS (frozen l10n): none  tags reuse str.wholesale/str.retail;
  // option labels are options_json data.
  Widget _identityLine(
    BuildContext context,
    CartCubit cubit,
    CartLine l,
    PriceStrategy strategy,
    TextEditingController noteCtrl,
    FocusNode noteFocus,
    String? note,
  ) {
    final str = context.str;
    final c = ShopSurface.of(context);
    final tt = Theme.of(context).textTheme;
    final isAr = Directionality.of(context) == TextDirection.rtl;
    final p = l.product;
    final code = p.code;
    // E4-PERLINE: the row is LINE-resolved  the tag, the unit price and the
    // total read the line's OWN tier (stamp wins; unstamped follows the
    // quote-level strategy), never the cart-wide strategy alone.
    final resolvedTier =
        l.tier ??
        (strategy is WholesaleStrategy
            ? QuoteTier.wholesale
            : QuoteTier.retail);
    final lineStrategy = resolvedTier == QuoteTier.wholesale
        ? WholesaleStrategy()
        : RetailStrategy();
    final price = lineStrategy.price(p);
    final options = _identityOptions(p.optionsJson, isAr);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 20),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: c.line)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: ShopSize.lineThumb,
                height: ShopSize.lineThumb,
                decoration: BoxDecoration(
                  color: c.surfaceRaised,
                  border: Border.all(color: c.line),
                ),
                child: AdawyProductImage(
                  imageUrl: p.imagePath,
                  fit: BoxFit.cover,
                  cacheWidth: 240,
                  errorWidget: (_, _, _) => Icon(
                    Icons.inventory_2_rounded,
                    color: c.inkMuted,
                    size: 40,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      str.productName(p.nameAr, p.nameEn),
                      style: _identityText(
                        context,
                        c,
                        14,
                        weight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      '${str.pdfCode} ${p.code}',
                      style: _identityText(
                        context,
                        c,
                        11,
                        mono: true,
                        color: c.inkFaint,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        // E4-PERLINE (B2): the tag IS the tap affordance
                        // it renders the LINE's resolved tier and cycles it
                        // via setTier on tap. The tag's look is untouched
                        // (existing tokens only, no new colors).
                        Semantics(
                          button: true,
                          label: resolvedTier == QuoteTier.wholesale
                              ? str.wholesale
                              : str.retail,
                          child: GestureDetector(
                            onTap: () => cubit.setTier(
                              code,
                              resolvedTier == QuoteTier.wholesale
                                  ? QuoteTier.retail
                                  : QuoteTier.wholesale,
                            ),
                            child: _identityTag(
                              context,
                              resolvedTier == QuoteTier.wholesale
                                  ? str.wholesale
                                  : str.retail,
                            ),
                          ),
                        ),
                        if (options != null)
                          for (final o in options)
                            _identityTag(context, o.label),
                      ],
                    ),
                    // B9-1: preemptive floor hint  the EXACT flag-off
                    // expression, exactly once (test-pinned copy).
                    if (p.minQty > 1 || p.qtyMultiple > 1)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          '${str.minOrder('${p.minQty}', str.unitLabel(p.unit))}'
                          '${p.qtyMultiple > 1 ? ' • ${str.qtyMultipleOf('${p.qtyMultiple}')}' : ''}',
                          style: _identityText(
                            context,
                            c,
                            12,
                            color: c.inkMuted,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              IconButton(
                // Same a11y label as the flag-off trash (CATALOG-UX round 8).
                tooltip: str.remove,
                icon: const Icon(Icons.close_rounded),
                onPressed: () => _removeLineWithUndo(cubit, l),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              // §8 quantity stepper (small, 40 px): hairline box, mono
              // number, internal 1 px separators  the SAME tooltips as the
              // flag-off row. QA-2 T-QTY: the minus is disabled AT the floor
              // and both buttons jump by the row's multiple via the shared
              // quantity-rules clamp (never off-multiple, never below min).
              Container(
                height: ShopSize.stepper,
                decoration: BoxDecoration(border: Border.all(color: c.line)),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _identityStepBtn(
                      context,
                      Icons.remove_circle_outline_rounded,
                      str.qtyDecrease,
                      canDecrementQty(l.qty, minQty: p.minQty)
                          ? () => cubit.setQty(
                              code,
                              steppedDownQty(
                                l.qty,
                                minQty: p.minQty,
                                qtyMultiple: p.qtyMultiple,
                              ),
                            )
                          : null,
                    ),
                    Container(
                      constraints: const BoxConstraints(minWidth: 40),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        border: BorderDirectional(
                          start: BorderSide(color: c.line),
                          end: BorderSide(color: c.line),
                        ),
                      ),
                      child: Text(
                        '${l.qty}',
                        style: _identityText(context, c, 14, mono: true),
                      ),
                    ),
                    _identityStepBtn(
                      context,
                      Icons.add_circle_outline_rounded,
                      str.qtyIncrease,
                      () => cubit.setQty(
                        code,
                        steppedUpQty(
                          l.qty,
                          minQty: p.minQty,
                          qtyMultiple: p.qtyMultiple,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const Spacer(),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Wrap(
                    crossAxisAlignment: WrapCrossAlignment.end,
                    spacing: 4,
                    children: [
                      Text(
                        formatMoney(l.total(strategy)),
                        style: _identityText(
                          context,
                          c,
                          14,
                          mono: true,
                          weight: FontWeight.w500,
                        ),
                      ),
                      Text(
                        str.egp,
                        style: _identityText(
                          context,
                          c,
                          10,
                          mono: true,
                          color: c.inkMuted,
                        ),
                      ),
                    ],
                  ),
                  Text(
                    '${formatMoney(price)} / ${str.unitLabel(p.unit)}',
                    style: _identityText(
                      context,
                      c,
                      10,
                      mono: true,
                      color: c.inkMuted,
                    ),
                  ),
                ],
              ),
            ],
          ),
          // T2b: per-line note  open editor, collapsed preview, or
          // affordance (verbatim flag-off branches; same controllers).
          if (_noteOpen.contains(code))
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.sm),
              child: TextField(
                controller: noteCtrl,
                focusNode: noteFocus,
                maxLength: CartLine.maxNoteLength,
                maxLines: 2,
                textInputAction: TextInputAction.done,
                onChanged: (v) => cubit.setNote(code, v.isEmpty ? null : v),
                decoration: InputDecoration(
                  hintText: str.cartNoteHint,
                  isDense: true,
                  border: const OutlineInputBorder(),
                ),
              ),
            )
          else if (note != null && note.isNotEmpty)
            InkWell(
              onTap: () => _toggleNote(code),
              child: Padding(
                padding: const EdgeInsets.only(top: AppSpacing.sm),
                child: Text(
                  note,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: tt.bodySmall,
                ),
              ),
            )
          else
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.xs),
              child: TextButton.icon(
                onPressed: () => _toggleNote(code),
                icon: const Icon(Icons.sticky_note_2_outlined),
                label: Text(str.cartAddNote),
              ),
            ),
        ],
      ),
    );
  }

  /// One identity stepper button (inside the hairline box): 38 px square
  /// (40 box − the 1 px border pair), zero padding, tooltip preserved.
  Widget _identityStepBtn(
    BuildContext context,
    IconData icon,
    String tooltip,
    VoidCallback? onPressed,
  ) => SizedBox.square(
    dimension: ShopSize.stepper - 2,
    child: IconButton(
      tooltip: tooltip,
      icon: Icon(icon),
      onPressed: onPressed,
      padding: EdgeInsets.zero,
    ),
  );
}
