import 'dart:async';

import 'package:adawy_l10n/l10n_x.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../injection.dart';
import '../../../auth/data/staff_directory_repository.dart';
import '../../data/chat_database.dart';
import '../cubit/chat_inbox_cubit.dart';
import '../cubit/thread_actions_cubit.dart';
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
/// [userId]/[role]; tap pushes the thread. Each tile mounts the G4b staff
/// actions (assign to me / close) — the gateway is injectable for tests;
/// the default resolves the DI-registered real transport
/// (SupabaseThreadActionsGateway, wired in injection.dart) and the
/// MockThreadActionsGateway fake (test/fakes/) stays available for tests
/// via the same param. Rendered only for staff (the caller guards with
/// [StaffDirectoryCubit]; a non-staff role yields the empty state, never a
/// crash).
class StaffQueueView extends StatelessWidget {
  final List<ChatConversation> conversations;

  /// UX3b: last-message previews keyed by conversation id — the SAME state
  /// the inbox list reads (ChatInboxState.previews). Empty-safe: a missing
  /// key renders the tile's localized fallback.
  final Map<String, ChatInboxPreview> previews;
  final String userId;
  final GroupRole? role;

  /// Optional override — the queue view itself does NOT reach the
  /// service locator; the caller (chat page) constructs it already.
  final ThreadActionsGateway? gateway;

  const StaffQueueView({
    super.key,
    required this.conversations,
    this.previews = const {},
    required this.userId,
    required this.role,
    this.gateway,
  });

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    final queue = conversations
        .where(
          (c) => staffQueueVisible(conversation: c, userId: userId, role: role),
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
          // CHAT-INBOX-VIRTUALIZE mirror: lazy build — shrinkWrap keeps the
          // bounded-height section inside the outer ListView, which stays
          // the pull-to-refresh scroll surface (drag test targets
          // byType(ListView).first).
          ListView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: queue.length,
            itemBuilder: (_, i) {
              final c = queue[i];
              return _StaffTile(
                conversation: c,
                preview: previews[c.id],
                userId: userId,
                gateway: gateway,
              );
            },
          ),
      ],
    );
  }
}

/// One queue row: the existing [ConversationTile] plus the two action
/// affordances mounted under it. Success refreshes the inbox this view
/// reads from ([ChatInboxCubit.refresh]); failure surfaces one localized
/// SnackBar; colors come from the theme's colorScheme only.
class _StaffTile extends StatelessWidget {
  final ChatConversation conversation;
  final ChatInboxPreview? preview;
  final String userId;
  final ThreadActionsGateway? gateway;

  const _StaffTile({
    required this.conversation,
    this.preview,
    required this.userId,
    this.gateway,
  });

  Widget _actionIcon(
    ThreadActionsState state,
    ThreadActionKind kind,
    IconData icon,
  ) {
    final spinning =
        state.status == ThreadActionsStatus.working && state.kind == kind;
    return spinning
        ? const SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(strokeWidth: 2),
          )
        : Icon(icon);
  }

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    return BlocProvider(
      create: (_) => ThreadActionsCubit(gateway ?? sl<ThreadActionsGateway>()),
      child: BlocConsumer<ThreadActionsCubit, ThreadActionsState>(
        listenWhen: (prev, curr) => prev.status != curr.status,
        listener: (context, state) {
          final messenger = ScaffoldMessenger.of(context);
          if (state.status == ThreadActionsStatus.done) {
            messenger.showSnackBar(
              SnackBar(content: Text(str.groupChatStaffActionDone)),
            );
            // The cache will re-read from the server on the next load; the
            // refresh surfaces the action's effect from the cache path.
            unawaited(context.read<ChatInboxCubit>().refresh());
          } else if (state.status == ThreadActionsStatus.failure) {
            messenger.showSnackBar(
              SnackBar(content: Text(str.groupChatStaffActionError)),
            );
          }
          context.read<ThreadActionsCubit>().reset();
        },
        builder: (context, state) {
          final working = state.status == ThreadActionsStatus.working;
          final cubit = context.read<ThreadActionsCubit>();
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ConversationTile(
                conversation: conversation,
                preview: preview,
                onTap: () => context.push('/chat/thread/${conversation.id}'),
              ),
              Padding(
                padding: const EdgeInsetsDirectional.only(start: 16),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    if (conversation.assignedTo != userId)
                      TextButton.icon(
                        onPressed: working
                            ? null
                            : () => cubit.assignToMe(conversation.id),
                        icon: _actionIcon(
                          state,
                          ThreadActionKind.assign,
                          Icons.person_add_alt_1,
                        ),
                        label: Text(str.groupChatAssignToMe),
                      ),
                    if (conversation.status != 'closed')
                      TextButton.icon(
                        onPressed: working
                            ? null
                            : () => cubit.closeThread(conversation.id),
                        icon: _actionIcon(
                          state,
                          ThreadActionKind.close,
                          Icons.task_alt,
                        ),
                        label: Text(str.groupChatCloseThread),
                      ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
