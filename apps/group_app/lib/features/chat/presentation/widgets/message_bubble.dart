import 'package:flutter/material.dart';

import '../../data/chat_database.dart';

/// One cached message: sender name + body are server data; alignment and
/// colors come from the theme only (customer = own side).
class MessageBubble extends StatelessWidget {
  final ChatMessage message;

  const MessageBubble({super.key, required this.message});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final own = message.senderRole == 'customer';
    final bg = own ? scheme.primaryContainer : scheme.surfaceContainerHighest;
    final fg = own ? scheme.onPrimaryContainer : scheme.onSurface;
    return Align(
      alignment: own
          ? AlignmentDirectional.centerEnd
          : AlignmentDirectional.centerStart,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 4),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (message.senderName.isNotEmpty)
              Text(
                message.senderName,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: fg.withValues(alpha: 0.7),
                ),
              ),
            Text(
              message.body,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: fg,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
