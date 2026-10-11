part of 'checkout_page.dart';

// ── SHOP-F1: the §8 checkout anatomy pieces (SHOP-TRIM-2 precedent  part
// of the checkout page library; 500L cap AGENTS §4.8). Identity-native:
// ShopSurface tokens only, no hardcoded strings/colors. ────────────────────

/// W2 (handoff README §12 item 5): Egyptian mobile  spaces and dashes
/// stripped FIRST, then the full-shape match.
final RegExp _egyptMobileRe = RegExp(r'^(?:(?:\+|00)?20)?0?1[0125]\d{8}$');

String _stripMobileSeparators(String v) => v.replaceAll(RegExp(r'[\s-]'), '');

/// House email shape (sign-up/forgot-password twin): the optional checkout
/// email accepts empty, but a typed value must look like a mailbox.
final RegExp _emailShapeRe = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

/// B10-1 twin (quote_page): blank → null so the payload key stays clean.
String? _blankNull(String v) {
  final t = v.trim();
  return t.isEmpty ? null : t;
}

/// §8 payment pair  ordering IS a quote request; COD is the alternative
/// marker. Neither rides the submit payload (no payment key exists  same
/// call, same shape).
enum _CheckoutPayment { quote, cod }

/// One §8 field row: label 14/500 ABOVE the field (+ red `*` when
/// required), 20 px to the next row, inline errorText under the field.
/// Q-FIX-4: [onChanged] is optional  keystroke-driven rebuilds are scoped
/// (the CTA/error ListenableBuilders own validity now), so rows that need
/// no per-keystroke work (address/business/notes) pass none.
class _CheckoutFieldRow extends StatelessWidget {
  final TextEditingController ctrl;
  final String label;
  final String? error;
  final int? maxLength;
  final int? maxLines;
  final TextInputType? keyboardType;
  final String? hint;
  final ValueChanged<String>? onChanged;

  /// false = the optional §8 rows (email/business/notes)  no red mark.
  final bool isRequired;

  const _CheckoutFieldRow({
    required this.ctrl,
    required this.label,
    this.onChanged,
    this.error,
    this.maxLength,
    this.maxLines = 1,
    this.keyboardType,
    this.hint,
    this.isRequired = true,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _CheckoutLabel(label, isRequired: isRequired),
          const SizedBox(height: 8),
          TextField(
            controller: ctrl,
            maxLength: maxLength,
            maxLines: maxLines,
            keyboardType: keyboardType,
            textInputAction: TextInputAction.next,
            onChanged: onChanged,
            decoration: _checkoutFieldDeco(
              context,
              hintText: hint,
              errorText: error,
            ),
          ),
        ],
      ),
    );
  }
}

/// The governorate dropdown row  the 27 Egypt pairs render by locale. A
/// plain DropdownButton (NOT the deprecated DropdownButtonFormField.value)
/// so a submit-clear resets the visible value and the 1 px lineControl
/// fence is ours.
class _CheckoutGovRow extends StatelessWidget {
  final int? govIndex;
  final ValueChanged<int?> onChanged;

  const _CheckoutGovRow({required this.govIndex, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    final c = ShopSurface.of(context);
    final isAr = Directionality.of(context) == TextDirection.rtl;
    final type = ShopType(
      isArabic: isAr,
      screenWidth: MediaQuery.sizeOf(context).width,
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _CheckoutLabel(str.checkoutGovernorate),
          const SizedBox(height: 8),
          Container(
            decoration: BoxDecoration(border: Border.all(color: c.lineControl)),
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: DropdownButton<int>(
              value: govIndex,
              isExpanded: true,
              underline: const SizedBox.shrink(),
              borderRadius: BorderRadius.zero,
              hint: Text(
                str.checkoutSelectGovernorate,
                style: type.bodySm.copyWith(color: c.inkFaint),
              ),
              items: [
                for (var i = 0; i < kEgyptGovernorates.length; i++)
                  DropdownMenuItem(
                    value: i,
                    child: Text(
                      isAr
                          ? kEgyptGovernorates[i].ar
                          : kEgyptGovernorates[i].en,
                      style: type.bodySm,
                    ),
                  ),
              ],
              onChanged: onChanged,
            ),
          ),
        ],
      ),
    );
  }
}

/// §8 "Your order" summary  lines count + TOTAL (mono LATIN via W2's
/// formatMoney, currency AFTER the number §11), read-only from the cart.
class _CheckoutSummary extends StatelessWidget {
  final AppStrings str;
  final CartState cart;
  final PriceStrategy strategy;

  const _CheckoutSummary({
    required this.str,
    required this.cart,
    required this.strategy,
  });

  @override
  Widget build(BuildContext context) {
    final c = ShopSurface.of(context);
    final isAr = Directionality.of(context) == TextDirection.rtl;
    final type = ShopType(
      isArabic: isAr,
      screenWidth: MediaQuery.sizeOf(context).width,
    );
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(border: Border.all(color: c.line)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            isAr
                ? str.checkoutOrderSummary
                : str.checkoutOrderSummary.toUpperCase(),
            style: type.eyebrow.copyWith(color: c.inkFaint),
          ),
          const SizedBox(height: 8),
          Text(
            str.checkoutLinesCount(cart.lines.length),
            style: type.bodySm.copyWith(color: c.inkMuted),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Text(
                str.total,
                style: type.label.copyWith(fontWeight: FontWeight.w600),
              ),
              const Spacer(),
              Text(
                '${formatMoney(cart.payable(strategy))} ${str.egp}',
                style: type.totalDrawer,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// §8 payment radio pair  the tier-selector row pattern (label + control
/// in bordered rows); neither option rides the payload today. One
/// [RadioGroup] manages the pair (the 3.32+ API  per-radio groupValue/
/// onChanged are deprecated).
class _CheckoutPaymentSection extends StatelessWidget {
  final _CheckoutPayment payment;
  final ValueChanged<_CheckoutPayment> onPick;

  const _CheckoutPaymentSection({required this.payment, required this.onPick});

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    final c = ShopSurface.of(context);
    final isAr = Directionality.of(context) == TextDirection.rtl;
    final type = ShopType(
      isArabic: isAr,
      screenWidth: MediaQuery.sizeOf(context).width,
    );
    Widget option(_CheckoutPayment value, String label) => InkWell(
      onTap: () => onPick(value),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        decoration: BoxDecoration(
          border: Border.all(color: payment == value ? c.lineControl : c.line),
        ),
        child: Row(
          children: [
            Radio<_CheckoutPayment>(value: value),
            Expanded(child: Text(label, style: type.label)),
          ],
        ),
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          isAr ? str.shopFilters : str.shopFilters.toUpperCase(),
          style: type.eyebrow.copyWith(color: c.inkFaint),
        ),
        const SizedBox(height: 8),
        RadioGroup<_CheckoutPayment>(
          groupValue: payment,
          onChanged: (v) => onPick(v!),
          child: Column(
            children: [
              option(_CheckoutPayment.quote, str.checkoutPaymentQuote),
              const SizedBox(height: 8),
              option(_CheckoutPayment.cod, str.checkoutPaymentCod),
            ],
          ),
        ),
      ],
    );
  }
}

/// §8 field label: 14/500 above the field, red `*` when required (the
/// optional rows pass the label without the mark via [isRequired]).
class _CheckoutLabel extends StatelessWidget {
  final String label;
  final bool isRequired;

  const _CheckoutLabel(this.label, {this.isRequired = true});

  @override
  Widget build(BuildContext context) {
    final c = ShopSurface.of(context);
    final type = ShopType(
      isArabic: Directionality.of(context) == TextDirection.rtl,
      screenWidth: MediaQuery.sizeOf(context).width,
    );
    return Text.rich(
      TextSpan(
        text: label,
        children: [
          if (isRequired)
            TextSpan(
              text: ' *',
              style: TextStyle(color: c.signal),
            ),
        ],
      ),
      style: type.label,
    );
  }
}

/// Square 44 px field: 1 px lineControl border, 2 px ink focus  twin of
/// W4B6's `_identityFieldDeco` with the error borders from the identity
/// input theme.
InputDecoration _checkoutFieldDeco(
  BuildContext context, {
  String? hintText,
  String? errorText,
}) {
  final c = ShopSurface.of(context);
  OutlineInputBorder edge(Color color, [double width = 1]) =>
      OutlineInputBorder(
        borderRadius: BorderRadius.zero,
        borderSide: BorderSide(color: color, width: width),
      );
  return InputDecoration(
    constraints: const BoxConstraints(minHeight: ShopSize.touchTarget),
    border: edge(c.lineControl),
    enabledBorder: edge(c.lineControl),
    focusedBorder: edge(c.ink, 2),
    errorBorder: edge(c.destructive),
    focusedErrorBorder: edge(c.destructive, 2),
    errorText: errorText,
    errorStyle: TextStyle(color: c.destructive, fontSize: 12),
    hintText: hintText,
    hintStyle: TextStyle(color: c.inkFaint, fontSize: 14),
    isDense: true,
  );
}
