import 'package:adawy_l10n/l10n_x.dart';
import 'package:flutter/material.dart';

import '../../../../shared/widgets/submit_success_view.dart';

/// Shown inside the contact tab after a successful submit (view swap, not a
/// route — a pushed route would survive tab switches and go stale). Body is
/// the shared `SubmitSuccessView` (W4 S-3) with this flow's icon + strings.
class ContactSuccessView extends StatelessWidget {
  final String reference;
  final VoidCallback onNewMessage;
  final VoidCallback onHome;

  const ContactSuccessView({
    super.key,
    required this.reference,
    required this.onNewMessage,
    required this.onHome,
  });

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    return SubmitSuccessView(
      icon: Icons.mark_email_read_rounded,
      title: str.packContactSuccessTitle,
      body: str.packContactSuccessBody,
      refLabel: str.packContactSuccessRef,
      reference: reference,
      primaryLabel: str.packContactSuccessNew,
      onPrimary: onNewMessage,
      secondaryLabel: str.packContactSuccessHome,
      onSecondary: onHome,
    );
  }
}
