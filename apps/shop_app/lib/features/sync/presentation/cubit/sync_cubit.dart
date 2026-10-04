import 'dart:async';

import 'package:adawy_core/adawy_core.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:shop_app/features/sync/services/connectivity.dart';

class SyncState extends Equatable {
  final bool online;
  final int pending;
  final int failed;
  final bool syncing;
  final DateTime? lastSuccess;
  final String? lastError;

  const SyncState({
    this.online = true,
    this.pending = 0,
    this.failed = 0,
    this.syncing = false,
    this.lastSuccess,
    this.lastError,
  });

  // CQ-06: lastError survives unrelated copies (a pending-count tick used
  // to wipe it). Pass clearError:true only on a confirmed success.
  SyncState copyWith({
    bool? online,
    int? pending,
    int? failed,
    bool? syncing,
    DateTime? lastSuccess,
    String? error,
    bool clearError = false,
  }) => SyncState(
    online: online ?? this.online,
    pending: pending ?? this.pending,
    failed: failed ?? this.failed,
    syncing: syncing ?? this.syncing,
    lastSuccess: lastSuccess ?? this.lastSuccess,
    lastError: clearError ? null : (error ?? lastError),
  );

  @override
  List<Object?> get props => [
    online,
    pending,
    failed,
    syncing,
    lastSuccess,
    lastError,
  ];
}

/// Owns the four foreground triggers (sync-design.md §3) + the §8 UI state.
/// No timers except the post-write debounce; no background work — every run
/// is one engine call that returns.
class SyncCubit extends Cubit<SyncState> {
  final SyncEngine push;
  final PullEngine pull;
  final OutboxService outbox;
  // SYNC-LIVE-HARDEN: the seam, not the concrete source — release injects
  // PlusConnectivitySource, debug/tests inject ManualConnectivity.
  final SyncConnectivity connectivity;
  final PullApplier productsApply;

  /// Second pull pair (TASK QUOTES-PULL): the `quotes` scope over PostgREST.
  /// Server quote rows land in the local quotes/quote_items tables the
  /// history + receipt pages already read.
  final PullEngine quotesPull;
  final PullApplier quotesApply;
  final Duration writeDebounce;

  StreamSubscription<int>? _pendingSub;
  StreamSubscription<int>? _failedSub;
  StreamSubscription<bool>? _onlineSub;
  Timer? _debounce;

  SyncCubit({
    required this.push,
    required this.pull,
    required this.quotesPull,
    required this.quotesApply,
    required this.outbox,
    required this.connectivity,
    required this.productsApply,
    this.writeDebounce = const Duration(seconds: 2),
  }) : super(SyncState(online: connectivity.isOnline)) {
    _pendingSub = outbox.watchPendingCount().listen((n) {
      if (!isClosed) emit(state.copyWith(pending: n));
    });
    // TASK 33-S3: failed rows live outside the pending counter (pending-only
    // by design) — without their own stream a stranded quote reads all-clear.
    _failedSub = outbox.watchFailedCount().listen((n) {
      if (!isClosed) emit(state.copyWith(failed: n));
    });
    _onlineSub = connectivity.stream.listen((online) {
      if (isClosed) return;
      final reconnected = !state.online && online;
      emit(state.copyWith(online: online));
      // Trigger 2 (§3): offline→online re-runs the app-open sequence
      // (recover + push + products pull). This subscription IS the
      // trigger — no separate watch call needed. Guarded against
      // doubling a pull already in flight.
      if (reconnected && !state.syncing) initialSync();
    });
  }

  /// Trigger 1 (after auth): crash recovery once, then push + products pull
  /// + quotes pull (TASK QUOTES-PULL).
  /// Failures land in [SyncState.lastError] — the UI never crashes on sync.
  Future<void> initialSync() async {
    try {
      await push.recover();
    } catch (e) {
      if (!isClosed) emit(state.copyWith(error: appErrorMessage(e)));
    }
    await syncNow();
    try {
      await pull.pullScope(scope: 'products', apply: productsApply);
      await quotesPull.pullScope(scope: 'quotes', apply: quotesApply);
      await refreshCount();
    } catch (e) {
      if (!isClosed) emit(state.copyWith(error: appErrorMessage(e)));
    }
  }

  /// Manual "sync now" (§8 button). Skipped silently when offline/busy.
  Future<void> syncNow() async {
    if (state.syncing || !state.online) return;
    emit(state.copyWith(syncing: true));
    try {
      await push.runPush();
      if (!isClosed) {
        emit(
          state.copyWith(
            syncing: false,
            lastSuccess: DateTime.now(),
            clearError: true,
          ),
        );
      }
    } catch (e) {
      if (!isClosed) {
        emit(state.copyWith(syncing: false, error: appErrorMessage(e)));
      }
    }
    await refreshCount();
  }

  /// Trigger 3 (pull-to-refresh): products + quotes pulls, then [onPulled]
  /// reloads UI.
  Future<void> pullCatalog({required Future<void> Function() onPulled}) async {
    if (state.syncing || !state.online) {
      await onPulled();
      return;
    }
    emit(state.copyWith(syncing: true));
    try {
      await pull.pullScope(scope: 'products', apply: productsApply);
      await quotesPull.pullScope(scope: 'quotes', apply: quotesApply);
      if (!isClosed) {
        emit(
          state.copyWith(
            syncing: false,
            lastSuccess: DateTime.now(),
            clearError: true,
          ),
        );
      }
    } catch (e) {
      if (!isClosed) {
        emit(state.copyWith(syncing: false, error: appErrorMessage(e)));
      }
    }
    await onPulled();
    await refreshCount();
  }

  /// Trigger 4 (after a local write): debounced push, 2s by default.
  void syncAfterWrite() {
    _debounce?.cancel();
    _debounce = Timer(writeDebounce, () => syncNow());
  }

  /// TASK 33-S3 (§7): the only exit from terminal `failed` — reset every
  /// failed row to `pending` (retry_count zeroed, idempotency key unchanged),
  /// then one push attempt. Offline-safe: rows wait as `pending` for the
  /// reconnect trigger, so the button works with the switch off too.
  Future<void> retryFailed() async {
    final ids = await outbox.failedIds();
    for (final id in ids) {
      await outbox.manualRetry(id);
    }
    if (ids.isNotEmpty) await syncNow();
  }

  Future<void> refreshCount() async {
    try {
      final n = await outbox.pendingCount();
      if (!isClosed) emit(state.copyWith(pending: n));
    } catch (e) {
      if (!isClosed) emit(state.copyWith(error: appErrorMessage(e)));
    }
  }

  @override
  Future<void> close() {
    _debounce?.cancel();
    _pendingSub?.cancel();
    _failedSub?.cancel();
    _onlineSub?.cancel();
    return super.close();
  }
}
