import 'package:adawy_l10n/l10n_x.dart';
import 'package:adawy_l10n/app_strings_group.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../auth/data/staff_directory_repository.dart';
import '../../data/chat_database.dart';
import 'conversation_tile.dart';

/// Client mirror of the `conversations_read` staff predicate (migration
/// `20261003000006_group_chat_schema.sql`, "RLS — read split" section):
/// a caller holding an admin/manager row on 'group' sees a thread when it is
/// queued, assigned to them, or (admins) unconditionally. The server enforces
/// this; the view only decides what to render from the local cache.
bool staffQueueVisible({
  required ChatConversation conversation,
  required String userId,
  required GroupRole? role,
}) {
  if (role != GroupRole.admin && role != GroupRole.manager) return false;
  if (conversation.status == 'queued') return true;
  if (conversation.assignedTo == userId) return true;
  if (role == GroupRole.admin) return true;
  return false;
}

/// Staff queue section: the RLS-visible subset of [conversations] for
/// [userId]/[role]; tap pushes the thread. Rendered only for staff (the
/// caller guards with [StaffDirectoryCubit]; a non-staff role yields the
/// empty state, never a crash).
class StaffQueueView extends StatelessWidget {
  final List<ChatConversation> conversations;
  final String userId;
  final GroupRole? role;

  const StaffQueueView({
    super.key,
    required this.conversations,
    required this.userId,
    required this.role,
  });

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    final queue = conversations
        .where(
          (c) => staffQueueVisible(
            conversation: c,
            userId: userId,
            role: role,
          ),
        )
        .toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          str.groupChatStaffQueueTitle,
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 8),
        if (queue.isEmpty)
          Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: Text(str.groupChatStaffQueueEmpty),
            ),
          )
        else
          for (final c in queue)
            ConversationTile(
              conversation: c,
              onTap: () => context.push('/chat/thread/${c.id}'),
            ),
      ],
    );
  }
}
