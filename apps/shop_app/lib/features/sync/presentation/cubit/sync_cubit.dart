import 'dart:async';

import 'package:adawy_core/adawy_core.dart';
import 'package:drift/drift.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:shop_app/data/database/app_database.dart';
import 'package:shop_app/features/sync/services/connectivity.dart';

class SyncState extends Equatable {
  final bool online;
  final int pending;
  final bool syncing;
  final DateTime? lastSuccess;
  final String? lastError;

  const SyncState({
    this.online = true,
    this.pending = 0,
    this.syncing = false,
    this.lastSuccess,
    this.lastError,
  });

  SyncState copy({bool? online, int? pending, bool? syncing, DateTime? lastSuccess, String? error}) =>
      SyncState(
        online: online ?? this.online,
        pending: pending ?? this.pending,
        syncing: syncing ?? this.syncing,
        lastSuccess: lastSuccess ?? this.lastSuccess,
        lastError: error,
      );

  @override
  List<Object?> get props => [online, pending, syncing, lastSuccess, lastError];
}

/// Owns the four foreground triggers (sync-design.md §3) + the §8 UI state.
/// No timers except the post-write debounce; no background work — every run
/// is one engine call that returns.
class SyncCubit extends Cubit<SyncState> {
  final SyncEngine push;
  final PullEngine pull;
  final OutboxService outbox;
  final ManualConnectivity connectivity;
  final PullApplier productsApply;
  final Duration writeDebounce;

  StreamSubscription? _pendingSub;
  StreamSubscription? _onlineSub;
  Timer? _debounce;

  SyncCubit({
    required this.push,
    required this.pull,
    required this.outbox,
    required this.connectivity,
    required this.productsApply,
    this.writeDebounce = const Duration(seconds: 2),
  }) : super(SyncState(online: connectivity.isOnline)) {
    _pendingSub = outbox.watchPendingCount().listen((n) {
      if (!isClosed) emit(state.copy(pending: n));
    });
    _onlineSub = connectivity.stream.listen((online) {
      if (!isClosed) emit(state.copy(online: online));
    });
  }

  /// Trigger 1 (after auth): crash recovery once, then push + products pull.
  /// Failures land in [SyncState.lastError] — the UI never crashes on sync.
  Future<void> initialSync() async {
    try {
      await push.recover();
    } catch (e) {
      if (!isClosed) emit(state.copy(error: '$e'));
    }
    await syncNow();
    try {
      await pull.pullScope(scope: 'products', apply: productsApply);
      await refreshCount();
    } catch (e) {
      if (!isClosed) emit(state.copy(error: '$e'));
    }
  }

  /// Manual "sync now" (§8 button). Skipped silently when offline/busy.
  Future<void> syncNow() async {
    if (state.syncing || !state.online) return;
    emit(state.copy(syncing: true));
    try {
      await push.runPush();
      if (!isClosed) emit(state.copy(syncing: false, lastSuccess: DateTime.now()));
    } catch (e) {
      if (!isClosed) emit(state.copy(syncing: false, error: '$e'));
    }
    await refreshCount();
  }

  /// Trigger 3 (pull-to-refresh): products pull, then [onPulled] reloads UI.
  Future<void> pullCatalog({required Future<void> Function() onPulled}) async {
    if (state.syncing || !state.online) {
      await onPulled();
      return;
    }
    emit(state.copy(syncing: true));
    try {
      await pull.pullScope(scope: 'products', apply: productsApply);
      if (!isClosed) emit(state.copy(syncing: false, lastSuccess: DateTime.now()));
    } catch (e) {
      if (!isClosed) emit(state.copy(syncing: false, error: '$e'));
    }
    await onPulled();
    await refreshCount();
  }

  /// Trigger 4 (after a local write): debounced push, 2s by default.
  void syncAfterWrite() {
    _debounce?.cancel();
    _debounce = Timer(writeDebounce, () => syncNow());
  }

  Future<void> refreshCount() async {
    try {
      final n = await outbox.pendingCount();
      if (!isClosed) emit(state.copy(pending: n));
    } catch (e) {
      if (!isClosed) emit(state.copy(error: '$e'));
    }
  }

  @override
  Future<void> close() {
    _debounce?.cancel();
    _pendingSub?.cancel();
    _onlineSub?.cancel();
    return super.close();
  }
}

/// Master merge for the `products` pull scope (§5: server always wins).
///
/// Matches by `server_id`, falling back to the store `code` for rows seeded
/// locally before their first ack. Applies only when the incoming
/// `server_updated_at` is newer; a `deleted_at` record soft-deletes the row.
/// Runs inside the pull engine's transaction — plain statements, no tx here.
Future<void> applyProductRecords(
  AppDatabase db,
  CompanyConfig company,
  List<Map<String, dynamic>> records,
) async {
  for (final r in records) {
    final serverId = r['server_id'] as String?;
    final code = r['code'] as String?;
    if (serverId == null && code == null) continue;
    final incomingTs = (r['server_updated_at'] as num?)?.toInt();

    final existing = await (db.select(db.products)
          ..where((t) =>
              t.companyId.equals(company.companyId) &
              (serverId != null
                  ? t.serverId.equals(serverId)
                  : t.code.equals(code!))))
        .getSingleOrNull();

    if (r['deleted_at'] != null) {
      if (existing != null) {
        await (db.update(db.products)..where((t) => t.id.equals(existing.id))).write(
          ProductsCompanion(
            deletedAt: Value((r['deleted_at'] as num).toInt()),
            serverUpdatedAt: Value(incomingTs),
          ),
        );
      }
      continue;
    }
    if (existing != null) {
      final currentTs = existing.serverUpdatedAt;
      if (incomingTs == null || (currentTs != null && incomingTs <= currentTs)) continue;
      await (db.update(db.products)..where((t) => t.id.equals(existing.id))).write(
        ProductsCompanion(
          nameAr: Value((r['name_ar'] ?? existing.nameAr) as String),
          nameEn: Value((r['name_en'] ?? existing.nameEn) as String),
          category: Value((r['category'] ?? existing.category) as String),
          retailPrice: Value(((r['retail_price'] ?? existing.retailPrice) as num).toDouble()),
          wholesalePrice: Value(
              r['wholesale_price'] == null ? null : (r['wholesale_price'] as num).toDouble()),
          unit: Value((r['unit'] ?? existing.unit) as String),
          serverId: Value(serverId ?? existing.serverId),
          serverUpdatedAt: Value(incomingTs),
        ),
      );
    }
    // Unknown server rows for a known code are ignored (T7: no scraping —
    // the catalog is tenant-curated; the server never invents store codes).
  }
}
