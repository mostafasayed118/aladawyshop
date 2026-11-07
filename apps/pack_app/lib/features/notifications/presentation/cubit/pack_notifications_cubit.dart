import 'package:adawy_notifications/adawy_notifications.dart';

import '../../../admin/data/pack_admin_repository.dart';
import '../../data/pack_notifications_repository.dart';

/// NOTIF 2B-2 (pack) — the app-side adapter of the SHARED admin inbox
/// (`packages/adawy_notifications`, 2026-11-06 dedup of the pack/print
/// byte-clone). Everything behavioural lives in the shared cubit; this class
/// only pins pack's 401 type.
class PackNotificationsCubit extends AdminNotificationsCubit {
  PackNotificationsCubit({required PackNotificationsRepository repository})
    : super(
        repository: repository,
        isUnauthorized: (e) => e is PackAdminUnauthorized,
      );
}
