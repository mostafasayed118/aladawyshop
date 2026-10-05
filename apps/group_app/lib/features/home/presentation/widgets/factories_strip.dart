import 'package:adawy_l10n/l10n_x.dart';
import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';

import '../../../../../shared/content/group_content_models.dart';
import '../../../../../shared/utils/launch_external.dart';

/// Plants + headquarters strip — one row per [GroupLocation] with a map CTA
/// (Google Maps at the location's pinned coordinates, via url_launcher).
class FactoriesStrip extends StatelessWidget {
  final List<GroupLocation> locations;

  const FactoriesStrip({super.key, required this.locations});

  @override
  Widget build(BuildContext context) {
    final locale = Localizations.localeOf(context).languageCode;
    final tt = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, loc) in locations.indexed) ...[
          if (i > 0) const SizedBox(height: 10),
          GlassCard(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            // UXD2 (GR-2): the unflexed icon (44px) + gaps + map TextButton
            // overflow the card Row at high text scale (audit probe: 55px
            // overflow @375 @2.0). High scale only: the map action drops to
            // its own line under the info. Scale 1.0 renders the original
            // single Row — pixel-identical.
            child: MediaQuery.textScalerOf(context).scale(1.0) > 1.4
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          _iconBadge(scheme, loc),
                          const SizedBox(width: 12),
                          _infoColumn(context, locale, tt, scheme, loc),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Align(
                        alignment: AlignmentDirectional.centerEnd,
                        child: _mapsButton(context, tt, scheme, loc),
                      ),
                    ],
                  )
                : Row(
                    children: [
                      _iconBadge(scheme, loc),
                      const SizedBox(width: 12),
                      _infoColumn(context, locale, tt, scheme, loc),
                      const SizedBox(width: 8),
                      _mapsButton(context, tt, scheme, loc),
                    ],
                  ),
          ),
        ],
      ],
    );
  }

  // UXD2 (GR-2): shared row members — the same widgets both layouts
  // compose; only the arrangement differs (mechanism-only refactor).

  Widget _iconBadge(ColorScheme scheme, GroupLocation loc) => Container(
    width: 44,
    height: 44,
    decoration: BoxDecoration(
      color: scheme.secondary.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(22),
    ),
    child: Icon(
      loc.kind == 'hq' ? Icons.business_rounded : Icons.factory_rounded,
      color: scheme.secondary,
    ),
  );

  Widget _infoColumn(
    BuildContext context,
    String locale,
    TextTheme tt,
    ColorScheme scheme,
    GroupLocation loc,
  ) => Expanded(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          loc.name.byLocale(locale),
          style: tt.titleSmall,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        const SizedBox(height: 2),
        Text(
          '${loc.kind == 'hq' ? context.str.groupLocationHq : context.str.groupLocationPlant} · ${loc.address.byLocale(locale)}',
          style: tt.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
      ],
    ),
  );

  Widget _mapsButton(
    BuildContext context,
    TextTheme tt,
    ColorScheme scheme,
    GroupLocation loc,
  ) => TextButton(
    onPressed: () =>
        launchExternal('https://maps.google.com/?q=${loc.lat},${loc.lng}'),
    style: TextButton.styleFrom(
      foregroundColor: scheme.secondary,
      textStyle: tt.labelMedium,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      minimumSize: Size.zero,
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
    ),
    child: Text(context.str.groupOpenMaps),
  );
}
