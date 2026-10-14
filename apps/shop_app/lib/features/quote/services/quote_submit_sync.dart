import 'package:shop_app/features/sync/presentation/cubit/sync_cubit.dart';

/// UNFREEZE-1 (A-quote-sync) shared trigger-4 seam.
///
/// Both submit paths (quote_page `_send`, checkout `_placeOrder`) run this
/// exact choreography after a successful local write (sync-design.md §3
/// trigger 4; TASK 33-S2 queued-honesty): fire the debounced push, then
/// report whether the UI must promise "queued" instead of "sent".
///
/// Takes the RESOLVED cubit — callers apply the null-default seam
/// (`widget.syncCubit ?? context.read<SyncCubit>()`, the shelfLoader house
/// precedent) so tests can bypass the provider tree with a double. Null
/// keeps the ambient read: the legacy path is byte-identical.
bool triggerPostWriteSync({
  required SyncCubit sync,
  required bool drainedBefore,
}) {
  sync.syncAfterWrite();
  return !sync.state.online || !drainedBefore;
}
