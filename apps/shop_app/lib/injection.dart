import 'dart:async';
import 'dart:io';

import 'package:adawy_auth/adawy_auth.dart';
import 'package:adawy_core/adawy_core.dart';
import 'package:dio/dio.dart';
import 'package:drift/native.dart';
import 'package:flutter/foundation.dart';
import 'package:get_it/get_it.dart';
import 'package:path_provider/path_provider.dart';

import 'shared/config/shop_endpoints.dart';
import 'shared/config/shop_supabase_config.dart';
import 'shared/auth/shop_auth_uid.dart';
import 'shared/locale/locale_cubit.dart';
import 'shared/theme/theme_cubit.dart';
import 'data/database/app_database.dart';
import 'data/repositories/repositories.dart';
import 'data/repositories/cart_draft_repository.dart';
import 'data/repositories/product_pull_mapper.dart';
import 'data/repositories/quote_pull_applier.dart';
import 'data/database/seed.dart';
import 'features/quote/presentation/cubit/cart_cubit.dart';
import 'features/quote/services/coupon_catalog.dart';
import 'features/rating/review_prompter.dart';
import 'features/version/data/min_version_transport.dart';
import 'features/version/store_launcher.dart';
import 'features/version/version_gate.dart';
import 'features/notifications/data/fcm_message_service.dart';
import 'features/notifications/data/fcm_registration_service.dart';
import 'features/notifications/data/fcm_token_transport.dart';
import 'features/notifications/data/notifications_cache.dart';
import 'features/notifications/data/notifications_realtime_service.dart';
import 'features/notifications/data/notifications_repository.dart';
import 'features/notifications/data/realtime/notifications_realtime_socket.dart';
import 'features/notifications/presentation/cubit/notifications_cubit.dart';
import 'features/sync/services/connectivity.dart';
import 'features/sync/services/connectivity_plus_source.dart';
import 'features/sync/services/quotes_pull_transport.dart';
import 'features/quote/services/quote_lifecycle_service.dart';
import 'features/quote/services/quote_lifecycle_transport.dart';
import 'features/quote/services/quote_service.dart';
import 'shared/data/most_ordered_query.dart';
import 'features/sync/presentation/cubit/sync_cubit.dart';

part 'injection_registrations.dart';

final sl = GetIt.instance;

/// Composition root  the ONLY place that knows concrete values:
/// tenant slug, endpoints, DB file.
///
/// Backend configuration arrives ONLY via `--dart-define`
/// (`ShopSupabaseConfig.resolve()`  no defaults, fails closed at boot);
/// tests pass [supabaseOverride] the same way they pass [dbOverride].
/// Demo-gate autofill credentials are define-injected (SHOP_DEMO_*),
/// empty by default  the Supabase client is the real sign-in path.
///
/// Tests pass [dbOverride] (in-memory) so `path_provider` is never touched
/// under `flutter test` (no platform channels there).
Future<void> initDI({
  AppDatabase? dbOverride,
  SupabaseConfig? supabaseOverride,
}) async {
  _registerAuthAndNetwork(supabaseOverride);
  await _registerDataStack(
    dbOverride,
    sl<CompanyConfig>(),
    sl<ShopEndpoints>(),
  );
  await _registerNotificationsAndSync();
}
