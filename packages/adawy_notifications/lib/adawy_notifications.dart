/// Shared live-read admin notifications surface for the pack and print
/// company apps (dedup of the two byte-cloned NOTIF 2B-2 / 2B-3 features).
///
/// Extraction rule (AGENTS.md §4.1): the package serves >= 2 apps  pack and
/// print both consume it today. Shop/group keep their own Drift-cached,
/// realtime-backed centers  a different architecture, not a copy.
library;

export 'src/admin_notifications_bell.dart';
export 'src/admin_notifications_cubit.dart';
export 'src/admin_notifications_page.dart';
export 'src/admin_notifications_state.dart';
