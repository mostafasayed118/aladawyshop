import 'package:adawy_l10n/app_strings.dart';
import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:group_app/app.dart';
import 'package:group_app/features/chat/data/chat_cache.dart';
import 'package:group_app/features/chat/data/chat_database.dart';
import 'package:group_app/injection.dart';
import 'package:group_app/features/notifications/data/notifications_cache.dart';

import 'fakes/fake_unread_chat_cache.dart';
import 'test_supabase_config.dart';

/// RESPONSIVE STANDARD GATE (group_app, approved matrix): sweep the three
/// tabs at every approved logical viewport dpr 1: 375/430 (mobile portrait),
/// 810/1080 (tablet portrait/landscape), 1440 (desktop, content-cap tier).
/// Any RenderFlex overflow fails the test automatically (exception check
/// per tab, pack_app pattern).
///
/// Signed-out posture throughout (secure-storage channel mocked to null,
/// same as group_smoke_test.dart); the chat sheet is dismissed per sweep.
void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.it_nomads.com/flutter_secure_storage'),
          (call) async => null,
        );
    await initDI(supabaseOverride: testSupabase);
    if (sl.isRegistered<ChatCache>()) sl.unregister<ChatCache>();
    sl.registerLazySingleton<ChatCache>(
      () => FakeUnreadChatCache(sl<ChatDatabase>()),
    );
    if (sl.isRegistered<NotificationsCache>()) {
      sl.unregister<NotificationsCache>();
    }
    sl.registerLazySingleton<NotificationsCache>(
      () => FakeUnreadNotificationsCache(sl<ChatDatabase>()),
    );
  });

  Finder navTab((IconData, IconData, String) tab) => find.descendant(
    of: find.byType(AdawyBottomNav),
    matching: find.byWidgetPredicate(
      (w) => w is Icon && (w.icon == tab.$1 || w.icon == tab.$2),
    ),
  );

  Future<void> sweepTabs(WidgetTester tester) async {
    for (final tab in [
      (Icons.home_rounded, Icons.home_outlined, 'home'),
      (Icons.apartment_rounded, Icons.apartment_outlined, 'companies'),
      (Icons.chat_bubble_rounded, Icons.chat_bubble_outline_rounded, 'chat'),
    ]) {
      await tester.tap(navTab(tab).last);
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 100));
      expect(
        tester.takeException(),
        isNull,
        reason: 'overflow on tab "${tab.$3}"',
      );
      if (tab.$3 == 'chat') {
        await tester.tapAt(const Offset(10, 10));
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pump(const Duration(milliseconds: 200));
        expect(
          tester.takeException(),
          isNull,
          reason: 'overflow/exception dismissing the auth sheet',
        );
      }
    }
  }

  Future<void> sweepAt(WidgetTester tester, Size logical) async {
    tester.view.physicalSize = logical;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const GroupApp());
    await tester.pump(const Duration(milliseconds: 1800));
    await tester.tap(find.text('EN'));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 100));
    final str = AppStrings('en');
    expect(find.text('Adawy Group'), findsWidgets);
    expect(find.text(str.groupStatsSection), findsOneWidget);
    await sweepTabs(tester);
    expect(tester.takeException(), isNull, reason: 'sweep tail exception');
  }

  testWidgets('mobile 375x812: no overflow', (tester) async {
    await sweepAt(tester, const Size(375, 812));
  });

  testWidgets('mobile 430x932: no overflow', (tester) async {
    await sweepAt(tester, const Size(430, 932));
  });

  testWidgets('tablet portrait 810x1080: no overflow', (tester) async {
    await sweepAt(tester, const Size(810, 1080));
  });

  testWidgets('tablet landscape 1080x810: no overflow', (tester) async {
    await sweepAt(tester, const Size(1080, 810));
  });

  testWidgets('desktop 1440x900: content capped, no overflow', (tester) async {
    await sweepAt(tester, const Size(1440, 900));
  });
}
