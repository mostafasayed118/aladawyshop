import 'package:equatable/equatable.dart';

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
