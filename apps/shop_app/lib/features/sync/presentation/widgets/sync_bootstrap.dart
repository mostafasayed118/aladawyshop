/// Lives in presentation/ (not services/): presentation-lifecycle orchestration that reads cubits from context (PM ruling 2026-10-03, option A; extraction option B deferred).
library;

import 'package:adawy_core/adawy_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:shop_app/features/catalog/presentation/cubit/catalog_cubit.dart';
import 'package:shop_app/features/sync/presentation/cubit/sync_cubit.dart';

/// Triggers 1+2 (sync-design.md §3): runs once per shell lifetime, right
/// after auth lands on `/home`  crash recovery, then push + products pull.
/// Fire-and-forget by design: failures land in [SyncState.lastError].
class SyncBootstrap extends StatefulWidget {
  final Widget child;

  /// UNFREEZE-1 additive hook: fires when trigger 1 ([SyncCubit.initialSync])
  /// completes, before the shelf reload. Null (production) is a no-op; a
  /// throw inside the hook is swallowed by the S-FIX-2 belt below, never a
  /// zone error. The fallback + belt are byte-identical.
  final void Function()? onInitialSynced;

  const SyncBootstrap({super.key, required this.child, this.onInitialSynced});

  @override
  State<SyncBootstrap> createState() => _SyncBootstrapState();
}

class _SyncBootstrapState extends State<SyncBootstrap> {
  bool _ran = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_ran) {
      _ran = true;
      final sync = context.read<SyncCubit>();
      // Trigger 1, then reload the shelf: the catalog loaded once from
      // seed at provider creation, so without this the app-open pull
      // would update rows the UI never re-reads. (Trigger 2 lives in
      // the cubit constructor  offline→online re-runs initialSync.)
      sync
          .initialSync()
          .then((_) {
            // UNFREEZE-1 hook: observes trigger-1 completion even when the
            // reload below throws (S-FIX-2 scenario); a hook throw joins the
            // same belt, so zone-safety is preserved either way.
            if (mounted) widget.onInitialSynced?.call();
            if (mounted) context.read<CatalogCubit>().load();
          })
          .catchError((Object e, StackTrace s) {
            // S-FIX-2: fire-and-forget must never become an unhandled zone
            // error  belt-and-braces behind lastError (initialSync handles
            // its known failure paths internally; this catches any escape,
            // including a throw in the reload callback itself).
            AdawyLog.error(
              'code=sync.bootstrap_initial_failed err=${e.runtimeType}',
              context: 'sync.bootstrap',
            );
          });
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
