import 'package:flutter_bloc/flutter_bloc.dart';

import '../../data/staff_directory_repository.dart';

import 'staff_directory_state.dart';

export 'staff_directory_state.dart';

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
    } on StaffDirectoryNetworkFailure {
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
