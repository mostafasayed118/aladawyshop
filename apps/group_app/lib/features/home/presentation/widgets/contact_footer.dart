import 'package:adawy_l10n/l10n_x.dart';
import 'package:adawy_l10n/app_strings_group.dart';
import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';

import '../../../../../shared/content/group_content_models.dart';
import '../../../../../shared/utils/launch_external.dart';

/// Closing contact band — real CTAs straight from the bundled content:
/// call (tel:), WhatsApp (wa.me), email (mailto:). Wrap-based so the three
/// buttons reflow instead of overflowing on narrow phones / AHEM metrics.
class ContactFooter extends StatelessWidget {
  final GroupContact contact;

  const ContactFooter({super.key, required this.contact});

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    final tt = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final waNumber = contact.phone.replaceAll(RegExp(r'[^\d]'), '');
    return Container(
      color: scheme.primary,
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 28),
      child: AdawyContentWidth(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              str.groupContactSection,
              style: tt.headlineSmall?.copyWith(color: scheme.onPrimary),
            ),
            const SizedBox(height: 8),
            Text(
              str.groupContactSub,
              style: tt.bodyMedium?.copyWith(
                color: scheme.onPrimary.withValues(alpha: 0.85),
              ),
            ),
            const SizedBox(height: 16),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 10,
              runSpacing: 10,
              children: [
                FilledButton.icon(
                  onPressed: () => launchExternal('tel:${contact.phone}'),
                  style: FilledButton.styleFrom(
                    backgroundColor: scheme.onPrimary,
                    foregroundColor: scheme.primary,
                  ),
                  icon: const Icon(Icons.call_rounded),
                  label: Text(str.groupContactCall),
                ),
                FilledButton.tonalIcon(
                  onPressed: () => launchExternal('https://wa.me/$waNumber'),
                  style: FilledButton.styleFrom(
                    backgroundColor: scheme.onPrimary.withValues(alpha: 0.9),
                    foregroundColor: scheme.primary,
                  ),
                  icon: const Icon(Icons.chat_rounded),
                  label: Text(str.groupContactWhatsapp),
                ),
                OutlinedButton.icon(
                  onPressed: () => launchExternal('mailto:${contact.email}'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: scheme.onPrimary,
                  ),
                  icon: const Icon(Icons.alternate_email_rounded),
                  label: Text(str.groupContactEmail),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Text(
              contact.address.byLocale(
                Localizations.localeOf(context).languageCode,
              ),
              style: tt.bodySmall?.copyWith(
                color: scheme.onPrimary.withValues(alpha: 0.7),
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}
