import 'package:adawy_l10n/l10n_x.dart';
import 'package:flutter/material.dart';

import '../version_gate.dart';

/// TIPS-4 HARD surface: the NON-DISMISSIBLE "update required" modal bottom
/// sheet over the home entry  the ONLY way forward is [حدّث الآن] (the
/// store; the app backgrounds). Barrier taps and the system back are both
/// blocked (isDismissible:false + PopScope canPop:false): a hard verdict is
/// a gate, not a suggestion. Shown ONLY on a live hard verdict  a failed
/// fetch lands idle (fail-open even for hard: a backend problem can never
/// brick the app; disclosed in the report).
class VersionRequiredSheet extends StatelessWidget {
  const VersionRequiredSheet({super.key, required this.gate});

  /// Constructor injection seam (house B4b-4 pattern)  same as
  /// [VersionBanner].
  final VersionGate gate;

  /// The modal entry. Re-shown on every home mount while the verdict is
  /// hard (the home State's listener owns that; this helper only mounts
  /// the route).
  static Future<void> show(BuildContext context, {required VersionGate gate}) {
    return showModalBottomSheet<void>(
      context: context,
      isDismissible: false,
      enableDrag: false,
      builder: (_) => PopScope(
        canPop: false,
        child: VersionRequiredSheet(gate: gate),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    final scheme = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        24,
        24,
        24,
        24 + MediaQuery.of(context).padding.bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            str.updateRequiredTitle,
            style: tt.titleLarge?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          Text(
            str.updateRequiredBody,
            style: tt.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 24),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: scheme.primary,
              foregroundColor: scheme.onPrimary,
              minimumSize: const Size(0, 48),
            ),
            onPressed: gate.openStore,
            child: Text(str.updateNow),
          ),
        ],
      ),
    );
  }
}
