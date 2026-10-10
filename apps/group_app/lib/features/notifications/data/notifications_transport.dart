// The notifications transport moved to adawy_core once it gained its second
// consumer (shop ↔ group, DEDUP-A1). This re-export shim keeps the
// app-owned import paths green — the class names and constructor are
// unchanged. Delete call-site by call-site when a task already touches them.
export 'package:adawy_core/adawy_core.dart'
    show
        DioNotificationsTransport,
        NotificationsTransport,
        NotificationsTransportException;
