import 'package:adawy_l10n/app_strings_group.dart';
import 'package:adawy_l10n/l10n_x.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:group_app/features/chat/presentation/cubit/chat_send_cubit.dart';
import 'package:group_app/features/chat/presentation/widgets/message_composer.dart';
import 'package:group_app/injection.dart';

import 'fakes/mock_chat_send_gateway.dart';

/// Recording gateway with an optional artificial round-trip delay — lets
/// tests assert WHAT the composer sent and observe the sending state.
class RecordingGateway implements ChatSendGateway {
  final List<ChatSendVerdict> script;
  final Duration delay;
  final List<String> texts = [];
  int _n = 0;

  RecordingGateway([this.script = const [], this.delay = Duration.zero]);

  @override
  Future<ChatSendVerdict> send(String conversationId, String text) async {
    if (delay > Duration.zero) await Future<void>.delayed(delay);
    texts.add(text);
    final i = _n++;
    if (i < script.length) return script[i];
    return const ChatSendSent();
  }
}

Future<void> _pumpDefault(WidgetTester tester) async {
  // No gateway injected — the composer default resolves ChatSendGateway
  // from DI (production registers the real SupabaseChatSendGateway in
  // injection.dart; this suite stubs the Mock fake into the container).
  sl.registerLazySingleton<ChatSendGateway>(() => MockChatSendGateway());
  await tester.pumpWidget(
    MaterialApp(
      locale: const Locale('en'),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: const Scaffold(
        body: Column(
          children: [
            Spacer(),
            MessageComposer(conversationId: 'c1'),
          ],
        ),
      ),
    ),
  );
}

Future<void> _pumpWithGateway(
  WidgetTester tester,
  ChatSendGateway gateway,
) async {
  await tester.pumpWidget(
    MaterialApp(
      locale: const Locale('en'),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: Scaffold(
        body: Column(
          children: [
            const Spacer(),
            MessageComposer(conversationId: 'c1', gateway: gateway),
          ],
        ),
      ),
    ),
  );
}

void main() {
  tearDown(() => sl.reset());

  testWidgets('renders the hint and an enabled send button', (tester) async {
    await _pumpWithGateway(tester, RecordingGateway());
    expect(find.text('Write a message…'), findsOneWidget);
    final button = tester.widget<IconButton>(find.byType(IconButton));
    expect(button.onPressed, isNotNull);
  });

  testWidgets('empty text: tap send is a no-op (gateway never called)', (
    tester,
  ) async {
    final gateway = RecordingGateway();
    await _pumpWithGateway(tester, gateway);
    await tester.tap(find.byType(IconButton));
    await tester.pump();
    expect(gateway.texts, isEmpty);
    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets('send flow: trimmed text reaches the gateway, field clears,'
      ' button disabled while sending', (tester) async {
    final gateway = RecordingGateway(
      const [],
      const Duration(milliseconds: 300),
    );
    await _pumpWithGateway(tester, gateway);

    await tester.enterText(find.byType(TextField), '  hi there  ');
    // Lesson (AGENTS.md §2): pump after enterText — the button's onPressed
    // closure is built from stale state until a frame flushes the rebuild.
    await tester.pump();
    await tester.tap(find.byType(IconButton));
    await tester.pump();

    // Sending: button disabled, nothing recorded yet (fake still in flight).
    var button = tester.widget<IconButton>(find.byType(IconButton));
    expect(button.onPressed, isNull);
    expect(gateway.texts, isEmpty);

    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(); // flush the deferred bloc 9 rebuild

    // Sent: text was trimmed, field cleared, button re-enabled.
    expect(gateway.texts, ['hi there']);
    button = tester.widget<IconButton>(find.byType(IconButton));
    expect(button.onPressed, isNotNull);
    expect(find.text('hi there'), findsNothing);
    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets('failed verdict surfaces the localized error SnackBar', (
    tester,
  ) async {
    final gateway = RecordingGateway([
      const ChatSendFailed(),
    ], const Duration(milliseconds: 300));
    await _pumpWithGateway(tester, gateway);

    await tester.enterText(find.byType(TextField), 'hello');
    await tester.pump();
    await tester.tap(find.byType(IconButton));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(); // flush the deferred bloc 9 rebuild + entrance

    expect(find.byType(SnackBar), findsOneWidget);
    expect(find.text('Message failed to send — try again'), findsOneWidget);
    expect(
      find.text('hello'),
      findsOneWidget,
      reason: 'a failed message stays in the field for retry',
    );
    final button = tester.widget<IconButton>(find.byType(IconButton));
    expect(button.onPressed, isNotNull, reason: 'error returns to idle');

    // Deterministic dismissal (no reliance on the 4s auto-hide timer) so
    // teardown has no pending timers or lingering SnackBar.
    tester
        .state<ScaffoldMessengerState>(find.byType(ScaffoldMessenger))
        .hideCurrentSnackBar();
    await tester.pump(); // exit begins
    await tester.pump(const Duration(seconds: 1)); // exit completes
    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets('default gateway (no injection) resolves via DI — registered '
      'Mock sends and clears', (tester) async {
    await _pumpDefault(tester);
    await tester.enterText(find.byType(TextField), 'demo');
    await tester.pump();
    await tester.tap(find.byType(IconButton));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('demo'), findsNothing);
    expect(find.byType(SnackBar), findsNothing);
  });

  test('l10n getters ship both languages', () {
    // Append-only check for the G4b groupChatSend* getters.
    expect(AppStrings('ar').groupChatSendHint, 'اكتب رسالة…');
    expect(AppStrings('en').groupChatSendHint, 'Write a message…');
    expect(AppStrings('ar').groupChatSendTooltip, 'إرسال');
    expect(AppStrings('en').groupChatSendTooltip, 'Send');
    expect(
      AppStrings('ar').groupChatSendError,
      'تعذّر إرسال الرسالة — جرب تاني',
    );
    expect(
      AppStrings('en').groupChatSendError,
      'Message failed to send — try again',
    );
  });
}
