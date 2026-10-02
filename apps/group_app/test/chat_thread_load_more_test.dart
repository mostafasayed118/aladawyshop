import 'package:adawy_l10n/app_strings.dart';
import 'package:adawy_l10n/app_strings_group.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:group_app/features/chat/data/chat_cache.dart';
import 'package:group_app/features/chat/data/chat_database.dart';
import 'package:group_app/features/chat/data/chat_models.dart';
import 'package:group_app/features/chat/presentation/cubit/chat_send_cubit.dart';
import 'package:group_app/features/chat/presentation/pages/chat_thread_page.dart';
import 'package:group_app/injection.dart';

import 'fakes/mock_chat_send_gateway.dart';

MessageEntity _msg(int i) => MessageEntity(
  id: 'm$i',
  conversationId: 'c1',
  companyId: 'group',
  senderId: 'cust-1',
  senderRole: 'customer',
  senderName: 'Mustafa',
  body: 'body $i',
  createdAt: (i + 1) * 1000,
);

/// 55 messages = one full newest page (50) + 5 older ones, so the
/// thread opens with the load-earlier affordance visible.
Future<ChatCache> _seededCache() async {
  final db = ChatDatabase(NativeDatabase.memory());
  addTearDown(db.close);
  final cache = ChatCache(db);
  for (var i = 0; i < 55; i++) {
    await cache.upsertMessage(_msg(i));
  }
  return cache;
}

Future<void> _pumpThread(WidgetTester tester, Locale locale) async {
  sl.registerSingleton<ChatCache>(await _seededCache());
  sl.registerLazySingleton<ChatSendGateway>(() => MockChatSendGateway());
  // AdawyAppBar reads context.canPop() — a minimal GoRouter satisfies it
  // without dragging the production shell (auth gate, tabs) into the test.
  final router = GoRouter(
    initialLocation: '/t',
    routes: [
      GoRoute(
        path: '/t',
        builder: (_, _) => const ChatThreadPage(conversationId: 'c1'),
      ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    MaterialApp.router(
      locale: locale,
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      routerConfig: router,
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 200));
}

void main() {
  tearDown(() => sl.reset());

  testWidgets('load-earlier IconButton carries the localized tooltip (AR)', (
    tester,
  ) async {
    await _pumpThread(tester, const Locale('ar'));
    expect(
      find.byTooltip(AppStrings('ar').groupChatLoadEarlier),
      findsOneWidget,
    );
  });

  testWidgets('load-earlier IconButton carries the localized tooltip (EN)', (
    tester,
  ) async {
    await _pumpThread(tester, const Locale('en'));
    expect(
      find.byTooltip(AppStrings('en').groupChatLoadEarlier),
      findsOneWidget,
    );
  });

  testWidgets('tapping load-earlier walks the thread to its head', (
    tester,
  ) async {
    await _pumpThread(tester, const Locale('ar'));
    final tooltip = AppStrings('ar').groupChatLoadEarlier;
    await tester.tap(find.byTooltip(tooltip));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    // All 55 messages now loaded — no earlier history left, the
    // affordance (and its tooltip) is gone.
    expect(find.byTooltip(tooltip), findsNothing);
    expect(find.text('body 0'), findsOneWidget);
  });
}
