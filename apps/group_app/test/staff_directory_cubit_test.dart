import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:group_app/features/auth/data/staff_directory_repository.dart';
import 'package:group_app/features/auth/presentation/cubit/staff_directory_cubit.dart';

class _FakeRepo implements StaffDirectoryRepository {
  final GroupRole? role;
  final bool throws;

  _FakeRepo({this.role, this.throws = false});

  @override
  Future<GroupRole?> roleForGroup() async {
    if (throws) {
      // The cubit's contract: transport failures surface as the typed
      // data-layer failure (dio never crosses into presentation).
      throw const StaffDirectoryNetworkFailure();
    }
    return role;
  }

  @override
  Future<bool> isStaff() async =>
      role == GroupRole.admin || role == GroupRole.manager;
}

class _ThrowingAdapter implements HttpClientAdapter {
  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    throw DioException(
      requestOptions: options,
      type: DioExceptionType.connectionError,
    );
  }
}

void main() {
  test('admin membership → ready + isStaff', () async {
    final cubit = StaffDirectoryCubit(_FakeRepo(role: GroupRole.admin));
    await cubit.load();
    expect(cubit.state.status, StaffDirectoryStatus.ready);
    expect(cubit.state.isStaff, isTrue);
    expect(cubit.state.role, GroupRole.admin);
  });

  test('manager membership → staff', () async {
    final cubit = StaffDirectoryCubit(_FakeRepo(role: GroupRole.manager));
    await cubit.load();
    expect(cubit.state.isStaff, isTrue);
  });

  test(
    'worker/viewer membership → ready but NOT staff (RLS predicate parity)',
    () async {
      final cubit = StaffDirectoryCubit(_FakeRepo(role: GroupRole.worker));
      await cubit.load();
      expect(cubit.state.status, StaffDirectoryStatus.ready);
      expect(cubit.state.isStaff, isFalse);
    },
  );

  test(
    'no membership row (plain customer) → ready, not staff, role null',
    () async {
      final cubit = StaffDirectoryCubit(_FakeRepo(role: null));
      await cubit.load();
      expect(cubit.state.status, StaffDirectoryStatus.ready);
      expect(cubit.state.isStaff, isFalse);
      expect(cubit.state.role, isNull);
    },
  );

  test(
    'transport failure → error + networkError flag (not "not staff")',
    () async {
      final cubit = StaffDirectoryCubit(_FakeRepo(throws: true));
      await cubit.load();
      expect(cubit.state.status, StaffDirectoryStatus.failure);
      expect(cubit.state.networkError, isTrue);
      expect(cubit.state.isStaff, isFalse);
    },
  );

  test('reset returns to the initial state', () async {
    final cubit = StaffDirectoryCubit(_FakeRepo(role: GroupRole.admin));
    await cubit.load();
    cubit.reset();
    expect(cubit.state.status, StaffDirectoryStatus.initial);
    expect(cubit.state.isStaff, isFalse);
  });

  test(
    'data layer maps DioException to the typed failure (G1 boundary)',
    () async {
      final dio = Dio(BaseOptions(baseUrl: 'https://example.com'))
        ..httpClientAdapter = _ThrowingAdapter();
      final repo = SupabaseStaffDirectoryRepository(dio: dio);
      await expectLater(
        repo.roleForGroup(),
        throwsA(isA<StaffDirectoryNetworkFailure>()),
      );
    },
  );

  test('loading state is emitted before ready', () async {
    final states = <StaffDirectoryState>[];
    final cubit = StaffDirectoryCubit(_FakeRepo(role: GroupRole.manager));
    final done = cubit.stream.listen(states.add);
    await cubit.load();
    // Broadcast-stream delivery is async — flush it before asserting.
    await Future<void>.delayed(Duration.zero);
    expect(states.first.status, StaffDirectoryStatus.loading);
    expect(states.last.status, StaffDirectoryStatus.ready);
    await done.cancel();
  });
}
