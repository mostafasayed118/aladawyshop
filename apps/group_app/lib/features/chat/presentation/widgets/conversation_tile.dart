import 'package:adawy_l10n/l10n_x.dart';
import 'package:flutter/material.dart';

import '../../data/chat_database.dart';
import '../cubit/chat_inbox_state.dart';

/// One inbox row: server data only (id/status/mode are row tokens, never
/// hardcoded prose — display strings localize them via [AppStrings]).
/// UX3b: the title prefers the last message's sender name (localized
/// fallback otherwise), the subtitle localizes the status/mode tokens, and
/// a one-line last-message preview rides under them (localized
/// "no messages" fallback). A missing preview never blocks rendering.
/// Tap pushes the thread page.
class ConversationTile extends StatelessWidget {
  final ChatConversation conversation;

  /// Last-message preview for this row (null = no cached message yet).
  final ChatInboxPreview? preview;
  final VoidCallback onTap;

  const ConversationTile({
    super.key,
    required this.conversation,
    this.preview,
    required this.onTap,
  });

  String _statusLabel(AppStrings str) => switch (conversation.status) {
    'open' => str.groupChatStatusOpen,
    'queued' => str.groupChatStatusQueued,
    'active' => str.groupChatStatusActive,
    'closed' => str.groupChatStatusClosed,
    // Unknown server token → echo it verbatim (fail-soft, no invented copy).
    _ => conversation.status,
  };

  String _modeLabel(AppStrings str) => switch (conversation.mode) {
    'ai' => str.groupChatModeAi,
    'human' => str.groupChatModeHuman,
    _ => conversation.mode,
  };

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    final scheme = Theme.of(context).colorScheme;
    return ListTile(
      leading: CircleAvatar(
        backgroundColor: scheme.primaryContainer,
        child: Icon(Icons.forum_outlined, color: scheme.onPrimaryContainer),
      ),
      title: Text(
        preview?.senderName ?? str.groupChatUntitled,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${_statusLabel(str)} • ${_modeLabel(str)}',
            overflow: TextOverflow.ellipsis,
          ),
          Text(
            preview?.body ?? str.groupChatNoMessages,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
      // Direction-aware affordance: the chevron points forward in the
      // ambient reading direction (RTL flips it — R3 a11y pass).
      trailing: Icon(
        Directionality.of(context) == TextDirection.rtl
            ? Icons.chevron_left_rounded
            : Icons.chevron_right_rounded,
      ),
      onTap: onTap,
    );
  }
}
