import 'package:adawy_core/adawy_core.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:shop_app/data/database/app_database.dart';
import 'package:shop_app/features/account/presentation/pages/account_page.dart';
import 'package:shop_app/shared/shop_identity.dart';

import 'notifications_test_support.dart'
    show pumpUntil, silentCubitWithOwnDb, silentSyncCubit, strTest;

/// QA-2 T-ROW (additive, 2026-10-15): the shared privacy entry renders in
/// BOTH account bodies. `shopIdentity` is a compile-time const, so the two
/// bodies cannot be pumped in one process: the identity-body test registers
/// under the default run (flag ON = production posture), the flag-off-body
/// test registers only under `--dart-define=SHOP_IDENTITY=false`. Frozen
/// suites untouched.
const _delegates = [
  GlobalMaterialLocalizations.delegate,
  GlobalWidgetsLocalizations.delegate,
  GlobalCupertinoLocalizations.delegate,
];

void main() {
  late AppDatabase db;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
  });

  tearDown(() async {
    await db.close();
  });

  Widget hub() => MultiBlocProvider(
    providers: [
      BlocProvider.value(value: silentCubitWithOwnDb()),
      BlocProvider.value(
        value: silentSyncCubit(db, CompanyConfig('supplies')),
      ),
    ],
    child: MaterialApp.router(
      // AdawyAppBar's auto-back reads context.canPop()  a GoRouter
      // ancestor is a hard requirement of the page (mirrors production).
      routerConfig: GoRouter(
        initialLocation: '/account',
        routes: [
          GoRoute(
            path: '/account',
            builder: (_, _) => AccountPage(
              sessionReader: () async => (supabase: true, token: 'jwt-privacy'),
            ),
          ),
          GoRoute(
            path: '/privacy',
            builder: (_, _) => const Scaffold(body: Text('PRIVACY-MARKER')),
          ),
        ],
      ),
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: _delegates,
    ),
  );

  if (shopIdentity) {
    testWidgets(
      'QA-2 T-ROW: the identity (flag-ON, runtime) account body renders '
      'the privacy entry row',
      (t) async {
        await t.pumpWidget(hub());
        await pumpUntil(t, find.text(strTest('ar').privacyTitle));
      },
    );
  } else {
    testWidgets(
      'QA-2 T-ROW: the flag-off account body renders the privacy entry '
      'row (local-proof run, SHOP_IDENTITY=false)',
      (t) async {
        await t.pumpWidget(hub());
        await pumpUntil(t, find.text(strTest('ar').privacyTitle));
      },
    );
  }
}
