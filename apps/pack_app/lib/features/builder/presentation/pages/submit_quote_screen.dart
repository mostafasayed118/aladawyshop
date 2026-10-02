import 'package:adawy_l10n/l10n_x.dart';
import 'package:flutter/material.dart';

import '../../../../shared/widgets/submit_success_view.dart';

/// Shown inside the builder tab after a successful submit (view swap, not a
/// route — a pushed route would survive tab switches and go stale). Body is
/// the shared `SubmitSuccessView` (W4 S-3) with this flow's icon + strings.
class SubmitQuoteScreen extends StatelessWidget {
  final String reference;
  final VoidCallback onNewQuote;
  final VoidCallback onHome;

  const SubmitQuoteScreen({
    super.key,
    required this.reference,
    required this.onNewQuote,
    required this.onHome,
  });

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    return SubmitSuccessView(
      icon: Icons.check_circle_rounded,
      title: str.packSuccessTitle,
      body: str.packSuccessBody,
      refLabel: str.packSuccessRef,
      reference: reference,
      primaryLabel: str.packSuccessNewQuote,
      onPrimary: onNewQuote,
      secondaryLabel: str.packSuccessHome,
      onSecondary: onHome,
    );
  }
}
