import 'notifications_models.dart';

/// The write surface the shared notifications realtime service needs from
/// an app's cache (A2 dedup): exactly the upsert the feed mirrors received
/// rows through. Each app's NotificationsCache implements this; watches and
/// reads stay app-local (they ride each app's own Drift table).
abstract class NotificationsCacheSink {
  Future<void> upsert(NotificationEntity e);
}
