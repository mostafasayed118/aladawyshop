import 'dart:async';

import 'package:adawy_core/adawy_core.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:shop_app/features/sync/services/connectivity.dart';

import 'sync_state.dart';

export 'sync_state.dart';

/// Owns the four foreground triggers (sync-design.md §3) + the §8 UI state.
/// No timers except the post-write debounce; no background work  every run
/// is one engine call that returns.
class SyncCubit extends Cubit<SyncState> {
  final SyncEngine push;
  final PullEngine pull;
  final OutboxService outbox;
  // SYNC-LIVE-HARDEN: the seam, not the concrete source  release injects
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

  /// S-FIX-1: single-flight gate for the WHOLE initialSync sequence.
  /// syncNow resets `syncing` to false BEFORE the pull phase runs, so
  /// `!state.syncing` alone never protected the pull half  a reconnect
  /// landing mid-sequence doubled the pulls. This flag is checked+set at
  /// entry and cleared in `finally`, covering recover + push + both pulls.
  bool _initialSyncing = false;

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
    // by design)  without their own stream a stranded quote reads all-clear.
    _failedSub = outbox.watchFailedCount().listen((n) {
      if (!isClosed) emit(state.copyWith(failed: n));
    });
    _onlineSub = connectivity.stream.listen((online) {
      if (isClosed) return;
      final reconnected = !state.online && online;
      emit(state.copyWith(online: online));
      // Trigger 2 (§3): offline→online re-runs the app-open sequence
      // (recover + push + both pulls). This subscription IS the
      // trigger  no separate watch call needed. Re-entry is guarded by
      // the cubit-level [_initialSyncing] single-flight gate (S-FIX-1):
      // `!state.syncing` alone does NOT protect the pull half (syncNow
      // clears `syncing` before the pulls run), so the gate covers the
      // whole sequence instead.
      if (reconnected && !state.syncing) initialSync();
    });
  }

  /// Trigger 1 (after auth): crash recovery once, then push + products pull
  /// + quotes pull (TASK QUOTES-PULL).
  /// Failures land in [SyncState.lastError]  the UI never crashes on sync.
  /// S-FIX-1: single-flight  a reconnect racing an in-flight sequence (or a
  /// double bootstrap) is a no-op until the WHOLE sequence has ended.
  /// S-FIX-12: per-scope isolation  a failed products pull must not veto
  /// the quotes pull; the FIRST failure surfaces.
  Future<void> initialSync() async {
    if (_initialSyncing) return;
    _initialSyncing = true;
    try {
      try {
        await push.recover();
      } catch (e) {
        if (!isClosed) emit(state.copyWith(error: appErrorMessage(e)));
      }
      // S-FIX-13: the ONE trigger-1 count call  a baseline after recover,
      // before the drift stream's first tick; watchPendingCount maintains
      // the count from here on (S-FIX-11 keeps this call honest).
      await refreshCount();
      await syncNow();
      Object? firstError;
      try {
        await pull.pullScope(scope: 'products', apply: productsApply);
      } catch (e) {
        firstError ??= e;
      }
      try {
        await quotesPull.pullScope(scope: 'quotes', apply: quotesApply);
      } catch (e) {
        firstError ??= e;
      }
      if (firstError != null && !isClosed) {
        emit(state.copyWith(error: appErrorMessage(firstError)));
      }
    } finally {
      _initialSyncing = false;
    }
  }

  /// Manual "sync now" (§8 button). Skipped silently when offline/busy.
  Future<void> syncNow() async {
    if (state.syncing || !state.online) return;
    // S-FIX-2: close can race the entry checks (e.g. a trigger arriving
    // while dispose runs)  the file's other emits are isClosed-guarded;
    // this one was not, and emit-after-close throws.
    if (isClosed) return;
    emit(state.copyWith(syncing: true));
    try {
      await push.runPush();
      // S-FIX-3: drain the long-offline tail. runPush is ONE batch per
      // trigger (§3): a backlogged outbox (offline queue > batchSize, or
      // writes racing the push) left pending rows waiting for the next
      // trigger, which may never come while the connection holds. After a
      // SUCCESSFUL push, loop the engine call bounded. An empty batch
      // (nothing eligible  e.g. retryable rows cooling in backoff) ends
      // the drain; anything still pending after the cap stays pending 
      // the next trigger continues it (no infinite loop, engine untouched).
      for (var extra = 0; extra < 25; extra++) {
        if (await outbox.pendingCount() == 0) break;
        final report = await push.runPush();
        if (report.attempted == 0) break;
      }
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
  }

  /// Trigger 4 (after a local write): debounced push, 2s by default.
  void syncAfterWrite() {
    _debounce?.cancel();
    _debounce = Timer(writeDebounce, () => syncNow());
  }

  /// TASK 33-S3 (§7): the only exit from terminal `failed`  reset every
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

  /// Reads the pending count once. S-FIX-11: a COUNT-query hiccup must NOT
  /// re-mark a successful sync as failed (this can run right after the
  /// success emit cleared lastError)  log-only on failure; the
  /// watchPendingCount drift stream keeps the count fresh regardless.
  Future<void> refreshCount() async {
    try {
      final n = await outbox.pendingCount();
      if (!isClosed) emit(state.copyWith(pending: n));
    } catch (e) {
      AdawyLog.warning(
        'code=sync.pending_count_failed err=${e.runtimeType}',
        context: 'sync.cubit',
      );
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
