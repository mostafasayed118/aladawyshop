import 'package:adawy_auth/adawy_auth.dart' show AuthFailure, SignUpOutcome;
import 'package:dartz/dartz.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:group_app/features/auth/data/chat_auth_boundary.dart';
import 'package:group_app/features/auth/data/chat_auth_gateway.dart';
import 'package:group_app/features/auth/data/staff_directory_repository.dart';
import 'package:group_app/features/auth/presentation/cubit/chat_auth_cubit.dart';
import 'package:group_app/features/auth/presentation/cubit/staff_directory_cubit.dart';
import 'package:group_app/features/chat/data/chat_cache.dart';
import 'package:group_app/features/chat/data/chat_database.dart';
import 'package:group_app/features/chat/data/realtime/chat_realtime_service.dart';
import 'package:group_app/features/chat/data/realtime/chat_realtime_socket.dart';
import 'package:group_app/features/chat/presentation/cubit/chat_session_controller.dart';

/// G4-HARDEN: the realtime lifecycle cubit. The page State only sends
/// intents — these tests pin the controller's contract: one intent → one
/// service start (start-once), stop intent → one teardown, the
/// PACK-GROUP-VERIFY race guards hold, and the state flags track the feeds.

/// Recording socket: proves start-once at the REAL service level (repeated
/// intents never re-subscribe — the service's own idempotency, driven by
/// the controller's 1:1 delegation).
class _RecordingSocket implements ChatRealtimeSocket {
  final List<String?> authTokens = [];
  final List<String> subscribedTopics = [];

  @override
  Future<void> setAuth(String? token) async => authTokens.add(token);

  @override
  ChatRealtimeSubscription subscribeMessages({
    required String conversationId,
    required void Function(Map<String, dynamic> newRow) onChange,
  }) {
    subscribedTopics.add('messages:$conversationId');
    return _FakeSubscription();
  }

  @override
  ChatRealtimeSubscription subscribeCustomerConversations({
    required String customerId,
    required void Function(Map<String, dynamic> newRow) onChange,
  }) {
    subscribedTopics.add('conversations:$customerId');
    return _FakeSubscription();
  }

  @override
  ChatRealtimeSubscription subscribeStaffConversations({
    required void Function(Map<String, dynamic> newRow) onChange,
  }) {
    subscribedTopics.add('conversations:staff');
    return _FakeSubscription();
  }

  @override
  Future<void> close() async {}
}

class _NoopSocket implements ChatRealtimeSocket {
  @override
  Future<void> setAuth(String? token) async {}

  @override
  ChatRealtimeSubscription subscribeMessages({
    required String conversationId,
    required void Function(Map<String, dynamic> newRow) onChange,
  }) => _FakeSubscription();

  @override
  ChatRealtimeSubscription subscribeCustomerConversations({
    required String customerId,
    required void Function(Map<String, dynamic> newRow) onChange,
  }) => _FakeSubscription();

  @override
  ChatRealtimeSubscription subscribeStaffConversations({
    required void Function(Map<String, dynamic> newRow) onChange,
  }) => _FakeSubscription();

  @override
  Future<void> close() async {}
}

class _FakeSubscription implements ChatRealtimeSubscription {
  @override
  Future<void> cancel() async {}
}

/// Recording fake: every lifecycle call lands in [calls].
class _RecordingService extends ChatRealtimeService {
  final List<String> calls = [];

  _RecordingService()
    : super(
        socket: _NoopSocket(),
        cache: ChatCache(ChatDatabase(NativeDatabase.memory())),
      );

  @override
  Future<void> startForCustomer({
    required String customerId,
    required String accessToken,
  }) async {
    calls.add('customer:$customerId:$accessToken');
  }

  @override
  Future<void> startForStaff({required String accessToken}) async {
    calls.add('staff:$accessToken');
  }

  @override
  Future<void> stop() async {
    calls.add('stop');
  }
}

class _StubGateway implements ChatAuthGateway {
  final ChatIdentity? identity;
  _StubGateway(this.identity);

  @override
  Future<Either<AuthFailure, ChatIdentity?>> login({
    required String email,
    required String password,
  }) => throw UnimplementedError();

  @override
  Future<Either<AuthFailure, SignUpOutcome>> signUp({
    required String email,
    required String password,
    required String displayName,
  }) => throw UnimplementedError();

  @override
  Future<ChatIdentity?> restore() async => identity;

  @override
  Future<void> signOut() async {}

  @override
  Future<String?> accessToken() async => 'jwt-cust';
}

class _TokenBoundary implements ChatAuthBoundary {
  final String? token;
  _TokenBoundary(this.token);

  @override
  Future<String?> accessToken() async => token;

  @override
  Future<ChatIdentity?> identity() async => null;

  @override
  Future<ChatIdentity?> restore() async => null;

  @override
  Future<void> signOut() async {}
}

ChatIdentity get _identity => const ChatIdentity(
  userId: 'cust-1',
  email: 'cust@adawy.com',
  displayName: 'Cust',
);

Future<ChatAuthCubit> _signedInAuth(ChatIdentity? identity) async {
  final cubit = ChatAuthCubit(_StubGateway(identity));
  await cubit.bootstrap();
  return cubit;
}

void main() {
  test('customer intent resolves the token and starts the feed once', () async {
    final service = _RecordingService();
    final auth = await _signedInAuth(_identity);
    final controller = ChatSessionController(
      service: service,
      boundary: _TokenBoundary('jwt-1'),
      auth: auth,
      staffDirectory: StaffDirectoryCubit(_FakeStaffRepo()),
    );

    await controller.startForCustomer(_identity);

    expect(service.calls, ['customer:cust-1:jwt-1']);
    expect(controller.state.customerFeedActive, isTrue);
    await controller.close();
  });

  test(
    '1:1 delegation: every intent maps to exactly one service call',
    () async {
      final service = _RecordingService();
      final auth = await _signedInAuth(_identity);
      final staff = StaffDirectoryCubit(_FakeStaffRepo(role: GroupRole.admin));
      await staff.load();
      final controller = ChatSessionController(
        service: service,
        boundary: _TokenBoundary('jwt-1'),
        auth: auth,
        staffDirectory: staff,
      );

      await controller.startForCustomer(_identity);
      await controller.startForStaff();
      await controller.startForStaff(); // staff directory re-emitted readiness

      // The controller never duplicates a call WITHIN one intent (a leaked
      // timer/listener double-fire would show up here); repeated intents
      // delegate 1:1 exactly as the pre-extraction page emissions did.
      expect(
        service.calls.where((c) => c.startsWith('customer:')),
        hasLength(1),
      );
      expect(service.calls.where((c) => c.startsWith('staff:')), hasLength(2));
      expect(controller.state.customerFeedActive, isTrue);
      expect(controller.state.staffFeedActive, isTrue);
      await controller.close();
    },
  );

  test(
    'start-once at the REAL service level: repeated intents never re-subscribe',
    () async {
      final socket = _RecordingSocket();
      final auth = await _signedInAuth(_identity);
      final staff = StaffDirectoryCubit(_FakeStaffRepo(role: GroupRole.admin));
      await staff.load();
      final controller = ChatSessionController(
        service: ChatRealtimeService(
          socket: socket,
          cache: ChatCache(ChatDatabase(NativeDatabase.memory())),
        ),
        boundary: _TokenBoundary('jwt-1'),
        auth: auth,
        staffDirectory: staff,
      );

      await controller.startForCustomer(_identity);
      await controller.startForStaff();
      await controller.startForStaff(); // idempotent readiness emission

      expect(socket.subscribedTopics, [
        'conversations:cust-1',
        'conversations:staff',
      ]);

      await controller.stop();
      expect(socket.authTokens.last, isNull); // teardown unauths the socket
      await controller.close();
    },
  );

  test(
    'stop intent tears the session down exactly once and resets state',
    () async {
      final service = _RecordingService();
      final auth = await _signedInAuth(_identity);
      final controller = ChatSessionController(
        service: service,
        boundary: _TokenBoundary('jwt-1'),
        auth: auth,
        staffDirectory: StaffDirectoryCubit(_FakeStaffRepo()),
      );
      await controller.startForCustomer(_identity);

      await controller.stop();

      expect(service.calls, ['customer:cust-1:jwt-1', 'stop']);
      expect(controller.state.customerFeedActive, isFalse);
      expect(controller.state.staffFeedActive, isFalse);
      await controller.close();
    },
  );

  test(
    'RACE GUARD: signed-out at guard time → no start on a stale JWT',
    () async {
      final service = _RecordingService();
      final auth = await _signedInAuth(null); // signedOut
      final controller = ChatSessionController(
        service: service,
        boundary: _TokenBoundary('stale-jwt'),
        auth: auth,
        staffDirectory: StaffDirectoryCubit(_FakeStaffRepo()),
      );

      await controller.startForCustomer(_identity);
      await controller.startForStaff();

      expect(service.calls, isEmpty);
      await controller.close();
    },
  );

  test(
    'staff intent without a confirmed role never starts the staff feed',
    () async {
      final service = _RecordingService();
      final auth = await _signedInAuth(_identity);
      final controller = ChatSessionController(
        service: service,
        boundary: _TokenBoundary('jwt-1'),
        auth: auth,
        staffDirectory: StaffDirectoryCubit(
          _FakeStaffRepo(role: GroupRole.viewer),
        ),
      );

      await controller.startForStaff();

      expect(service.calls, isEmpty);
      await controller.close();
    },
  );

  test('empty token → no start (service never sees an empty JWT)', () async {
    final service = _RecordingService();
    final auth = await _signedInAuth(_identity);
    final controller = ChatSessionController(
      service: service,
      boundary: _TokenBoundary(''),
      auth: auth,
      staffDirectory: StaffDirectoryCubit(
        _FakeStaffRepo(role: GroupRole.admin),
      ),
    );

    await controller.startForCustomer(_identity);
    await controller.startForStaff();

    expect(service.calls, isEmpty);
    await controller.close();
  });
}

class _FakeStaffRepo implements StaffDirectoryRepository {
  final GroupRole? role;
  _FakeStaffRepo({this.role});

  @override
  Future<GroupRole?> roleForGroup() async => role;

  @override
  Future<bool> isStaff() async =>
      role == GroupRole.admin || role == GroupRole.manager;
}
