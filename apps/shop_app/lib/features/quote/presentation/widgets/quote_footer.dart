part of '../pages/quote_page.dart';

/// Verbatim extract of the quote page footer (coupon entry + customer
/// identity + delivery entry + tier chip + totals + applied rows + send
/// CTA)  no behavior change. Controllers/focus stay page-owned; they are
/// passed in and mutated exactly as before.
class _QuoteFooter extends StatelessWidget {
  final CartState cart;
  final CartCubit cubit;
  final PriceStrategy strategy;
  final bool wholesale;
  final bool sending;
  final bool couponRejected;
  final TextEditingController couponCtrl;
  final TextEditingController customerNameCtrl;
  final FocusNode customerNameFocus;
  final List<String> recentCustomers;
  final TextEditingController customerPhoneCtrl;
  final TextEditingController addressCtrl;
  final TextEditingController slotCtrl;
  final Future<void> Function(String code) onApplyCoupon;
  final VoidCallback onSetCustomer;
  final VoidCallback onSetDelivery;
  final VoidCallback onSend;

  const _QuoteFooter({
    required this.cart,
    required this.cubit,
    required this.strategy,
    required this.wholesale,
    required this.sending,
    required this.couponRejected,
    required this.couponCtrl,
    required this.customerNameCtrl,
    required this.customerNameFocus,
    required this.recentCustomers,
    required this.customerPhoneCtrl,
    required this.addressCtrl,
    required this.slotCtrl,
    required this.onApplyCoupon,
    required this.onSetCustomer,
    required this.onSetDelivery,
    required this.onSend,
  });

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    final scheme = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    // SHOP-W4B3: identity branch first  flag OFF falls through to today's
    // GlassCard footer untouched (byte-identical rendering).
    if (_shopIdentity) return _identityFooter(context);
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.xl),
      child: GlassCard(
        child: Column(
          children: [
            // SHOP-CLOSE-LOOP: coupon ENTRY  the typed code goes
            // through the cubit's SERVER catalog seam (validated
            // apply); the field's own status line carries the
            // applied/invalid copy.
            AdawyCouponField(
              controller: couponCtrl,
              // Q-FIX-17: "applied" is honest only when the coupon BOTH
              // exists AND still discounts (an expired/zero-discount code
              // degrades the field to neutral — same discount>0 gate the
              // applied row below already uses; existing copy only).
              // Q-FIX-16: the cubit's in-flight gate wires `enabled` —
              // repeated taps can't fire concurrent catalog fetches.
              status: (cart.coupon != null && cart.discount(strategy) > 0)
                  ? CouponFieldStatus.applied
                  : (couponRejected
                        ? CouponFieldStatus.invalid
                        : CouponFieldStatus.none),
              enabled: !cubit.applyingCoupon,
              onSubmitted: (code) => onApplyCoupon(code),
            ),
            // B10-1: optional customer identity  rides the
            // payload + PDF + history + the quote draft. Above the
            // delivery block: WHO the order is for comes before
            // WHERE it goes.
            // B11-7: RawAutocomplete over the local history's
            // distinct names  a repeat customer is one tap away.
            // Empty history = zero options = behaves as a plain
            // field (the overlay never opens).
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.sm),
              child: RawAutocomplete<String>(
                textEditingController: customerNameCtrl,
                focusNode: customerNameFocus,
                optionsBuilder: (v) {
                  final t = v.text.trim();
                  return [
                    for (final n in recentCustomers)
                      if (t.isEmpty || n.contains(t)) n,
                  ].take(4);
                },
                onSelected: (n) {
                  customerNameCtrl.text = n;
                  onSetCustomer();
                },
                fieldViewBuilder: (context, ctrl, focus, onFieldSubmitted) =>
                    TextField(
                      controller: ctrl,
                      focusNode: focus,
                      maxLength: maxDeliveryFieldLength,
                      textInputAction: TextInputAction.next,
                      onChanged: (_) => onSetCustomer(),
                      decoration: InputDecoration(
                        labelText: str.quoteCustomerName,
                        isDense: true,
                        border: const OutlineInputBorder(),
                      ),
                    ),
                optionsViewBuilder: (context, onSelected, options) => Align(
                  alignment: AlignmentDirectional.topStart,
                  child: Material(
                    elevation: 4,
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                    // Docs pattern: bounded box, NOT
                    // shrinkWrap/IntrinsicWidth  a ListView
                    // cannot compute intrinsic dimensions.
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(
                        maxWidth: 420,
                        maxHeight: 220,
                      ),
                      child: ListView.builder(
                        padding: const EdgeInsets.symmetric(
                          vertical: AppSpacing.xs,
                        ),
                        itemCount: options.length,
                        itemBuilder: (_, i) {
                          final n = options.elementAt(i);
                          return ListTile(
                            dense: true,
                            leading: const Icon(Icons.person_rounded),
                            title: Text(
                              n,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            onTap: () => onSelected(n),
                          );
                        },
                      ),
                    ),
                  ),
                ),
              ),
            ),
            TextField(
              controller: customerPhoneCtrl,
              maxLength: maxDeliveryFieldLength,
              keyboardType: TextInputType.phone,
              textInputAction: TextInputAction.next,
              onChanged: (_) => onSetCustomer(),
              decoration: InputDecoration(
                labelText: str.quoteCustomerPhone,
                isDense: true,
                border: const OutlineInputBorder(),
              ),
            ),
            // SHOP-CLOSE-LOOP: delivery draft entry  address +
            // slot note ride the payload; both capped at the
            // server's 280 (maxLength + the service guard). No
            // fee entry  no fee schedule exists client-side.
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.sm),
              child: TextField(
                controller: addressCtrl,
                maxLength: maxDeliveryFieldLength,
                maxLines: 2,
                textInputAction: TextInputAction.next,
                onChanged: (_) => onSetDelivery(),
                decoration: InputDecoration(
                  labelText: str.deliveryAddress,
                  isDense: true,
                  border: const OutlineInputBorder(),
                ),
              ),
            ),
            TextField(
              controller: slotCtrl,
              maxLength: maxDeliveryFieldLength,
              maxLines: 2,
              textInputAction: TextInputAction.done,
              onChanged: (_) => onSetDelivery(),
              decoration: InputDecoration(
                labelText: str.deliverySlot,
                isDense: true,
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            // CATALOG-UX round 2: Wrap, not Row  at phone width
            // (390) the label + tier chip + money refused to fit
            // one line and overflowed; now the money wraps to its
            // own line instead of painting off-card. spaceBetween
            // keeps the wide layout identical (label+chip | total).
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.xs,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                // UXD1: the total group used to be a Row(min)
                // INSIDE this Wrap  a Wrap hands its children
                // UNBOUNDED width, so the inner Row could never
                // wrap and its min-content overflowed the run
                // limit by 109px @375 @2.0. The elements are now
                // direct Wrap children: the run limit applies to
                // each, and overflow splits into runs instead.
                // Single-run rendering (wide/1.0-scale) keeps the
                // label → chip → money order with spaceBetween.
                Text(str.total, style: tt.titleMedium),
                // TASK 34-S4: the active tier rides beside the total —
                // a price without its tier is ambiguous. It follows
                // the catalog switch (the context.select above is the
                // single source); flipping it there reprices and
                // relabels this chip together.
                // E4-PERLINE: a MIXED cart (resolved line tiers disagree)
                // labels the chip tierMixed  the payable is already
                // honest via the per-line totals.
                Chip(
                  label: Text(
                    quoteLinesMixed(cart, strategy)
                        ? str.tierMixed
                        : (wholesale ? str.wholesale : str.retail),
                  ),
                  visualDensity: VisualDensity.compact,
                  labelStyle: tt.labelMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                  backgroundColor: scheme.surfaceContainerHighest.withValues(
                    alpha: 0.6,
                  ),
                ),
                // SHOP-CLIENT: display-only payable = subtotal −
                // coupon discount + delivery fee (equals the plain
                // total when neither is set).
                Text(
                  '${formatMoney(cart.payable(strategy))} ${str.egp}',
                  style: tt.titleLarge?.copyWith(fontWeight: FontWeight.w900),
                ),
              ],
            ),
            // SHOP-CLIENT task 1: the applied coupon row  the CODE
            // is the label (data, not a string literal); tapping the
            // X reverts the display total to the plain subtotal.
            // SHOP-CLOSE-LOOP: application now goes through the
            // AdawyCouponField above → CartCubit.applyCoupon
            // (server catalog).
            if (cart.coupon != null && cart.discount(strategy) > 0)
              Padding(
                padding: const EdgeInsets.only(top: AppSpacing.xs),
                child: Row(
                  children: [
                    Flexible(
                      child: Text(
                        cart.coupon!.code,
                        style: tt.labelMedium?.copyWith(
                          color: scheme.onSurfaceVariant,
                          fontWeight: FontWeight.w700,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      '-${formatMoney(cart.discount(strategy))} ${str.egp}',
                      style: tt.titleSmall?.copyWith(
                        color: scheme.primary,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    IconButton(
                      tooltip: str.remove,
                      // R3 a11y: drop the compact density  the
                      // coupon-clear X keeps a 48dp tap target.
                      icon: const Icon(Icons.cancel_outlined),
                      onPressed: () => cubit.clearCoupon(),
                    ),
                  ],
                ),
              ),
            // SHOP-CLIENT task 3: the delivery fee shows beside the
            // payable (data-only  the amount is the information).
            if (cart.deliveryFee != null && cart.deliveryFee! > 0)
              Padding(
                padding: const EdgeInsets.only(top: AppSpacing.xs),
                child: Row(
                  children: [
                    const Spacer(),
                    Text(
                      '+${formatMoney(cart.deliveryFee!)} ${str.egp}',
                      style: tt.titleSmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: AppSpacing.sm),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: sending ? null : onSend,
                icon: sending
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.send_rounded),
                label: Text(str.quoteSend),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── SHOP-W4B3: website-identity footer (SHOP_IDENTITY=true only) ─────────
  //
  // Mirror of the handoff README §9 screen 11 on the ShopSurface tokens:
  // entry fields get square 1 px lineControl borders (focused = ink 2 px —
  // the identity field contract), TOTAL renders mono 24 via W2's formatMoney
  // (LATIN digits) with the currency AFTER the number (§11), the tier rides
  // a bordered §8 tag, and the send CTA is a full-width 44 px primary
  // (square, red  the identity FilledButton style) with the exact flag-off
  // icon/spinner/label logic.
  //
  // Behavior is UNTOUCHED  pixels only: the same controllers, the same
  // callbacks (onApplyCoupon/onSetCustomer/onSetDelivery/onSend), the same
  // composed money strings ('72 ج.م', '-8 ج.م', '+15 ج.م'  number-only
  // Latin via formatMoney + str.egp after), the same coupon X icon.
  //
  // MISSING LABELS (frozen l10n  rows SKIPPED, never hardcoded): the
  // screen-11 "Send the request" TITLE block (str.quoteSend IS the CTA
  // label  no separate title getter), the "No account needed…" sentence,
  // the prices-note sentence, and the "N LINE(S)" eyebrow  no getters.
  //
  // AdawyCouponField has no decoration API  it rides the ambient theme
  // (identity in production via app.dart's builder; default in the bare
  // test harness). Validators: none exist today (no Form on this page) —
  // unchanged by design (the W2 mobile-regex wiring is a legitimate skip).
  Widget _identityFooter(BuildContext context) {
    final str = context.str;
    final c = ShopSurface.of(context);
    OutlineInputBorder fieldBorder(Color color, [double width = 1]) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.zero,
          borderSide: BorderSide(color: color, width: width),
        );
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.xl),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(border: Border.all(color: c.line)),
        child: Column(
          children: [
            AdawyCouponField(
              controller: couponCtrl,
              // Q-FIX-17 + Q-FIX-16: same honesty + in-flight `enabled`
              // wiring as the flag-off branch above.
              status: (cart.coupon != null && cart.discount(strategy) > 0)
                  ? CouponFieldStatus.applied
                  : (couponRejected
                        ? CouponFieldStatus.invalid
                        : CouponFieldStatus.none),
              enabled: !cubit.applyingCoupon,
              onSubmitted: (code) => onApplyCoupon(code),
            ),
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.sm),
              child: RawAutocomplete<String>(
                textEditingController: customerNameCtrl,
                focusNode: customerNameFocus,
                optionsBuilder: (v) {
                  final t = v.text.trim();
                  return [
                    for (final n in recentCustomers)
                      if (t.isEmpty || n.contains(t)) n,
                  ].take(4);
                },
                onSelected: (n) {
                  customerNameCtrl.text = n;
                  onSetCustomer();
                },
                fieldViewBuilder: (context, ctrl, focus, onFieldSubmitted) =>
                    TextField(
                      controller: ctrl,
                      focusNode: focus,
                      maxLength: maxDeliveryFieldLength,
                      textInputAction: TextInputAction.next,
                      onChanged: (_) => onSetCustomer(),
                      decoration: InputDecoration(
                        labelText: str.quoteCustomerName,
                        isDense: true,
                        border: fieldBorder(c.lineControl),
                        enabledBorder: fieldBorder(c.lineControl),
                        focusedBorder: fieldBorder(c.ink, 2),
                      ),
                    ),
                optionsViewBuilder: (context, onSelected, options) => Align(
                  alignment: AlignmentDirectional.topStart,
                  child: Material(
                    elevation: 4,
                    borderRadius: BorderRadius.zero,
                    // Docs pattern: bounded box, NOT
                    // shrinkWrap/IntrinsicWidth  a ListView
                    // cannot compute intrinsic dimensions.
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(
                        maxWidth: 420,
                        maxHeight: 220,
                      ),
                      child: ListView.builder(
                        padding: const EdgeInsets.symmetric(
                          vertical: AppSpacing.xs,
                        ),
                        itemCount: options.length,
                        itemBuilder: (_, i) {
                          final n = options.elementAt(i);
                          return ListTile(
                            dense: true,
                            leading: const Icon(Icons.person_rounded),
                            title: Text(
                              n,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            onTap: () => onSelected(n),
                          );
                        },
                      ),
                    ),
                  ),
                ),
              ),
            ),
            TextField(
              controller: customerPhoneCtrl,
              maxLength: maxDeliveryFieldLength,
              keyboardType: TextInputType.phone,
              textInputAction: TextInputAction.next,
              onChanged: (_) => onSetCustomer(),
              decoration: InputDecoration(
                labelText: str.quoteCustomerPhone,
                isDense: true,
                border: fieldBorder(c.lineControl),
                enabledBorder: fieldBorder(c.lineControl),
                focusedBorder: fieldBorder(c.ink, 2),
              ),
            ),
            // SHOP-CLOSE-LOOP: delivery draft entry  address + slot note
            // ride the payload; both capped at the server's 280. No fee
            // entry  no fee schedule exists client-side.
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.sm),
              child: TextField(
                controller: addressCtrl,
                maxLength: maxDeliveryFieldLength,
                maxLines: 2,
                textInputAction: TextInputAction.next,
                onChanged: (_) => onSetDelivery(),
                decoration: InputDecoration(
                  labelText: str.deliveryAddress,
                  isDense: true,
                  border: fieldBorder(c.lineControl),
                  enabledBorder: fieldBorder(c.lineControl),
                  focusedBorder: fieldBorder(c.ink, 2),
                ),
              ),
            ),
            TextField(
              controller: slotCtrl,
              maxLength: maxDeliveryFieldLength,
              maxLines: 2,
              textInputAction: TextInputAction.done,
              onChanged: (_) => onSetDelivery(),
              decoration: InputDecoration(
                labelText: str.deliverySlot,
                isDense: true,
                border: fieldBorder(c.lineControl),
                enabledBorder: fieldBorder(c.lineControl),
                focusedBorder: fieldBorder(c.ink, 2),
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            // §9 screen 11: TOTAL (mono 24)  same Wrap recipe as the
            // flag-off footer (spaceBetween, overflow-safe runs); the tier
            // rides a bordered §8 tag with the SAME wholesale/retail copy.
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.xs,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  str.total,
                  style: _identityText(context, c, 14, weight: FontWeight.w600),
                ),
                _identityTag(
                  context,
                  // E4-PERLINE: mixed carts label the tag tierMixed (same
                  // bordered §8 tag, existing copy only).
                  quoteLinesMixed(cart, strategy)
                      ? str.tierMixed
                      : (wholesale ? str.wholesale : str.retail),
                ),
                Text(
                  '${formatMoney(cart.payable(strategy))} ${str.egp}',
                  style: _identityText(
                    context,
                    c,
                    24,
                    mono: true,
                    weight: FontWeight.w500,
                  ),
                ),
              ],
            ),
            // SHOP-CLIENT task 1: the applied coupon row  the CODE is the
            // label; tapping the X reverts the total (same icon/tooltip).
            if (cart.coupon != null && cart.discount(strategy) > 0)
              Padding(
                padding: const EdgeInsets.only(top: AppSpacing.xs),
                child: Row(
                  children: [
                    Flexible(
                      child: Text(
                        cart.coupon!.code,
                        style: _identityText(
                          context,
                          c,
                          12,
                          weight: FontWeight.w700,
                          color: c.inkMuted,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      '-${formatMoney(cart.discount(strategy))} ${str.egp}',
                      style: _identityText(
                        context,
                        c,
                        14,
                        mono: true,
                        weight: FontWeight.w500,
                        color: c.signal,
                      ),
                    ),
                    IconButton(
                      tooltip: str.remove,
                      icon: const Icon(Icons.cancel_outlined),
                      onPressed: () => cubit.clearCoupon(),
                    ),
                  ],
                ),
              ),
            // SHOP-CLIENT task 3: the delivery fee row (data-only).
            if (cart.deliveryFee != null && cart.deliveryFee! > 0)
              Padding(
                padding: const EdgeInsets.only(top: AppSpacing.xs),
                child: Row(
                  children: [
                    const Spacer(),
                    Text(
                      '+${formatMoney(cart.deliveryFee!)} ${str.egp}',
                      style: _identityText(context, c, 12, color: c.inkMuted),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: AppSpacing.sm),
            // Full-width 44 px primary CTA (§8/§9 screen 11).
            SizedBox(
              width: double.infinity,
              height: ShopSize.touchTarget,
              child: FilledButton.icon(
                onPressed: sending ? null : onSend,
                icon: sending
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.send_rounded),
                label: Text(str.quoteSend),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
