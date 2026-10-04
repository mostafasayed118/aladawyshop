import 'package:adawy_l10n/l10n_x.dart';
import 'package:flutter/material.dart';

import '../src/haptics/adawy_haptics.dart';
import '../theme/app_tokens.dart';

/// Feedback state the CALLER drives from its own validation result —
/// this widget never validates by itself (purity of the shared kit: the
/// coupon verdict comes from `resolveCoupon` in adawy_core or a server
/// response; the app owns the decision, the field owns the looks).
enum CouponFieldStatus { none, invalid, applied }

/// Coupon-code entry (CORE-SERVER batch): a labeled field with an apply
/// action and one status line under it.
///
/// Strings come from `context.str` only (HARD RULE 1 — `couponCode`,
/// `couponInvalid`, `couponApplied`); colors from `colorScheme` only
/// (HARD RULE 2 — `error` for the invalid state, `primary` for applied).
/// Submit paths: the apply button, TextInputAction.done, and Enter — all
/// hand the CURRENT trimmed text to [onSubmitted]; the caller decides the
/// new [status]. The text is NOT cleared automatically so the user can
/// correct a typo after `invalid`.
class AdawyCouponField extends StatelessWidget {
  final TextEditingController controller;

  /// Called with the trimmed code on apply (button / done / enter).
  /// An empty field never calls back.
  final ValueChanged<String> onSubmitted;

  final CouponFieldStatus status;

  /// Disables both the field and the apply action (e.g. while the
  /// coupon is being verified server-side).
  final bool enabled;

  const AdawyCouponField({
    super.key,
    required this.controller,
    required this.onSubmitted,
    this.status = CouponFieldStatus.none,
    this.enabled = true,
  });

  void _submit(BuildContext context) {
    final code = controller.text.trim();
    if (code.isEmpty) return;
    AdawyHaptics.light();
    onSubmitted(code);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final str = context.str;

    final statusText = switch (status) {
      CouponFieldStatus.none => null,
      CouponFieldStatus.invalid => str.couponInvalid,
      CouponFieldStatus.applied => str.couponApplied,
    };
    final statusColor = switch (status) {
      CouponFieldStatus.none => null,
      CouponFieldStatus.invalid => scheme.error,
      CouponFieldStatus.applied => scheme.primary,
    };

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextField(
          controller: controller,
          enabled: enabled,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _submit(context),
          decoration: InputDecoration(
            labelText: str.couponCode,
            prefixIcon: const Icon(Icons.local_offer_outlined),
            suffixIcon: IconButton(
              tooltip: str.couponCode,
              onPressed:
                  enabled ? () => _submit(context) : null,
              icon: const Icon(Icons.check_rounded),
            ),
          ),
        ),
        if (statusText != null) ...[
          const SizedBox(height: AppSpacing.xs),
          Row(
            children: [
              Icon(
                status == CouponFieldStatus.applied
                    ? Icons.check_circle_outline
                    : Icons.error_outline,
                size: 16,
                color: statusColor,
              ),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Text(
                  statusText,
                  style: tt.bodySmall?.copyWith(color: statusColor),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}
