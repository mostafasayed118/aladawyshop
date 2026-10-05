import 'package:equatable/equatable.dart';

/// Which action a state belongs to — one cubit serves both buttons (the
/// queue tiles mount it per row), so the UI needs to know WHICH action is
/// working to spin the right button.
enum ThreadActionKind { assign, close }

enum ThreadActionsStatus { idle, working, done, failure }

class ThreadActionsState extends Equatable {
  final ThreadActionsStatus status;

  /// The action this status refers to (set from [ThreadActionsStatus.working]
  /// onwards; the kind a done/error belongs to).
  final ThreadActionKind? kind;

  const ThreadActionsState({this.status = ThreadActionsStatus.idle, this.kind});

  ThreadActionsState copyWith({
    ThreadActionsStatus? status,
    ThreadActionKind? kind,
  }) => ThreadActionsState(
    status: status ?? this.status,
    kind: kind ?? this.kind,
  );

  @override
  List<Object?> get props => [status, kind];
}
