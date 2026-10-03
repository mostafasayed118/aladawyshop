import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../auth/data/chat_auth_boundary.dart';
import '../../../auth/presentation/cubit/chat_auth_cubit.dart';
import '../../../auth/presentation/cubit/staff_directory_cubit.dart';
import '../../data/realtime/chat_realtime_service.dart';

/// What the session controller last did to the realtime service. Not
/// consumed by the UI — the pages render from ChatAuth/StaffDirectory —
/// it exists so the lifecycle is observable in tests and future views.
class ChatSessionState extends Equatable {
  final bool customerFeedActive;
  final bool staffFeedActive;

  const ChatSessionState({this.customerFeedActive = false, this.staffFeedActive = false});

  const ChatSessionState.initial() : this();

  ChatSessionState copyWith({bool? customerFeedActive, bool? staffFeedActive}) =>
      ChatSessionState(
        customerFeedActive: customerFeedActive ?? this.customerFeedActive,
        staffFeedActive: staffFeedActive ?? this.staffFeedActive,
      );

  @override
  List<Object?> get props => [customerFeedActive, staffFeedActive];
}

/// Owns the realtime lifecycle (G4-HARDEN): the chat page's State only
/// sends intents — [startForCustomer] / [startForStaff] / [stop] (sign-out
/// AND page-dispose) — while this controller resolves the access token via
/// the [ChatAuthBoundary] seam and drives [ChatRealtimeService].
///
/// The PACK-GROUP-VERIFY race guards are preserved verbatim: the token
/// fetch awaits, then the auth/staff states are re-read — a sign-out that
/// landed mid-fetch never resurrects a subscription on a stale JWT.
/// Start delegation is 1:1 with the pre-extraction page behavior (the
/// service is idempotent; repeated intents delegate exactly as repeated
/// emissions used to).
class ChatSessionController extends Cubit<ChatSessionState> {
  final ChatRealtimeService service;
  final ChatAuthBoundary boundary;
  final ChatAuthCubit auth;
  final StaffDirectoryCubit staffDirectory;

  ChatSessionController({
    required this.service,
    required this.boundary,
    required this.auth,
    required this.staffDirectory,
  }) : super(const ChatSessionState.initial());

  /// Intent: the signed-in customer's conversation feed.
  Future<void> startForCustomer(ChatIdentity identity) async {
    final token = await boundary.accessToken();
    // RACE GUARD (PACK-GROUP-VERIFY): a sign-out that landed during the
    // token fetch must not resurrect a subscription on a stale JWT.
    final current = auth.state;
    if (current.status == ChatAuthStatus.signedOut ||
        current.status == ChatAuthStatus.unknown ||
        current.identity == null) {
      return;
    }
    if (token == null || token.isEmpty) return;
    await service.startForCustomer(
      customerId: identity.userId,
      accessToken: token,
    );
    if (isClosed) return;
    emit(state.copyWith(customerFeedActive: true));
  }

  /// Intent: the staff conversation feed (starts only once the staff
  /// directory confirms the role; the service is idempotent, so repeated
  /// readiness intents never re-subscribe).
  Future<void> startForStaff() async {
    final token = await boundary.accessToken();
    final authed = auth.state;
    final staff = staffDirectory.state;
    if (authed.status == ChatAuthStatus.signedOut ||
        authed.status == ChatAuthStatus.unknown ||
        authed.identity == null) {
      return;
    }
    if (staff.status != StaffDirectoryStatus.ready || !staff.isStaff) return;
    if (token == null || token.isEmpty) return;
    await service.startForStaff(accessToken: token);
    if (isClosed) return;
    emit(state.copyWith(staffFeedActive: true));
  }

  /// Intent: tear the realtime session down (sign-out listener AND the
  /// page State's dispose). Restart-safe — a later start intent re-subscribes.
  Future<void> stop() async {
    await service.stop();
    if (isClosed) return;
    emit(const ChatSessionState.initial());
  }
}
