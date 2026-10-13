/// Calendar-day list grouping (REUSE-W4 A9): rows arrive NEWEST-FIRST and a
/// calendar-day boundary opens a new group. The decision runs on calendar-day
/// STARTS, the exact boundary semantics the notification copies shared
/// byte-for-byte before this extraction: `!d.isBefore(todayStart)` with
/// `todayStart = DateTime(now.year, now.month, now.day)`, then one day back
/// for yesterday, then the month header.
///
/// Pure `dart:`: no Flutter, no AppStrings. Callers pass their own l10n
/// ([today]/[yesterday] exact strings, [monthHeader] receives the row's
/// year/month). [now] comes from the caller's existing clock source.
/// [dateOf] converts each row's timestamp; epoch-ms ints keep their
/// `DateTime.fromMillisecondsSinceEpoch` conversion at the call site (the
/// epoch-ms conversion lesson).
///
/// Returns one flat `({String? header, T? row})` descriptor per list row: a
/// header entry opens the group whenever its header differs from the previous
/// row's, then `(header: null, row: item)` rows follow; the builder indexes
/// this list lazily (the eager collection-for-in-scrollable lesson). The shape
/// matches the apps' `typedef _Entry = ({String? header, X? row})`.
List<({String? header, T? row})> groupByCalendarDay<T>({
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
