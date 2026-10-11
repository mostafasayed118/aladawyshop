import 'package:adawy_l10n/l10n_x.dart';
import 'package:flutter/material.dart';

import '../version_gate.dart';

/// TIPS-4 SOFT surface: the "update available" banner at the top of the
/// home content  dismissible for THIS session ([VersionGate.dismissSoft];
/// the next app start re-checks). Mirrors the sync_banner idiom: a slim
/// Row over an ambient `colorScheme` container (scheme only  no hardcoded
/// Colors), every string via `context.str`. Hidden in every state but
/// soft  a zero-height shrink when idle/hard (hard gets the sheet).
class VersionBanner extends StatelessWidget {
  const VersionBanner({super.key, required this.gate});

  /// Constructor injection seam (house B4b-4 pattern): tests pass a real
  /// [VersionGate] over faked seams; production passes none and the home
  /// page resolves the app-singleton.
  final VersionGate gate;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<VersionGateState>(
      valueListenable: gate.state,
      builder: (context, s, _) {
        if (s != VersionGateState.soft) return const SizedBox.shrink();
        final str = context.str;
        final scheme = Theme.of(context).colorScheme;
        final tt = Theme.of(context).textTheme;
        return Container(
          width: double.infinity,
          color: scheme.secondaryContainer,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  str.updateAvailableBanner,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: tt.labelMedium?.copyWith(
                    color: scheme.onSecondaryContainer,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              TextButton(
                style: TextButton.styleFrom(
                  foregroundColor: scheme.onSecondaryContainer,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  // R-FIX-13: 48dp touch target (Material guideline; the
                  // hard sheet's button is already 48).
                  minimumSize: const Size(0, 48),
                ),
                onPressed: gate.openStore,
                child: Text(str.updateNow),
              ),
              TextButton(
                style: TextButton.styleFrom(
                  foregroundColor: scheme.onSurfaceVariant,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  minimumSize: const Size(0, 48),
                ),
                onPressed: gate.dismissSoft,
                child: Text(str.updateLater),
              ),
            ],
          ),
        );
      },
    );
  }
}
