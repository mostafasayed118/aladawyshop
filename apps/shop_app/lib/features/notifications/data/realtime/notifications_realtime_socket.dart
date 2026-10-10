// The notifications realtime socket moved to adawy_core once it gained its
// second consumer (shop ↔ group, DEDUP-A2). This re-export shim keeps the
// app-owned import paths green — the class names are unchanged. Exported
// from core's src/ path (NOT the barrel) on purpose: a barrel export would
// make this shim import redundant in files that also import the core
// barrel (unnecessary_import) — including frozen test files. Delete
// call-site by call-site when a task already touches them.
export 'package:adawy_core/src/notifications/notifications_realtime_socket.dart'
    show
        NotificationsRealtimeSocket,
        NotificationsRealtimeSubscription,
        SupabaseNotificationsSocket;
