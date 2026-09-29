import 'package:adawy_core/src/sync/spike_db.dart';
import 'package:flutter_test/flutter_test.dart';

/// TEMPORARY spike (Task 3) — proves Drift codegen + sqlite load work on
/// Windows via NativeDatabase.memory(). Deleted with spike_db.dart in 3b.
void main() {
  test('spike: insert + select + watch on NativeDatabase.memory', () async {
    final db = openSpikeDb();
    addTearDown(db.close);

    await db.into(db.spikeItems).insert(SpikeItemsCompanion.insert(name: 'a'));

    final rows = await db.select(db.spikeItems).get();
    expect(rows.map((r) => r.name), ['a']);
    expect(rows.single.createdAt, isA<DateTime>());

    final lengths = db.select(db.spikeItems).watch().map((r) => r.length);
    final expectation = expectLater(lengths, emitsInOrder([1, 2]));
    await db.into(db.spikeItems).insert(SpikeItemsCompanion.insert(name: 'b'));
    await expectation;
  });
}
