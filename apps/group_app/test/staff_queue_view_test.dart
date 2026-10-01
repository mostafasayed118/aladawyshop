import 'package:flutter_test/flutter_test.dart';
import 'package:group_app/features/auth/data/staff_directory_repository.dart';
import 'package:group_app/features/chat/data/chat_database.dart';
import 'package:group_app/features/chat/presentation/widgets/staff_queue_view.dart';

/// Predicate fixture: the server status domain is open/queued/active/closed
/// (migration 20261003000006).
ChatConversation _conversation({
  String id = 'c1',
  String status = 'queued',
  String? assignedTo,
}) => ChatConversation(
  id: id,
  companyId: 'group',
  customerId: 'cust-1',
  status: status,
  mode: 'ai',
  assignedTo: assignedTo,
  createdAt: 1000,
  updatedAt: 1000,
);

bool _visible(
  ChatConversation c, {
  String userId = 'staff-1',
  GroupRole? role = GroupRole.manager,
}) => staffQueueVisible(conversation: c, userId: userId, role: role);

void main() {
  group('staffQueueVisible mirrors conversations_read (server predicate)', () {
    test('case 1 — queued threads are visible to staff (unassigned)', () {
      final queued = _conversation(status: 'queued');
      expect(_visible(queued, role: GroupRole.manager), isTrue);
      expect(_visible(queued, role: GroupRole.admin), isTrue);
    });

    test('case 2 — threads assigned to me are visible (any status)', () {
      for (final status in ['open', 'queued', 'active', 'closed']) {
        final mine = _conversation(status: status, assignedTo: 'staff-1');
        expect(
          _visible(mine, role: GroupRole.manager),
          isTrue,
          reason: 'manager + assigned-to-me + $status',
        );
      }
    });

    test('case 2 — active threads assigned to OTHERS are hidden '
        'from managers', () {
      final others = _conversation(status: 'active', assignedTo: 'staff-9');
      expect(_visible(others, role: GroupRole.manager), isFalse);
    });

    test('case 3 — admin-all: admins see every thread', () {
      for (final status in ['open', 'queued', 'active', 'closed']) {
        final c = _conversation(status: status, assignedTo: 'staff-9');
        expect(
          _visible(c, role: GroupRole.admin),
          isTrue,
          reason: 'admin + $status assigned-to-other',
        );
      }
      final unassigned = _conversation(status: 'active');
      expect(_visible(unassigned, role: GroupRole.admin), isTrue);
    });

    test('non-staff roles see nothing — even queued threads', () {
      final queued = _conversation(status: 'queued');
      expect(_visible(queued, role: null), isFalse);
      expect(_visible(queued, role: GroupRole.worker), isFalse);
      expect(_visible(queued, role: GroupRole.viewer), isFalse);
    });

    test('manager + active + unassigned is hidden (no branch matches)', () {
      final c = _conversation(status: 'active');
      expect(_visible(c, role: GroupRole.manager), isFalse);
    });

    test('assigned_to compares against MY user id, not anyone’s', () {
      final mine = _conversation(status: 'closed', assignedTo: 'staff-1');
      expect(
        _visible(mine, userId: 'staff-2', role: GroupRole.manager),
        isFalse,
      );
    });
  });
}
