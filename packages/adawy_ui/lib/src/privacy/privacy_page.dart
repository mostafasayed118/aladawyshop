import 'package:adawy_l10n/l10n_x.dart';
import 'package:flutter/material.dart';

import '../responsive/adawy_grid.dart';
import '../../widgets/adawy_scaffold.dart';
import '../../widgets/section_header.dart';

/// PRIVACY-1: the shared privacy-policy page (draft copy — see the l10n
/// `privacy*` getters, marked DRAFT pending owner/legal approval).
///
/// Stateless and self-contained: no cubit/di/network, copy via `context.str`
/// with the `{company}`/`{email}` template tokens interpolated from the
/// constructor params (company data is caller-owned, never hardcoded here).
/// Mirrors the About-page shape (SectionHeader + bodyMedium blocks on
/// AdawyContentWidth); theme via colorScheme only, RTL-neutral widgets.
class PrivacyPage extends StatelessWidget {
  final String companyName;
  final String contactEmail;
  final String? phone;

  const PrivacyPage({
    super.key,
    required this.companyName,
    required this.contactEmail,
    this.phone,
  });

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    return Scaffold(
      appBar: AdawyAppBar(title: str.privacyTitle),
      // Long-form page — capped at the wide breakpoint instead of stretching.
      body: AdawyContentWidth(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _Section(
                header: str.privacyIntroTitle,
                body: _t(str.privacyIntroBody),
              ),
              _Section(
                header: str.privacyDataCollectedTitle,
                body: _t(str.privacyDataCollectedBody),
              ),
              _Section(
                header: str.privacyPermissionsTitle,
                body: _t(str.privacyPermissionsBody),
              ),
              _Section(
                header: str.privacyUsageTitle,
                body: _t(str.privacyUsageBody),
              ),
              _Section(
                header: str.privacySharingTitle,
                body: _t(str.privacySharingBody),
              ),
              _Section(
                header: str.privacyRetentionTitle,
                body: _t(str.privacyRetentionBody),
              ),
              _Section(
                header: str.privacyRightsTitle,
                body: _t(str.privacyRightsBody),
              ),
              _Section(
                header: str.privacyContactTitle,
                body: _t(str.privacyContactBody),
              ),
              if (phone != null)
                Text(
                  phone!,
                  style: Theme.of(context).textTheme.bodyMedium,
                  textDirection: TextDirection.ltr,
                ),
              Text(
                _t(str.privacyUpdatesNote),
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// `{company}`/`{email}` template tokens — the string copy owns phrasing,
  /// this widget owns the caller-provided values.
  String _t(String template) =>
      template
          .replaceAll('{company}', companyName)
          .replaceAll('{email}', contactEmail);
}

class _Section extends StatelessWidget {
  final String header;
  final String body;
  const _Section({required this.header, required this.body});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(title: header),
        const SizedBox(height: 8),
        Text(body, style: Theme.of(context).textTheme.bodyMedium),
        const SizedBox(height: 24),
      ],
    );
  }
}
