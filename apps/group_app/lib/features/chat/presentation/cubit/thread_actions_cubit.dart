import 'package:flutter_bloc/flutter_bloc.dart';

import 'thread_actions_state.dart';

export 'thread_actions_state.dart';

/// One staff action's outcome. The real transport (SupabaseThreadActionsGateway
/// in thread_actions_transport.dart) returns it from the RLS-guarded
/// PostgREST update on conversations (server-side `conversations_staff_update`);
/// the MockThreadActionsGateway fake (test/fakes/) scripts it for tests.
/// Mirror of the ChatSendGateway boundary (G4b-CLIENT).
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
/// thread_actions_transport.dart (SupabaseThreadActionsGateway, DI as the
/// queue view's default) — no network lives here.
abstract class ThreadActionsGateway {
  Future<ThreadActionsVerdict> assignToMe(String conversationId);
  Future<ThreadActionsVerdict> closeThread(String conversationId);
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
    emit(state.copyWith(status: ThreadActionsStatus.working, kind: kind));
    try {
      final verdict = await call();
      if (isClosed) return;
      emit(
        state.copyWith(
          status: verdict is ThreadActionsSent
              ? ThreadActionsStatus.done
              : ThreadActionsStatus.failure,
        ),
      );
    } catch (_) {
      // Any transport throw collapses into the single failure state — the UI
      // surfaces one generic message (groupChatStaffActionError), never
      // internals.
      if (isClosed) return;
      emit(state.copyWith(status: ThreadActionsStatus.failure));
    }
  }

  /// Consumed by the UI after surfacing done/error, so the next action
  /// starts from a clean idle state.
  void reset() => emit(const ThreadActionsState());
}
