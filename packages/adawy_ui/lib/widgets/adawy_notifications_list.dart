import 'package:adawy_l10n/l10n_x.dart';
import 'package:flutter/material.dart';

import '../src/responsive/adawy_grid.dart';
import '../theme/app_tokens.dart';

/// One notification row as [AdawyNotificationsList] renders it (KIT-W1 W1):
/// the bloc-free view-model the four apps' notification centers map their
/// own row models into  [title]/[body] carry the app's resolved copy (the
/// per-type title switch, the payload subtitle join, the epoch-ms
/// conversion), so the kit renders strings, dates and the optional leading
/// glyph only and never touches a cubit, a payload map or a route.
class AdawyNotificationItem {
  final String id;
  final String title;
  final String body;
  final DateTime createdAt;
  final bool read;

  /// Optional per-type leading glyph (KIT-W1 resume, PM ruling): the mapping
  /// site passes its pre-kit producer conditional (`isQuote`/`isChat` ?
  /// glyph : null), so the tile keeps rendering the app's own type logic;
  /// null = the historical fallback bell.
  final IconData? icon;

  const AdawyNotificationItem({
    required this.id,
    required this.title,
    required this.body,
    required this.createdAt,
    required this.read,
    this.icon,
  });
}

/// Shared day-grouped notifications list (KIT-W1 W1): THE single
/// implementation of the pull-to-refresh, calendar-day-grouped, lazily
/// built notification list the four apps' centers carried as byte-level
/// privates (shop NOTIF N-UI, group NOTIF 2B-1, pack NOTIF 2B-2, print
/// NOTIF 2B-3).
///
/// BLOC-FREE by contract (adawy_ui never depends on flutter_bloc  the
/// [AdawyCatalogPageShell] precedent): the caller keeps its cubit, maps its
/// rows into [AdawyNotificationItem]s (title/body copy and epoch-ms
/// conversion stay at the mapping site) and hands in the refresh/tap
/// callbacks. Empty `items` renders zero rows  empty states, mark-all-read
/// and routing all stay caller-side.
///
/// Day headers (اليوم / أمس / monthHeader, the history's date language) are
/// read internally via `context.str`  existing shared getters, no new l10n
/// keys. Grouping: a private in-kit mirror of adawy_core's
/// `groupByCalendarDay` (see [_groupByCalendarDay]).
class AdawyNotificationsList extends StatelessWidget {
  /// The caller's rows, newest-first (every pre-kit list was fetched/watched
  /// in created_at DESC order; a calendar-day boundary opens a new group).
  final List<AdawyNotificationItem> items;

  /// Clock for day grouping (calendar-day local boundaries); the pages'
  /// injectable-clock precedent.
  final DateTime Function() now;

  /// Pull-to-refresh handler  an honest re-fetch; the caller's rows stay as
  /// they were on failure.
  final Future<void> Function() onRefresh;

  /// Row tap, carrying the tapped row back to the caller (mark-read /
  /// deep-link behavior stays caller-owned, the W1 audit ruling).
  final void Function(BuildContext context, AdawyNotificationItem item) onOpen;

  const AdawyNotificationsList({
    super.key,
    required this.items,
    required this.now,
    required this.onRefresh,
    required this.onOpen,
  });

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    final entries = _groupByCalendarDay<AdawyNotificationItem>(
      items: items,
      dateOf: (item) => item.createdAt,
      now: now(),
      today: str.historyToday,
      yesterday: str.shopNotifYesterday,
      monthHeader: str.monthHeader,
    );
    return AdawyContentWidth(
      child: RefreshIndicator(
        // Live-read pull-to-refresh: rows stay as they were on failure.
        // AlwaysScrollable so a short list still accepts the pull.
        onRefresh: onRefresh,
        child: ListView.builder(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.xl,
            AppSpacing.md,
            AppSpacing.xl,
            AppSpacing.xl,
          ),
          itemCount: entries.length,
          itemBuilder: (context, i) {
            final e = entries[i];
            final header = e.header;
            if (header != null) {
              return Padding(
                padding: const EdgeInsets.only(
                  top: AppSpacing.md,
                  bottom: AppSpacing.sm,
                ),
                child: Text(
                  header,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w900,
                  ),
                ),
              );
            }
            final row = e.row!;
            return _NotificationTile(
              item: row,
              onTap: () => onOpen(context, row),
            );
          },
        ),
      ),
    );
  }
}

// KIT-W1 (2026-10-16): deliberate local copy — the kit does not depend on
// adawy_core. Mirrored day_groups.dart's semantics 1:1; that core twin lost
// its consumers when this list landed (KIT-W1) and was deleted as dead in
// AUD6-2 (2026-10-16) — this copy is now the single definition. If a
// kit -> core dependency ever lands, move this to core instead of mirroring.
//
// Rows arrive NEWEST-FIRST and a calendar-day boundary opens a new group.
// The decision runs on calendar-day STARTS (local), the exact boundary
// semantics the four apps' copies shared byte-for-byte before extraction:
// `!d.isBefore(todayStart)` with `todayStart = DateTime(now.year, now.month,
// now.day)`, then one day back for yesterday, then the month header. Returns
// one flat `({String? header, T? row})` descriptor per list row; a header
// entry opens the group whenever its header differs from the previous row's,
// then `(header: null, row: item)` rows follow  the builder indexes this
// list lazily (the eager collection-for-in-scrollable lesson).
List<({String? header, T? row})> _groupByCalendarDay<T>({
  required List<T> items,
  required DateTime Function(T item) dateOf,
  required DateTime now,
  required String today,
  required String yesterday,
  required String Function(int year, int month) monthHeader,
}) {
  final todayStart = DateTime(now.year, now.month, now.day);
  final yesterdayStart = todayStart.subtract(const Duration(days: 1));
  final out = <({String? header, T? row})>[];
  for (final item in items) {
    final d = dateOf(item);
    final header = !d.isBefore(todayStart)
        ? today
        : !d.isBefore(yesterdayStart)
        ? yesterday
        : monthHeader(d.year, d.month);
    if (out.isEmpty || out.last.header != header) {
      out.add((header: header, row: null));
    }
    out.add((header: null, row: item));
  }
  return out;
}

/// One notification row  the chat-inbox unread language all four pre-kit
/// tiles shared: bold title + primaryContainer tint. The tint rides
/// [ListTile.tileColor] (the ColoredBox-wrapper posture hides the Material
/// ink surface  debug assert + real bug). Leading = CircleAvatar carrying
/// [AdawyNotificationItem.icon] (the mapping site's pre-kit producer glyph
///  the quote receipt / chat bubble) or the historical fallback bell when
/// null (KIT-W1 resume: the per-type glyphs restored via the optional
/// slot). Trailing = HH:mm (locale-neutral western digits  the house norm;
/// every pre-kit tile rendered it). AHEM wrap-starvation: every row Text
/// maxLines:1 + ellipsis.
///
/// Unread rows also announce themselves: the bold title + tint are
/// visual-only, so a screen reader heard nothing (shop N-FIX-16). Merged
/// semantics fold the unread label into the row's single accessibility node
/// so it ACCOMPANIES the row content; read rows stay wrapper-free. The
/// label getter is the existing shared one  l10n stays frozen this wave.
class _NotificationTile extends StatelessWidget {
  final AdawyNotificationItem item;
  final VoidCallback onTap;

  const _NotificationTile({required this.item, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final unread = !item.read;
    final d = item.createdAt;
    String two(int v) => v.toString().padLeft(2, '0');
    final tile = ListTile(
      tileColor: unread ? scheme.primaryContainer : null,
      leading: CircleAvatar(
        backgroundColor: unread
            ? scheme.primary
            : scheme.surfaceContainerHighest,
        child: Icon(
          item.icon ?? Icons.notifications_outlined,
          size: 20,
          color: unread ? scheme.onPrimary : scheme.onSurfaceVariant,
        ),
      ),
      title: Text(
        item.title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: tt.titleMedium?.copyWith(
          fontWeight: unread ? FontWeight.w800 : FontWeight.w500,
        ),
      ),
      subtitle: item.body.isEmpty
          ? null
          : Text(
              item.body,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: tt.labelSmall?.copyWith(color: scheme.onSurfaceVariant),
            ),
      trailing: Text(
        '${two(d.hour)}:${two(d.minute)}',
        style: tt.labelSmall?.copyWith(color: scheme.onSurfaceVariant),
      ),
      onTap: onTap,
    );
    if (!unread) return tile;
    return MergeSemantics(
      child: Semantics(label: context.str.shopNotifUnread, child: tile),
    );
  }
}
