import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// ARCH-1 A ratchet guard (2026-10-16; design cite: ARCH-1 Option A,
/// report outputs/arch-1-design-2026-10-16.md). 13 presentation files still
/// import the data layer (`app_database.dart`; no presentation file reaches
/// `package:drift/` directly). That set is the owner-ratified, FROZEN
/// deferral (repository_contracts.dart:5-6, cart_cubit.dart:18), not an open
/// door:
///  - growth (a 14th offender) fails CI by design;
///  - shrinking is ALSO red until the allowlist is trimmed in the same commit
///    that fixes a file, so the list only ever moves deliberately.
/// Source-scan test (house precedent: domain_boundary_test.dart): reads the
/// lib/ tree and asserts on import/export URI strings only  no app code is
/// loaded, so the guard cannot rot with the UI.
void main() {
  test(
    'presentation/ data-layer importers equal the frozen 13-path allowlist',
    () {
      const allowlist = <String>[
        'lib/features/catalog/presentation/widgets/product_card.dart',
        'lib/features/catalog/presentation/pages/catalog_page.dart',
        'lib/features/catalog/presentation/cubit/catalog_state.dart',
        'lib/features/catalog/presentation/pages/product_detail_page.dart',
        'lib/features/catalog/presentation/cubit/catalog_cubit.dart',
        'lib/features/catalog/presentation/pages/home_page.dart',
        'lib/features/notifications/presentation/pages/notifications_page.dart',
        'lib/features/notifications/presentation/cubit/notifications_state.dart',
        'lib/features/notifications/presentation/cubit/notifications_cubit.dart',
        'lib/features/quote/presentation/widgets/quote_receipt_models.dart',
        'lib/features/quote/presentation/cubit/cart_cubit.dart',
        'lib/features/quote/presentation/pages/quote_receipt_page.dart',
        'lib/features/quote/presentation/pages/quotes_history_page.dart',
      ];
      final offenders = <String>{};
      const bannedFragments = <String>['app_database.dart', 'package:drift/'];
      for (final entity in Directory('lib').listSync(recursive: true)) {
        if (entity is! File || !entity.path.endsWith('.dart')) continue;
        final path = entity.path.replaceAll('\\', '/');
        if (!path.contains('/presentation/')) continue;
        final source = entity.readAsStringSync();
        final directives = RegExp(
          r"^\s*(?:import|export)\s+'([^']+)'",
          multiLine: true,
        ).allMatches(source);
        for (final match in directives) {
          final uri = match.group(1)!;
          for (final banned in bannedFragments) {
            if (uri.contains(banned)) offenders.add(path);
          }
        }
      }
      final sorted = offenders.toList()..sort();
      final sortedAllowlist = allowlist.toList()..sort();
      expect(
        sorted,
        equals(sortedAllowlist),
        reason:
            'presentation/ data-layer importers moved off the frozen allowlist '
            '(growth = red by design; shrink = trim the allowlist in the same '
            'commit that fixes the file). Current offenders:\n'
            '${sorted.join('\n')}',
      );
    },
  );
}
