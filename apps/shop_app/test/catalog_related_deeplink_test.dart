import 'package:adawy_core/adawy_core.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:shop_app/data/database/app_database.dart';
import 'package:shop_app/data/database/seed.dart';
import 'package:shop_app/data/repositories/repositories.dart';
import 'package:shop_app/features/catalog/presentation/cubit/catalog_cubit.dart';

/// FIX-WAVE C-7: the detail shelf's deep-link branch  [CatalogCubit.related]
/// falls back to `repo.all()` when the cubit never loaded (`_all` empty, the
/// cubit may never have loaded on a cold deep-link open) and serves the
/// INSTANT path from the loaded shelf otherwise. Both branches must return
/// the same-category siblings minus the current row, capped at 12.
/// Item 229 (لواصق): the seeded category holds 4 rows  3 siblings.
void main() {
  late AppDatabase db;
  late ProductRepository repo;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    await seedSupplies(db, CompanyConfig('supplies'));
    repo = ProductRepository(db: db, company: CompanyConfig('supplies'));
  });

  tearDown(() async {
    await db.close();
  });

  test('deep-link branch: _all empty falls back to repo.all()', () async {
    final cubit = CatalogCubit(repo: repo); // NO load(): _all stays empty
    expect(cubit.state.visible, isEmpty);

    final p = (await repo.byCode('229'))!;
    final siblings = await cubit.related(p);

    // The fallback HIT the repo  real siblings, not a silent empty shelf.
    expect(siblings, hasLength(3));
    expect(siblings.every((x) => x.category == p.category), isTrue);
    expect(siblings.any((x) => x.code == p.code), isFalse);
    await cubit.close();
  });

  test(
    'instant branch: loaded shelf serves the siblings, same result',
    () async {
      final cubit = CatalogCubit(repo: repo);
      await cubit.load();
      expect(cubit.state.visible, isNotEmpty);

      final p = (await repo.byCode('229'))!;
      final siblings = await cubit.related(p);

      expect(siblings, hasLength(3));
      expect(siblings.every((x) => x.category == p.category), isTrue);
      expect(siblings.any((x) => x.code == p.code), isFalse);
      // The cap for the horizontal row never exceeds 12.
      expect(siblings.length, lessThanOrEqualTo(12));
      await cubit.close();
    },
  );
}
