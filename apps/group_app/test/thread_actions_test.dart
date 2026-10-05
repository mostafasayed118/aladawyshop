import 'dart:async';

import 'package:adawy_l10n/l10n_x.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:group_app/features/auth/data/staff_directory_repository.dart';
import 'package:group_app/features/chat/data/chat_cache.dart';
import 'package:group_app/features/chat/data/chat_database.dart';
import 'package:group_app/features/chat/data/chat_models.dart';
import 'package:group_app/features/chat/presentation/cubit/chat_inbox_cubit.dart';
import 'package:group_app/features/chat/presentation/cubit/thread_actions_cubit.dart';
import 'package:group_app/features/chat/presentation/widgets/conversation_tile.dart';
import 'package:group_app/features/chat/presentation/widgets/staff_queue_view.dart';
import 'package:group_app/injection.dart';

import 'fakes/mock_thread_actions_gateway.dart';

/// Immediate scripted gateway for cubit tests (no 300ms wait) — records
/// every call it receives, shared script across both verbs.
class ScriptedGateway implements ThreadActionsGateway {
  final List<ThreadActionsVerdict> script;
  final Object? throwOnCall;
  final List<String> assigned = [];
  final List<String> closed = [];
  int _n = 0;

  ScriptedGateway([this.script = const [], this.throwOnCall]);

  @override
  Future<ThreadActionsVerdict> assignToMe(String conversationId) async {
    assigned.add(conversationId);
    return _step();
  }

  @override
  Future<ThreadActionsVerdict> closeThread(String conversationId) async {
    closed.add(conversationId);
    return _step();
  }

  Future<ThreadActionsVerdict> _step() async {
    final i = _n++;
    if (throwOnCall is int && throwOnCall == i) throw StateError('boom');
    if (i < script.length) return script[i];
    return const ThreadActionsSent();
  }
}

/// Bloc 9 delivers state changes on a later turn — the captured stream
/// emissions are only complete after the event queue drains.
Future<void> _drain() => pumpEventQueue();

/// Holds the in-flight assign open so a test can observe the working state
/// and fire a concurrent action.
class HeldGateway implements ThreadActionsGateway {
  final List<String> calls = [];
  final completer = Completer<ThreadActionsVerdict>();

  @override
  Future<ThreadActionsVerdict> assignToMe(String conversationId) {
    calls.add(conversationId);
    return completer.future;
  }

  @override
  Future<ThreadActionsVerdict> closeThread(String conversationId) async =>
      const ThreadActionsSent();
}

/// Recording gateway with an artificial round-trip delay — lets widget
/// tests observe the working state before the verdict lands.
class RecordingGateway implements ThreadActionsGateway {
  final List<ThreadActionsVerdict> script;
  final Duration delay;
  final List<String> assigned = [];
  final List<String> closed = [];
  int _n = 0;

  RecordingGateway([this.script = const [], this.delay = Duration.zero]);

  @override
  Future<ThreadActionsVerdict> assignToMe(String conversationId) async {
    await Future<void>.delayed(delay);
    assigned.add(conversationId);
    return _step();
  }

  @override
  Future<ThreadActionsVerdict> closeThread(String conversationId) async {
    await Future<void>.delayed(delay);
    closed.add(conversationId);
    return _step();
  }

  Future<ThreadActionsVerdict> _step() async {
    final i = _n++;
    if (i < script.length) return script[i];
    return const ThreadActionsSent();
  }
}

ConversationEntity _conversation({String id = 'c1'}) => ConversationEntity(
  id: id,
  companyId: 'group',
  customerId: 'cust-1',
  status: 'queued',
  mode: 'ai',
  createdAt: 1000,
  updatedAt: 1000,
);

const _assignLabel = 'Assign to me';
const _closeLabel = 'Close thread';
const _doneMessage = 'Done — queue refreshed';
const _errorMessage = 'Action failed — try again';

Future<ChatInboxCubit> _pumpQueueView(
  WidgetTester tester, {
  required ChatCache cache,
  ThreadActionsGateway? gateway,
  Locale locale = const Locale('en'),
}) async {
  final inbox = ChatInboxCubit(cache);
  if (gateway == null) {
    // No gateway injected — the queue view default resolves
    // ThreadActionsGateway from DI (production registers the real
    // SupabaseThreadActionsGateway in injection.dart; this suite stubs the
    // Mock fake into the container).
    sl.registerLazySingleton<ThreadActionsGateway>(
      () => MockThreadActionsGateway(),
    );
  }
  // TALL viewport lesson (list tests): default test surface is too short —
  // pump with 1200px height so every tile + action row is built and
  // hittable.
  await tester.binding.setSurfaceSize(const Size(800, 1200));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    MaterialApp(
      locale: locale,
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: BlocProvider<ChatInboxCubit>.value(
        value: inbox,
        child: Scaffold(
          body: BlocBuilder<ChatInboxCubit, ChatInboxState>(
            builder: (context, state) => StaffQueueView(
              conversations: state.conversations,
              userId: 'staff-1',
              role: GroupRole.manager,
              gateway: gateway,
            ),
          ),
        ),
      ),
    ),
  );
  await inbox.load();
  await tester.pump();
  return inbox;
}

/// Deterministic dismissal (no reliance on the 4s auto-hide timer) so
/// teardown has no pending timers or lingering SnackBar.
Future<void> _dismissSnackBar(WidgetTester tester) async {
  tester
      .state<ScaffoldMessengerState>(find.byType(ScaffoldMessenger))
      .hideCurrentSnackBar();
  await tester.pump(); // exit begins
  await tester.pump(const Duration(seconds: 1)); // exit completes
}

void main() {
  late ChatDatabase db;
  late ChatCache cache;

  setUp(() {
    db = ChatDatabase(NativeDatabase.memory());
    cache = ChatCache(db);
  });

  tearDown(() => db.close());
  tearDown(() => sl.reset());

  group('ThreadActionsCubit', () {
    test('initial state is idle', () {
      final cubit = ThreadActionsCubit(ScriptedGateway());
      expect(cubit.state.status, ThreadActionsStatus.idle);
      expect(cubit.state.kind, isNull);
      return cubit.close();
    });

    test('assign success: idle -> working(assign) -> done(assign)', () async {
      final gateway = ScriptedGateway();
      final cubit = ThreadActionsCubit(gateway);
      final statuses = <ThreadActionsStatus>[];
      final kinds = <ThreadActionKind?>[];
      final sub = cubit.stream.listen((s) {
        statuses.add(s.status);
        kinds.add(s.kind);
      });

      await cubit.assignToMe('c1');
      await _drain();

      expect(statuses, [ThreadActionsStatus.working, ThreadActionsStatus.done]);
      expect(kinds, [ThreadActionKind.assign, ThreadActionKind.assign]);
      expect(gateway.assigned, ['c1']);
      expect(cubit.state.status, ThreadActionsStatus.done);
      await sub.cancel();
      await cubit.close();
    });

    test(
      'close success: done carries the close kind, gateway recorded',
      () async {
        final gateway = ScriptedGateway();
        final cubit = ThreadActionsCubit(gateway);
        final statuses = <ThreadActionsStatus>[];
        final kinds = <ThreadActionKind?>[];
        final sub = cubit.stream.listen((s) {
          statuses.add(s.status);
          kinds.add(s.kind);
        });

        await cubit.closeThread('c2');
        await _drain();

        expect(statuses, [
          ThreadActionsStatus.working,
          ThreadActionsStatus.done,
        ]);
        expect(kinds, [ThreadActionKind.close, ThreadActionKind.close]);
        expect(gateway.closed, ['c2']);
        await sub.cancel();
        await cubit.close();
      },
    );

    test('failed verdict: idle -> working -> error (kind preserved)', () async {
      final cubit = ThreadActionsCubit(
        ScriptedGateway([const ThreadActionsFailed()]),
      );
      final statuses = <ThreadActionsStatus>[];
      final sub = cubit.stream.listen((s) => statuses.add(s.status));

      await cubit.assignToMe('c1');
      await _drain();

      expect(statuses, [
        ThreadActionsStatus.working,
        ThreadActionsStatus.failure,
      ]);
      expect(cubit.state.kind, ThreadActionKind.assign);
      await sub.cancel();
      await cubit.close();
    });

    test('gateway throw collapses to error (no crash)', () async {
      final cubit = ThreadActionsCubit(ScriptedGateway(const [], 0));
      final statuses = <ThreadActionsStatus>[];
      final sub = cubit.stream.listen((s) => statuses.add(s.status));

      await cubit.closeThread('c1');
      await _drain();

      expect(statuses, [
        ThreadActionsStatus.working,
        ThreadActionsStatus.failure,
      ]);
      await sub.cancel();
      await cubit.close();
    });

    test(
      'single in-flight guard across both verbs (one gateway call)',
      () async {
        final gateway = HeldGateway();
        final cubit = ThreadActionsCubit(gateway);

        final first = cubit.assignToMe('c1');
        final second = cubit.closeThread('c1');
        expect(cubit.state.status, ThreadActionsStatus.working);
        expect(cubit.state.kind, ThreadActionKind.assign);

        gateway.completer.complete(const ThreadActionsSent());
        await Future.wait([first, second]);

        expect(gateway.calls, hasLength(1));
        expect(cubit.state.status, ThreadActionsStatus.done);
        await cubit.close();
      },
    );

    test('reset returns done/error to idle', () async {
      final cubit = ThreadActionsCubit(
        ScriptedGateway([const ThreadActionsFailed()]),
      );
      await cubit.assignToMe('c1');
      expect(cubit.state.status, ThreadActionsStatus.failure);

      cubit.reset();
      expect(cubit.state.status, ThreadActionsStatus.idle);
      expect(cubit.state.kind, isNull);
      await cubit.close();
    });
  });

  group('MockThreadActionsGateway', () {
    test('default verdict is sent for both verbs', () async {
      final gateway = MockThreadActionsGateway();
      expect(await gateway.assignToMe('c1'), isA<ThreadActionsSent>());
      expect(await gateway.closeThread('c1'), isA<ThreadActionsSent>());
    });

    test(
      'queued verdicts are returned in order, then sent by default',
      () async {
        final gateway = MockThreadActionsGateway(
          verdicts: [const ThreadActionsFailed(), const ThreadActionsSent()],
        );
        expect(await gateway.assignToMe('a'), isA<ThreadActionsFailed>());
        expect(await gateway.closeThread('b'), isA<ThreadActionsSent>());
        expect(await gateway.assignToMe('c'), isA<ThreadActionsSent>());
      },
    );

    test('simulates the 300ms round-trip', () async {
      final gateway = MockThreadActionsGateway();
      final start = DateTime.now();
      await gateway.assignToMe('c1');
      expect(
        DateTime.now().difference(start),
        greaterThanOrEqualTo(const Duration(milliseconds: 300)),
      );
    });
  });

  group('StaffQueueView action buttons', () {
    testWidgets('renders assign + close affordances on a queued tile (EN)', (
      tester,
    ) async {
      await cache.upsertConversation(_conversation(id: 'c1'));
      await _pumpQueueView(tester, cache: cache, gateway: RecordingGateway());

      expect(find.text(_assignLabel), findsOneWidget);
      expect(find.text(_closeLabel), findsOneWidget);
      expect(find.byType(SnackBar), findsNothing);

      // Untapped gateway: reset back to idle leaves both enabled.
      final buttons = tester
          .widgetList<TextButton>(find.byType(TextButton))
          .toList();
      expect(buttons, hasLength(2));
      expect(buttons.every((b) => b.onPressed != null), isTrue);
    });

    testWidgets('assign success: localized done SnackBar + inbox refresh '
        'surfaces the cache row added mid-test', (tester) async {
      await cache.upsertConversation(_conversation(id: 'c1'));
      final gateway = RecordingGateway(
        const [],
        const Duration(milliseconds: 300),
      );
      final inbox = await _pumpQueueView(
        tester,
        cache: cache,
        gateway: gateway,
      );
      // Present in the cache only — the view must not show it until a
      // refresh re-reads. UX3b: the tile no longer renders the raw UUID —
      // row identity is read widget-level.
      await cache.upsertConversation(_conversation(id: 'c2'));
      expect(
        tester
            .widgetList<ConversationTile>(find.byType(ConversationTile))
            .map((t) => t.conversation.id),
        isNot(contains('c2')),
      );

      await tester.tap(find.text(_assignLabel));
      await tester.pump(); // working rebuild (gateway still in flight)
      expect(gateway.assigned, isEmpty);

      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(); // flush the deferred bloc 9 rebuild
      // The unawaited refresh completes on microtasks (NativeDatabase is
      // in-process) — NOT pumpEventQueue: that helper belongs to plain
      // test() blocks and wedges the FakeAsync zone inside testWidgets.
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pump(); // rebuild from the refreshed inbox state

      expect(find.text(_doneMessage), findsOneWidget);
      expect(gateway.assigned, ['c1']);
      expect(
        tester
            .widgetList<ConversationTile>(find.byType(ConversationTile))
            .map((t) => t.conversation.id),
        contains('c2'),
      );
      expect(
        inbox.state.conversations.map((c) => c.id),
        containsAll(['c1', 'c2']),
      );
      await _dismissSnackBar(tester);
    });

    testWidgets('failed verdict: localized error SnackBar, no refresh, '
        'buttons re-enabled after reset', (tester) async {
      await cache.upsertConversation(_conversation(id: 'c1'));
      final gateway = RecordingGateway([
        const ThreadActionsFailed(),
      ], const Duration(milliseconds: 300));
      await _pumpQueueView(tester, cache: cache, gateway: gateway);
      // Present in the cache only — a refresh would surface it; the failed
      // action must not trigger one.
      await cache.upsertConversation(_conversation(id: 'c2'));

      await tester.tap(find.text(_closeLabel));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(); // deferred rebuild + snackbar entrance

      expect(find.text(_errorMessage), findsOneWidget);
      expect(gateway.closed, ['c1']);
      // The failed action never refreshes: the hidden row stays hidden
      // (UX3b: identity read widget-level, not via the retired UUID text).
      expect(
        tester
            .widgetList<ConversationTile>(find.byType(ConversationTile))
            .map((t) => t.conversation.id),
        isNot(contains('c2')),
      );
      final buttons = tester
          .widgetList<TextButton>(find.byType(TextButton))
          .toList();
      expect(buttons.every((b) => b.onPressed != null), isTrue);
      await _dismissSnackBar(tester);
    });

    testWidgets('AR locale: Arabic labels + Arabic error SnackBar', (
      tester,
    ) async {
      await cache.upsertConversation(_conversation(id: 'c1'));
      final gateway = RecordingGateway([
        const ThreadActionsFailed(),
      ], const Duration(milliseconds: 300));
      await _pumpQueueView(
        tester,
        cache: cache,
        gateway: gateway,
        locale: const Locale('ar'),
      );

      expect(find.text('أسندها إليّ'), findsOneWidget);
      expect(find.text('إغلاق المحادثة'), findsOneWidget);

      await tester.tap(find.text('إغلاق المحادثة'));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump();

      expect(find.text('تعذّر تنفيذ الإجراء — جرب تاني'), findsOneWidget);
      await _dismissSnackBar(tester);
    });

    testWidgets('default gateway (no injection) resolves via DI — registered '
        'Mock sends with the done SnackBar', (tester) async {
      await cache.upsertConversation(_conversation(id: 'c1'));
      await _pumpQueueView(tester, cache: cache);

      await tester.tap(find.text(_assignLabel));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump();

      expect(find.text(_doneMessage), findsOneWidget);
      expect(find.text(_errorMessage), findsNothing);
      await _dismissSnackBar(tester);
    });
  });

  test('l10n getters ship both languages', () {
    // Append-only check for the G4b staff-action getters.
    expect(AppStrings('en').groupChatAssignToMe, 'Assign to me');
    expect(AppStrings('ar').groupChatAssignToMe, 'أسندها إليّ');
    expect(AppStrings('en').groupChatCloseThread, 'Close thread');
    expect(AppStrings('ar').groupChatCloseThread, 'إغلاق المحادثة');
    expect(AppStrings('en').groupChatStaffActionDone, 'Done — queue refreshed');
    expect(
      AppStrings('ar').groupChatStaffActionDone,
      'تم التنفيذ — حدّثنا القائمة',
    );
    expect(
      AppStrings('en').groupChatStaffActionError,
      'Action failed — try again',
    );
    expect(
      AppStrings('ar').groupChatStaffActionError,
      'تعذّر تنفيذ الإجراء — جرب تاني',
    );
  });
}
