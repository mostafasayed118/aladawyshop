import 'package:flutter/material.dart';

import '../../data/chat_database.dart';

/// One inbox row: server data only (id/status/mode are row tokens, never
/// hardcoded prose). Tap pushes the thread page.
class ConversationTile extends StatelessWidget {
  final ChatConversation conversation;
  final VoidCallback onTap;

  const ConversationTile({
    super.key,
    required this.conversation,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ListTile(
      leading: CircleAvatar(
        backgroundColor: scheme.primaryContainer,
        child: Icon(Icons.forum_outlined, color: scheme.onPrimaryContainer),
      ),
      title: Text(conversation.id, overflow: TextOverflow.ellipsis),
      subtitle: Text(
        '${conversation.status} • ${conversation.mode}',
        overflow: TextOverflow.ellipsis,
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
