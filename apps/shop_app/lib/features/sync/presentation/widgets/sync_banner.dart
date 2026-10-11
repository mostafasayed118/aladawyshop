import 'dart:async';

import 'package:adawy_l10n/l10n_x.dart';
import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:shop_app/injection.dart';
import 'package:shop_app/features/sync/services/connectivity.dart';
import 'package:shop_app/features/sync/presentation/cubit/sync_cubit.dart';
import 'package:shop_app/shared/shop_identity.dart';
import 'package:shop_app/shared/theme/shop_identity_theme.dart';
import 'package:shop_app/shared/theme/shop_identity_tokens.dart';

/// SHOP-R1: calm sync presence. The always-prominent GlassCard banner is
/// demoted to a subtle relative last-synced line ("آخر مزامنة: قبل X") +
/// a pending-changes badge driven by the outbox count stream that already
/// feeds [SyncState.pending] (no engine changes). The prominent card —
/// dot, pending/failed lines, retry/sync-now buttons, debug connectivity
/// switch  survives ONLY for real failures: offline, a preserved
/// [SyncState.lastError], or terminally failed rows (the kept §8 failure
/// states).
///
/// B4b-4: optional constructor injection seam (house ScanPage/scannerBuilder
/// precedent)  production resolves via GetIt; tests inject fakes.
///
/// S-FIX-5: the relative ago label used to freeze  DateTime.now() was read
/// only on rebuilds, so "آخر مزامنة: الآن" stuck until the NEXT sync event.
/// A coarse stateful tick (60s default, injectable for tests) re-renders
/// the label as buckets roll over. UI clock only  no sync-engine timers.
class SyncBanner extends StatefulWidget {
  const SyncBanner({
    super.key,
    this.manualConnectivity,
    this.agoTickInterval = const Duration(seconds: 60),
    this.now,
  });

  final ManualConnectivity? manualConnectivity;

  /// S-FIX-5: the ago-label refresh tick  coarse by production default
  /// (the label reads in minutes). Tests inject a small interval and step
  /// bounded 20ms pumps past ONE boundary (a single big pump misses
  /// boundary-due timers  house lesson).
  final Duration agoTickInterval;

  /// S-FIX-5 test seam (house clock-injection precedent): the wall clock
  /// behind the relative label, so a test crosses a bucket boundary
  /// deterministically instead of waiting on real time.
  final DateTime Function()? now;

  // B4b-4: service edge  a constructor-passed instance ALWAYS wins
  // (test fakes), otherwise resolve via GetIt (production).
  ManualConnectivity get _connectivity =>
      manualConnectivity ?? sl<ManualConnectivity>();

  static String clock(DateTime t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  /// SHOP-R1: relative last-synced copy. Pure ([now] is a parameter) so the
  /// now/minute/hour/day buckets are unit-testable. Sub-minute reads as
  /// "الآن"  "قبل الآن" would be ungrammatical.
  static String agoLabel(DateTime lastSuccess, DateTime now, AppStrings str) {
    final d = now.difference(lastSuccess);
    if (d < const Duration(minutes: 1)) return str.shopSyncJustNow;
    if (d < const Duration(hours: 1)) {
      return str.shopLastSyncAgo(str.shopAgoMin(d.inMinutes));
    }
    if (d < const Duration(days: 1)) {
      return str.shopLastSyncAgo(str.shopAgoHours(d.inHours));
    }
    return str.shopLastSyncAgo(str.shopAgoDays(d.inDays));
  }

  @override
  State<SyncBanner> createState() => _SyncBannerState();
}

class _SyncBannerState extends State<SyncBanner> {
  Timer? _agoTicker;

  @override
  void initState() {
    super.initState();
    _agoTicker = Timer.periodic(widget.agoTickInterval, (_) {
      if (mounted) setState(() {}); // re-render the relative ago label
    });
  }

  @override
  void dispose() {
    _agoTicker?.cancel();
    super.dispose();
  }

  DateTime _now() => widget.now?.call() ?? DateTime.now();

  /// S-FIX-7: the failure-card subtitle. First paint (nothing pending,
  /// nothing synced yet) used to render `pendingSync(0)`  a zero-count
  /// "pending sync" line. Existing getters only: the card shows for real
  /// failure states (offline / lastError / failed rows), and syncFailed is
  /// the honest line when nothing is pending and nothing has ever synced.
  String _failureSubtitle(SyncState s, AppStrings str) {
    if (s.pending == 0 && s.lastSuccess != null) {
      return str.lastSync(SyncBanner.clock(s.lastSuccess!));
    }
    if (s.pending == 0 && s.lastSuccess == null) return str.syncFailed;
    return str.pendingSync(s.pending);
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<SyncCubit, SyncState>(
      builder: (context, s) {
        final cubit = context.read<SyncCubit>();
        final failed = !s.online || s.lastError != null || s.failed > 0;
        if (failed) return _prominent(context, s, cubit);
        return _calm(context, s, cubit);
      },
    );
  }

  /// SHOP-R1: the calm state  one quiet row, no card. The pending badge
  /// tap IS the manual push affordance (the old banner's sync-now button,
  /// demoted): it ends in the same existing [SyncCubit.syncNow].
  Widget _calm(BuildContext context, SyncState s, SyncCubit cubit) {
    final str = context.str;
    final scheme = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final label = s.lastSuccess == null
        ? null
        : SyncBanner.agoLabel(s.lastSuccess!, _now(), str);
    // Nothing has synced yet and nothing is waiting  the calmest state is
    // silence (the debug switch below keeps the row alive in debug builds).
    // S-FIX-4: an ACTIVE first sync must render even here  the spinner
    // below only exists while this row does; shrinking ahead of it hid a
    // running first-launch pull in release.
    if (label == null && s.pending == 0 && !s.syncing && !kDebugMode) {
      return const SizedBox.shrink();
    }
    return Row(
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(
            color: scheme.primary,
            shape: BoxShape.circle,
          ),
        ),
        if (label != null) ...[
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: tt.labelMedium?.copyWith(color: scheme.onSurfaceVariant),
            ),
          ),
        ],
        if (s.syncing) ...[
          const SizedBox(width: 8),
          const SizedBox(
            width: 14,
            height: 14,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        ],
        if (s.pending > 0) ...[
          const SizedBox(width: 8),
          Tooltip(
            message: str.pendingSync(s.pending),
            // S-FIX-7: the badge IS the manual push affordance  announce it
            // as a button labelled with the existing sync-now string.
            child: Semantics(
              button: true,
              label: str.syncNow,
              child: InkWell(
                borderRadius: BorderRadius.circular(999),
                onTap: s.syncing ? null : cubit.syncNow,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: scheme.secondaryContainer,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    '${s.pending}',
                    style: tt.labelSmall?.copyWith(
                      color: scheme.onSecondaryContainer,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
        // TASK 34-S14: the manual connectivity switch is a diagnostic
        // tool for the DEMO-ONLY [ManualConnectivity] stand-in, not
        // customer UI  release builds hide it entirely (kDebugMode is
        // a compile-time constant, so the branch tree-shakes away).
        // Tests are unaffected: the flutter test VM runs in debug mode.
        if (kDebugMode) ...[
          const SizedBox(width: 8),
          Switch(value: s.online, onChanged: (v) => widget._connectivity.setOnline(v)),
        ],
      ],
    );
  }

  /// The kept §8 failure card, byte-equivalent to the old always-on banner.
  /// SHOP-D1 (needs-fix #2): under the DARK identity the card joins the
  /// square world  the SAME row (shared [_failureRow], ambient colour
  /// reads) on a square Field-surface container over the dark identity
  /// theme, instead of the round blur-glass GlassCard that violates it
  /// (blurs + rounds under a dark ThemeData). The LIGHT identity keeps the
  /// GlassCard (flag-ON light render = today's, byte-identical), and so
  /// does every flag-OFF composition. Field slots carry the card's own
  /// ink, so it is legible under any dark ambient.
  Widget _prominent(BuildContext context, SyncState s, SyncCubit cubit) {
    if (shopIdentity && Theme.of(context).brightness == Brightness.dark) {
      return Theme(
        data: ShopTheme.buildDark(
          isArabic: Localizations.localeOf(context).languageCode == 'ar',
        ),
        child: Builder(
          builder: (context) => Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: ShopSurfaceColors.field.surfaceRaised,
              border: Border.all(color: ShopSurfaceColors.field.lineStrong),
            ),
            child: _failureRow(context, s, cubit),
          ),
        ),
      );
    }
    return GlassCard(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: _failureRow(context, s, cubit),
    );
  }

  /// The failure card's row  one implementation for both card faces; every
  /// colour reads the AMBIENT context (identity branch = the Field theme
  /// above, GlassCard branch = the page theme).
  Widget _failureRow(BuildContext context, SyncState s, SyncCubit cubit) {
    final str = context.str;
    final scheme = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final dot = s.online ? scheme.primary : scheme.error;
    return Row(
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
                style: tt.labelLarge?.copyWith(fontWeight: FontWeight.w800),
              ),
              Text(
                _failureSubtitle(s, str),
                style: tt.labelSmall?.copyWith(color: scheme.onSurfaceVariant),
              ),
              // CQ-06: the preserved lastError surfaces here, localized
              // via str  never the raw exception text.
              if (s.lastError != null)
                Text(
                  str.syncFailed,
                  style: tt.labelSmall?.copyWith(color: scheme.error),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              // TASK 33-S3: terminally failed rows are invisible in the
              // pending counter (pending-only by design) and lastError
              // is cleared by any later successful sync  so the failed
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
          // Retry replaces sync-now while failed rows exist  it ends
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
        // TASK 34-S14: debug-only connectivity switch (see _calm note).
        if (kDebugMode)
          Switch(value: s.online, onChanged: (v) => widget._connectivity.setOnline(v)),
      ],
    );
  }
}
