import 'package:adawy_core/adawy_core.dart';
import 'package:adawy_l10n/app_strings.dart';
import 'package:adawy_notifications/adawy_notifications.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

/// TOAST wave (2026-11-08): the shared admin page confirms the
/// mark-all-read receipt — and only when the PESSIMISTIC call landed (a
/// failed RPC must never toast success). This is the direct widget test the
/// shared page was missing.
///
/// HARNESS NOTE (the reason the first attempt failed): `AdawyAppBar` reads
/// `context.canPop()` which asserts `GoRouter.of(context)` — a plain
/// `MaterialApp(home:)` throws "No GoRouter found in context", the appBar
/// subtree never builds, and the framework re-runs the body (content looked
/// duplicated). The harness therefore uses `MaterialApp.router` like every
/// app-level test does.
void main() {
  final str = AppStrings('ar');

  AdawyNotification row(String id, {DateTime? readAt}) => AdawyNotification(
    id: id,
    type: 'pack_quote_submitted',
    payload: const {'ref': 'PK-2026-0001'},
    readAt: readAt,
    createdAt: DateTime(2026, 11, 8, 9),
  );

  Widget host(AdminNotificationsCubit cubit) => MaterialApp.router(
    routerConfig: GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (_, _) => AdminNotificationsPage(
            cubit: cubit,
            title: str.packNotifications,
            emptyTitle: str.packNotificationsEmpty,
            markAllLabel: str.packMarkAllRead,
            quoteType: 'pack_quote_submitted',
            quoteTitle: str.packNotifSubmitted,
            markAllToast: str.packNotifMarkedAllRead,
            clock: () => DateTime(2026, 11, 8, 12),
          ),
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
  );

  Future<void> settle(WidgetTester t) async {
    await t.pump();
    await t.pump(const Duration(milliseconds: 100));
    await t.pump(const Duration(milliseconds: 100));
  }

  testWidgets('mark all read toasts on a landed receipt', (t) async {
    final source = _FakeSource(rows: [row('n1'), row('n2')], markReadOk: true);
    final cubit = AdminNotificationsCubit(
      repository: source,
      isUnauthorized: (_) => false,
    );
    await t.pumpWidget(host(cubit));
    await settle(t);

    // The action only exists while something is unread.
    expect(find.text(str.packMarkAllRead), findsOneWidget);
    await t.tap(find.text(str.packMarkAllRead));
    await settle(t);

    expect(source.markedIds, ['n1', 'n2']);
    expect(find.text(str.packNotifMarkedAllRead), findsOneWidget);
    expect(find.byType(SnackBar), findsOneWidget);
    await cubit.close();
  });

  testWidgets('a failed receipt stays silent (no false success)', (t) async {
    final source = _FakeSource(rows: [row('n1')], markReadOk: false);
    final cubit = AdminNotificationsCubit(
      repository: source,
      isUnauthorized: (_) => false,
    );
    await t.pumpWidget(host(cubit));
    await settle(t);

    await t.tap(find.text(str.packMarkAllRead));
    await settle(t);

    expect(source.markedIds, ['n1']);
    expect(find.text(str.packNotifMarkedAllRead), findsNothing);
    await cubit.close();
  });

  testWidgets('all-read inbox hides the action (nothing to confirm)', (
    t,
  ) async {
    final source = _FakeSource(
      rows: [row('n1', readAt: DateTime(2026, 11, 8))],
      markReadOk: true,
    );
    final cubit = AdminNotificationsCubit(
      repository: source,
      isUnauthorized: (_) => false,
    );
    await t.pumpWidget(host(cubit));
    await settle(t);

    expect(find.text(str.packMarkAllRead), findsNothing);
    await cubit.close();
  });
}

class _FakeSource implements AdminNotificationsSource {
  final List<AdawyNotification> rows;
  final bool markReadOk;
  List<String> markedIds = const [];

  _FakeSource({required this.rows, required this.markReadOk});

  @override
  Future<List<AdawyNotification>> fetch() async => rows;

  @override
  Future<bool> markRead(List<String> ids) async {
    markedIds = ids;
    return markReadOk;
  }
}
