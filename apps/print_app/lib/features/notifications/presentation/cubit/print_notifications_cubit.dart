import 'package:adawy_notifications/adawy_notifications.dart';

import '../../../admin/data/print_admin_repository.dart';
import '../../data/print_notifications_repository.dart';

/// NOTIF 2B-3 (print) — the app-side adapter of the SHARED admin inbox
/// (`packages/adawy_notifications`, 2026-11-06 dedup of the pack/print
/// byte-clone). Everything behavioural lives in the shared cubit; this class
/// only pins print's 401 type.
class PrintNotificationsCubit extends AdminNotificationsCubit {
  PrintNotificationsCubit({required PrintNotificationsRepository repository})
    : super(
        repository: repository,
        isUnauthorized: (e) => e is PrintAdminUnauthorized,
      );
}
