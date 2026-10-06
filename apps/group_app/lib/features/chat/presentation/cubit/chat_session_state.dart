import 'package:equatable/equatable.dart';

/// What the session controller last did to the realtime service. Not
/// consumed by the UI — the pages render from ChatAuth/StaffDirectory —
/// it exists so the lifecycle is observable in tests and future views.
class ChatSessionState extends Equatable {
  final bool customerFeedActive;
  final bool staffFeedActive;

  const ChatSessionState({
    this.customerFeedActive = false,
    this.staffFeedActive = false,
  });

  const ChatSessionState.initial() : this();

  ChatSessionState copyWith({
    bool? customerFeedActive,
    bool? staffFeedActive,
  }) => ChatSessionState(
    customerFeedActive: customerFeedActive ?? this.customerFeedActive,
    staffFeedActive: staffFeedActive ?? this.staffFeedActive,
  );

  @override
  List<Object?> get props => [customerFeedActive, staffFeedActive];
}
