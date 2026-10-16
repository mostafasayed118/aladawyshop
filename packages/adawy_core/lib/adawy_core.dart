/// Shared core for Adawy apps.
///
/// Networking (DioFactory + interceptors), SecureStorage facade,
/// CompanyConfig tenant identity, Either-based errors (dartz),
/// Drift + sync outbox (SyncEngine), notifications transport.
library;

export 'src/bootstrap/init_core_di.dart';
export 'src/net/auth_interceptor.dart';
export 'src/net/api_key_interceptor.dart';
export 'src/net/company_config.dart';
export 'src/net/company_header_interceptor.dart';
export 'src/net/dio_factory.dart';
export 'src/net/retry_interceptor.dart';
export 'src/net/supabase_auth_client.dart';
export 'src/quote_submission/edge_fn_client.dart';
export 'src/quote_submission/edge_submit_error.dart';
export 'src/net/supabase_config.dart';
export 'src/prefs/prefs_store.dart';
export 'src/device/device_info_service.dart';
export 'src/error/app_error_message.dart';
export 'src/logging/adawy_log.dart';
export 'src/observability/sentry_bootstrap.dart';
export 'src/observability/sentry_user_context.dart';
export 'src/format/format_egp.dart';
export 'src/format/app_currency.dart';
export 'src/format/format_date.dart';
export 'src/pricing/quote_totals.dart';
export 'src/security/secure_storage_service.dart';
export 'src/sync/outbox_service.dart';
export 'src/sync/sync_db.dart';
export 'src/sync/sync_schema.dart' show SyncSchemaDb, syncOutboxPushIdx;
export 'src/sync/sync_engine.dart';
export 'src/sync/sync_pull.dart';
export 'src/sync/sync_transport.dart';
export 'src/auth/admin_auth.dart';
export 'src/notifications/adawy_notification.dart';
export 'src/notifications/notifications_repository.dart';
export 'src/notifications/notifications_models.dart';
export 'src/notifications/notifications_transport.dart';
// A2: only the SINK joins the barrel. The realtime socket + service stay
// out deliberately  barrel-exporting them makes the same-path app shims
// redundant (unnecessary_import) in frozen lib/test files that import both
// the barrel and the shim paths (shop's notifications_test_support.dart is
// frozen  zero test edits). The app shims re-export these from src/ paths.
export 'src/notifications/notifications_cache_sink.dart';
export 'src/admin/admin_quotes_repository.dart';
export 'src/util/debouncer.dart';
export 'src/util/catalog_matches.dart';
export 'src/util/day_groups.dart';
export 'src/validation/phone.dart';
