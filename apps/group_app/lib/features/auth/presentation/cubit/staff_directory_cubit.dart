import 'package:dio/dio.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../data/staff_directory_repository.dart';

enum StaffDirectoryStatus { initial, loading, ready, failure }

class StaffDirectoryState extends Equatable {
  final StaffDirectoryStatus status;

  /// True when the signed-in user holds an admin/manager row on 'group' —
  /// exactly the RLS chat-staff predicate.
  final bool isStaff;
  final GroupRole? role;
  final bool networkError;

  const StaffDirectoryState({
    this.status = StaffDirectoryStatus.initial,
    this.isStaff = false,
    this.role,
    this.networkError = false,
  });

  const StaffDirectoryState.initial() : this();

  StaffDirectoryState copyWith({
    StaffDirectoryStatus? status,
    bool? isStaff,
    GroupRole? role,
    bool? networkError,
  }) => StaffDirectoryState(
    status: status ?? this.status,
    isStaff: isStaff ?? this.isStaff,
    role: role ?? this.role,
    networkError: networkError ?? this.networkError,
  );

  @override
  List<Object?> get props => [status, isStaff, role, networkError];
}

/// Resolves the signed-in user's staff-ness for the chat surface (G4a). The
/// inbox UI arrives in G4c; today the result drives the staff chip + the
/// future staff subscription split.
class StaffDirectoryCubit extends Cubit<StaffDirectoryState> {
  final StaffDirectoryRepository repository;

  StaffDirectoryCubit(this.repository) : super(const StaffDirectoryState());

  /// The caller's role on the 'group' tenant (null = plain customer).
  /// Read-only convenience over [StaffDirectoryState.role] for the G4c staff
  /// queue view; no behavior change to the existing staff chip.
  GroupRole? get role => state.role;

  Future<void> load() async {
    emit(
      state.copyWith(status: StaffDirectoryStatus.loading, networkError: false),
    );
    try {
      final role = await repository.roleForGroup();
      if (isClosed) return;
      final isStaff = role == GroupRole.admin || role == GroupRole.manager;
      emit(
        state.copyWith(
          status: StaffDirectoryStatus.ready,
          isStaff: isStaff,
          role: role,
        ),
      );
    } on DioException {
      if (isClosed) return;
      emit(
        state.copyWith(
          status: StaffDirectoryStatus.failure,
          networkError: true,
        ),
      );
    }
  }

  void reset() => emit(const StaffDirectoryState.initial());
}
