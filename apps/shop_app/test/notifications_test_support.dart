import 'package:adawy_core/adawy_core.dart';
import 'package:adawy_l10n/adawy_l10n.dart';
import 'package:adawy_ui/adawy_ui.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:shop_app/data/database/app_database.dart';
import 'package:shop_app/features/notifications/data/notifications_cache.dart';
import 'package:shop_app/features/notifications/data/notifications_realtime_service.dart';
import 'package:shop_app/features/notifications/data/notifications_repository.dart';
import 'package:shop_app/features/notifications/presentation/cubit/notifications_cubit.dart';
import 'package:shop_app/features/notifications/presentation/pages/notifications_page.dart';
import 'package:shop_app/features/notifications/presentation/widgets/notifications_bell.dart';
import 'package:shop_app/data/repositories/product_pull_mapper.dart';
import 'package:shop_app/data/repositories/quote_pull_applier.dart';
import 'package:shop_app/features/sync/presentation/cubit/sync_cubit.dart';
import 'package:shop_app/features/sync/services/connectivity.dart';

import 'fakes.dart' show FakePushTransport, FakePullTransport;

import 'notifications_cubit_test.dart' show FakeRealtimeSocket;
import 'notifications_repository_test.dart' show FakeNotificationsTransport;

export 'notifications_cubit_test.dart' show FakeRealtimeSocket;
export 'notifications_repository_test.dart'
    show FakeNotificationsTransport, serverRowForTest;

/// NOTIF N-UI test support.
///
/// The bell's [BlocBuilder] made a NotificationsCubit provider a HARD
/// requirement of every AppBar harness pumping a bell-carrying page (the
/// CATALOG-UX round-7 harness lesson: add the provider to the harness,
/// never a guard in the widget). [silentCubit] is the frozen-harness shape:
/// fully fake-backed and SILENT (uid/token → null — the signed-out gate:
/// zero fetch, realtime never starts, badge stays 0) so frozen page-behavior
/// tests are untouched by notifications entirely.
NotificationsCubit silentCubit(AppDatabase db) {
  final cache = NotificationsCache(db);
  return NotificationsCubit(
    repository: NotificationsRepository(
      transport: FakeNotificationsTransport(),
      cache: cache,
      resolveToken: () async => null,
      resolveUid: () async => null,
    ),
    realtime: NotificationsRealtimeService(
      socket: FakeRealtimeSocket(),
      cache: cache,
    ),
    resolveUid: () async => null,
    resolveToken: () async => null,
  );
}

/// Fake-backed notifications stack for the NEW UI tests: seed
/// [transport.rows] before the first pump (the page's initState load()
/// syncs them in), drive [socket.onChange] for the live-badge ticks.
class NotificationsHarness {
  final AppDatabase db;
  final FakeNotificationsTransport transport;
  final FakeRealtimeSocket socket;
  final NotificationsCubit cubit;

  NotificationsHarness._(this.db, this.transport, this.socket, this.cubit);

  static NotificationsHarness create({
    required AppDatabase db,
    List<Map<String, dynamic>> rows = const [],
  }) {
    final transport = FakeNotificationsTransport()..rows = rows;
    final socket = FakeRealtimeSocket();
    final cache = NotificationsCache(db);
    final cubit = NotificationsCubit(
      repository: NotificationsRepository(
        transport: transport,
        cache: cache,
        resolveToken: () async => 'jwt-token',
        resolveUid: () async => 'uid-1',
      ),
      realtime: NotificationsRealtimeService(socket: socket, cache: cache),
      resolveUid: () async => 'uid-1',
      resolveToken: () async => 'jwt-token',
    );
    return NotificationsHarness._(db, transport, socket, cubit);
  }

  Future<void> dispose() => cubit.close();
}

/// Harness-grade silent cubit that owns its own throwaway db — for frozen
/// harnesses whose page pumps have no db in scope. Call from INSIDE the
/// testWidgets body (the cubit must be born in the test's fake zone);
/// tearDown closes the cubit before the db (LIFO).
NotificationsCubit silentCubitWithOwnDb() {
  final db = AppDatabase(NativeDatabase.memory());
  final cubit = silentCubit(db);
  addTearDown(() async {
    await cubit.close();
    await db.close();
  });
  return cubit;
}

/// SYNC-RELOCATED harness support: the Account page's SyncBanner needs a
/// SyncCubit provider in harnesses that pump [ShopShell] directly. A REAL
/// cubit over the caller's memory db + fakes — its state sources are the
/// same singleton-stream shapes production listens to; silent (no timers
/// beyond the outbox watches; connectivity starts online).
SyncCubit silentSyncCubit(AppDatabase db, CompanyConfig company) {
  final outbox = OutboxService(db: db, company: company);
  final cubit = SyncCubit(
    push: SyncEngine(outbox: outbox, transport: FakePushTransport()),
    pull: PullEngine(outbox: outbox, transport: FakePullTransport()),
    quotesPull: PullEngine(outbox: outbox, transport: FakePullTransport()),
    quotesApply: (records) =>
        applyQuoteRecords(db, company, outbox, records),
    outbox: outbox,
    connectivity: ManualConnectivity(),
    productsApply: (records) => applyProductRecords(db, company, records),
  );
  addTearDown(cubit.close);
  return cubit;
}

/// Widget-test pump loop: drift watches fire a beat after the first frame —
/// pump until the finder evaluates, deadline-bounded (HYGIENE-F2 posture).
Future<void> pumpUntil(WidgetTester t, Finder finder) async {
  for (var i = 0; i < 40 && finder.evaluate().isEmpty; i++) {
    await t.pump(const Duration(milliseconds: 10));
  }
  expect(finder, findsWidgets);
}

/// Host for the center page: the cubit provider sits ABOVE the router —
/// the production shape (app.dart) — with a pushed receipt-marker route so
/// the deep link is assertable.
Widget centerHost(NotificationsCubit cubit, {DateTime Function()? clock}) =>
    MultiBlocProvider(
      providers: [BlocProvider.value(value: cubit)],
      child: MaterialApp.router(
        routerConfig: GoRouter(
          initialLocation: '/notifications',
          routes: [
            GoRoute(
              path: '/notifications',
              builder: (_, _) =>
                  NotificationsPage(clock: clock ?? DateTime.now),
            ),
            GoRoute(
              path: '/home/quotes/:id',
              builder: (_, _) => const Scaffold(body: Text('RECEIPT-MARKER')),
            ),
          ],
        ),
        locale: const Locale('ar'),
        supportedLocales: const [Locale('ar'), Locale('en')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
      ),
    );

/// Host for the bell: a tab-shaped AppBar carrying the REAL
/// [NotificationsBell] over a pushed /notifications route.
Widget bellHost(NotificationsCubit cubit) => MultiBlocProvider(
  providers: [BlocProvider.value(value: cubit)],
  child: MaterialApp.router(
    routerConfig: GoRouter(
      initialLocation: '/home',
      routes: [
        GoRoute(
          path: '/home',
          builder: (_, _) => Scaffold(
            appBar: AdawyAppBar(
              title: 'T',
              showBack: false,
              actions: const [NotificationsBell()],
            ),
            body: const SizedBox.shrink(),
          ),
        ),
        GoRoute(
          path: '/notifications',
          builder: (_, _) => const NotificationsPage(),
        ),
      ],
    ),
    locale: const Locale('ar'),
    supportedLocales: const [Locale('ar'), Locale('en')],
    localizationsDelegates: const [
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
  ),
);

/// AppStrings helper (locale-aware expectations mirror the frozen suites).
AppStrings strTest(String locale) => AppStrings(locale);
