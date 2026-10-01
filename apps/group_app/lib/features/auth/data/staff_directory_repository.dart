import 'package:dio/dio.dart';

/// user_companies roles (multitenancy.md §4).
enum GroupRole { admin, manager, worker, viewer }

GroupRole? groupRoleFrom(String? raw) => switch (raw) {
  'admin' => GroupRole.admin,
  'manager' => GroupRole.manager,
  'worker' => GroupRole.worker,
  'viewer' => GroupRole.viewer,
  _ => null,
};

/// Staff detection (G4a scope 4): after auth, read the caller's OWN
/// memberships. RLS (`uc_read` = user_id = auth.uid()) already guarantees
/// only-own-rows; the company/user query params are a client-side narrowing,
/// never the security boundary. Chat staff = the RLS chat staff predicate:
/// role in (admin, manager) on the 'group' tenant.
abstract class StaffDirectoryRepository {
  /// The caller's role on the 'group' tenant, or null when they are a plain
  /// customer (no membership row).
  Future<GroupRole?> roleForGroup();

  /// Throws on transport failures so the cubit can distinguish network
  /// trouble from "not staff".
  Future<bool> isStaff();
}

class SupabaseStaffDirectoryRepository implements StaffDirectoryRepository {
  final Dio dio;
  final String companyId;

  SupabaseStaffDirectoryRepository({
    required this.dio,
    this.companyId = 'group',
  });

  @override
  Future<GroupRole?> roleForGroup() async {
    final res = await dio.get<List<dynamic>>(
      '/rest/v1/user_companies',
      queryParameters: {'select': 'role', 'company_id': 'eq.$companyId'},
    );
    final rows = res.data ?? const [];
    if (rows.isEmpty) return null;
    final first = rows.first;
    if (first is! Map) return null;
    return groupRoleFrom(first['role']?.toString());
  }

  @override
  Future<bool> isStaff() async {
    final role = await roleForGroup();
    return role == GroupRole.admin || role == GroupRole.manager;
  }
}
