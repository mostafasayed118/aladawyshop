/// `d/M/y` house date preset (IMP-5c, 2026-10-14)  day and month unpadded,
/// year as-is, joined by '/': `14/10/2026`, `5/1/2026`.
///
/// BYTE CONTRACT: byte-identical to the inline expressions it consolidates
/// (shop `passkeys_page.dart:150` / `account_page.dart:572` before this
/// wave); callers holding Drift epoch-ms ints convert at the call site.
///
/// Deliberately NOT intl `DateFormat`: adawy_core declares no intl (this
/// wave adds no pubspec deps) and these are fixed house formats, not
/// locale-driven. Machine formats (CSV ISO-8601) and the PDF domain keep
/// their own formatters; the admin `yyyy-MM-dd HH:mm` preset stays in
/// adawy_ui (`formatAdminTimestamp`, DEDUP-B1)  pack/print's
/// `formatQuoteDate` already delegates there (verified in IMP-5c).
String formatDateDmy(DateTime d) => '${d.day}/${d.month}/${d.year}';
