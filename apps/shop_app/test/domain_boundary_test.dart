import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// P5 boundary guard (2026-10-07): `domain/` is shop_app's PURE layer. Its
/// files must never import the data layer (`app_database.dart`, `package:drift`)
/// or the two data-flavored files P5 relocated OUT of domain/
/// (`shared/data/pricing.dart`, `features/quote/services/cart_line.dart`) —
/// re-importing those from domain/ would re-create the sideways dependency
/// the move removed. Source-scan test (house precedent: l10n): reads the
/// lib/ tree and asserts on import/export URI strings only  no app code is
/// loaded, so the guard cannot rot with the UI.
void main() {
  test('every file under a domain/ dir is free of data-layer imports', () {
    final violations = <String>[];
    const bannedFragments = <String>[
      // Drift database + generated row types (repository_contracts.dart:5-6
      // documents WHY row types still exist  the guard keeps them OUT of
      // domain/ until the deferred domain-type phase lands).
      'app_database.dart',
      'package:drift/',
      // P5-relocated files  their NEW paths must never be re-imported from
      // a domain/ file (that would restore the violation by proxy).
      'shared/data/pricing.dart',
      'shared/data/pricing_strategies.dart',
      'features/quote/services/cart_line.dart',
    ];
    for (final entity in Directory('lib').listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;
      final path = entity.path.replaceAll('\\', '/');
      if (!path.contains('/domain/')) continue;
      final source = entity.readAsStringSync();
      final directives = RegExp(
        r"^\s*(?:import|export)\s+'([^']+)'",
        multiLine: true,
      ).allMatches(source);
      for (final match in directives) {
        final uri = match.group(1)!;
        for (final banned in bannedFragments) {
          if (uri.contains(banned)) violations.add('$path -> $uri');
        }
      }
    }
    expect(
      violations,
      isEmpty,
      reason:
          'domain/ files must not import the data layer or the '
          'P5-relocated files:\n${violations.join('\n')}',
    );
  });
}
