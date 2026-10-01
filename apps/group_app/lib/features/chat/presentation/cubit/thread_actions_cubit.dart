import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// One staff action's outcome. The real transport ([SupabaseThreadActionsGateway]
/// in thread_actions_transport.dart) returns it from the RLS-guarded
/// PostgREST update on conversations (server-side `conversations_staff_update`);
/// [MockThreadActionsGateway] scripts it for tests. Mirror of the
/// ChatSendGateway boundary (G4b-CLIENT).
sealed class ThreadActionsVerdict {
  const ThreadActionsVerdict();
}

class ThreadActionsSent extends ThreadActionsVerdict {
  const ThreadActionsSent();
}

class ThreadActionsFailed extends ThreadActionsVerdict {
  const ThreadActionsFailed();
}

/// Transport boundary for staff actions on one conversation. The real
/// implementation (RLS-guarded PostgREST update) lives in
/// thread_actions_transport.dart ([SupabaseThreadActionsGateway], DI as the
/// queue view's default) — no network lives here.
abstract class ThreadActionsGateway {
  Future<ThreadActionsVerdict> assignToMe(String conversationId);
  Future<ThreadActionsVerdict> closeThread(String conversationId);
}

/// Test-only fake: simulates the network round-trip (300ms) and returns
/// the VERDICTS QUEUED at construction, in order (default: always sent).
/// The real gateway ([SupabaseThreadActionsGateway]) implements
/// [ThreadActionsGateway] directly and is the queue view's default — the
/// Mock drops in via the same gateway param in tests.
class MockThreadActionsGateway implements ThreadActionsGateway {
  final List<ThreadActionsVerdict> verdicts;
  int _cursor = 0;

  MockThreadActionsGateway({this.verdicts = const []});

  @override
  Future<ThreadActionsVerdict> assignToMe(String conversationId) => _next();

  @override
  Future<ThreadActionsVerdict> closeThread(String conversationId) => _next();

  Future<ThreadActionsVerdict> _next() async {
    await Future<void>.delayed(const Duration(milliseconds: 300));
    if (_cursor < verdicts.length) return verdicts[_cursor++];
    return const ThreadActionsSent();
  }
}

/// Which action a state belongs to — one cubit serves both buttons (the
/// queue tiles mount it per row), so the UI needs to know WHICH action is
/// working to spin the right button.
enum ThreadActionKind { assign, close }

enum ThreadActionsStatus { idle, working, done, error }

class ThreadActionsState extends Equatable {
  final ThreadActionsStatus status;

  /// The action this status refers to (set from [ThreadActionsStatus.working]
  /// onwards; the kind a done/error belongs to).
  final ThreadActionKind? kind;

  const ThreadActionsState({
    this.status = ThreadActionsStatus.idle,
    this.kind,
  });

  ThreadActionsState copyWith({
    ThreadActionsStatus? status,
    ThreadActionKind? kind,
  }) =>
      ThreadActionsState(
        status: status ?? this.status,
        kind: kind ?? this.kind,
      );

  @override
  List<Object?> get props => [status, kind];
}

/// Staff actions on one conversation (G4b): idle -> working -> done/error.
/// ONE in-flight action at a time across both verbs — the
/// server-side flow (queued -> assigned -> closed) is sequential and the
/// RLS-guarded update must not race concurrent taps.
class ThreadActionsCubit extends Cubit<ThreadActionsState> {
  final ThreadActionsGateway _gateway;

  ThreadActionsCubit(this._gateway) : super(const ThreadActionsState());

  Future<void> assignToMe(String conversationId) =>
      _run(ThreadActionKind.assign, () => _gateway.assignToMe(conversationId));

  Future<void> closeThread(String conversationId) =>
      _run(ThreadActionKind.close, () => _gateway.closeThread(conversationId));

  Future<void> _run(
    ThreadActionKind kind,
    Future<ThreadActionsVerdict> Function() call,
  ) async {
    // Single in-flight guard: a second call (either verb) while one action
    // is working is ignored.
    if (state.status == ThreadActionsStatus.working) return;
    emit(ThreadActionsState(status: ThreadActionsStatus.working, kind: kind));
    try {
      final verdict = await call();
      if (isClosed) return;
      emit(
        ThreadActionsState(
          status: verdict is ThreadActionsSent
              ? ThreadActionsStatus.done
              : ThreadActionsStatus.error,
          kind: kind,
        ),
      );
    } catch (_) {
      // Any transport throw collapses into the single error state — the UI
      // surfaces one generic message (groupChatStaffActionError), never
      // internals.
      if (isClosed) return;
      emit(ThreadActionsState(status: ThreadActionsStatus.error, kind: kind));
    }
  }

  /// Consumed by the UI after surfacing done/error, so the next action
  /// starts from a clean idle state.
  void reset() => emit(const ThreadActionsState());
}
