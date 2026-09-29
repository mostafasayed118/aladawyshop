import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:shop_app/features/sync/presentation/cubit/sync_cubit.dart';

/// Trigger 1 (sync-design.md §3): runs once per shell lifetime, right after
/// auth lands on `/home` — crash recovery, then push + products pull.
/// Fire-and-forget by design: failures land in [SyncState.lastError].
class SyncBootstrap extends StatefulWidget {
  final Widget child;
  const SyncBootstrap({super.key, required this.child});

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
      context.read<SyncCubit>().initialSync();
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
