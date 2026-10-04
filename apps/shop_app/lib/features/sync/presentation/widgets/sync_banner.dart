import 'package:adawy_l10n/l10n_x.dart';
import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:shop_app/injection.dart';
import 'package:shop_app/features/sync/services/connectivity.dart';
import 'package:shop_app/features/sync/presentation/cubit/sync_cubit.dart';

/// Sync status banner (sync-design.md §8): online/offline dot + pending
/// counter + "sync now" + last successful sync. The trailing switch flips
/// the DEBUG/TEST [ManualConnectivity] source behind the SyncConnectivity
/// seam (release runs [PlusConnectivitySource] — connectivity_plus) —
/// TASK 34-S14: debug builds only (see the kDebugMode gate below).
class SyncBanner extends StatelessWidget {
  const SyncBanner({super.key});

  static String clock(DateTime t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    final scheme = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    return BlocBuilder<SyncCubit, SyncState>(
      builder: (context, s) {
        final cubit = context.read<SyncCubit>();
        final dot = s.online ? scheme.primary : scheme.error;
        return GlassCard(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            children: [
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      s.online ? str.online : str.offline,
                      style: tt.labelLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      s.pending == 0 && s.lastSuccess != null
                          ? str.lastSync(clock(s.lastSuccess!))
                          : str.pendingSync(s.pending),
                      style: tt.labelSmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    // CQ-06: the preserved lastError surfaces here, localized
                    // via str — never the raw exception text.
                    if (s.lastError != null)
                      Text(
                        str.syncFailed,
                        style: tt.labelSmall?.copyWith(color: scheme.error),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    // TASK 33-S3: terminally failed rows are invisible in the
                    // pending counter (pending-only by design) and lastError
                    // is cleared by any later successful sync — so the failed
                    // count renders on its own line, driven by failedCount.
                    if (s.failed > 0)
                      Text(
                        str.failedSync(s.failed),
                        style: tt.labelSmall?.copyWith(color: scheme.error),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                  ],
                ),
              ),
              if (s.syncing)
                const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              else if (s.failed > 0)
                // Retry replaces sync-now while failed rows exist — it ends
                // in the same push (syncNow), so nothing is lost.
                Flexible(
                  child: TextButton.icon(
                    onPressed: cubit.retryFailed,
                    icon: const Icon(Icons.replay_rounded, size: 18),
                    label: Text(str.retry),
                  ),
                )
              else
                Flexible(
                  child: TextButton.icon(
                    onPressed: s.online ? cubit.syncNow : null,
                    icon: const Icon(Icons.sync_rounded, size: 18),
                    label: Text(str.syncNow),
                  ),
                ),
              // TASK 34-S14: the manual connectivity switch is a diagnostic
              // tool for the DEMO-ONLY [ManualConnectivity] stand-in, not
              // customer UI — release builds hide it entirely (kDebugMode is
              // a compile-time constant, so the branch tree-shakes away).
              // Tests are unaffected: the flutter test VM runs in debug mode.
              if (kDebugMode)
                Switch(
                  value: s.online,
                  onChanged: (v) => sl<ManualConnectivity>().setOnline(v),
                ),
            ],
          ),
        );
      },
    );
  }
}
