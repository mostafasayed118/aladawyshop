import 'package:drift/drift.dart';
import 'package:drift/native.dart';

part 'spike_db.g.dart';

/// TEMPORARY spike (Task 3) — proves Drift codegen + sqlite load work on
/// Windows. Deleted in full in the next task (3b) when the real
/// `sync_outbox` / `sync_meta` schema lands. Do NOT build on this file.
class SpikeItems extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
}

@DriftDatabase(tables: [SpikeItems])
class SpikeDb extends _$SpikeDb {
  SpikeDb(super.executor);

  @override
  int get schemaVersion => 1;
}

/// In-memory instance used by the spike test (and only the spike test).
SpikeDb openSpikeDb() => SpikeDb(NativeDatabase.memory());
