import 'package:adawy_l10n/app_strings_group.dart';
import 'package:adawy_l10n/l10n_x.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../injection.dart';
import '../cubit/chat_send_cubit.dart';

/// Customer composer (G4b): text field + send button. Disabled while
/// sending; errors surface as a SnackBar via context.str; colors come from
/// the theme's colorScheme only. The gateway is injectable for tests — the
/// default resolves the DI-registered real transport
/// (SupabaseChatSendGateway, wired in injection.dart); the
/// MockChatSendGateway fake (test/fakes/) stays available for tests via the
/// same param.
class MessageComposer extends StatefulWidget {
  final String conversationId;
  final ChatSendGateway? gateway;

  const MessageComposer({
    super.key,
    required this.conversationId,
    this.gateway,
  });

  @override
  State<MessageComposer> createState() => _MessageComposerState();
}

class _MessageComposerState extends State<MessageComposer> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    final scheme = Theme.of(context).colorScheme;
    return BlocProvider(
      create: (_) => ChatSendCubit(widget.gateway ?? sl<ChatSendGateway>()),
      child: BlocConsumer<ChatSendCubit, ChatSendState>(
        listenWhen: (prev, curr) => prev.status != curr.status,
        listener: (context, state) {
          if (state.status == ComposerSendStatus.sent) {
            _controller.clear();
            context.read<ChatSendCubit>().reset();
          } else if (state.status == ComposerSendStatus.failure) {
            ScaffoldMessenger.of(
              context,
            ).showSnackBar(SnackBar(content: Text(str.groupChatSendError)));
            context.read<ChatSendCubit>().reset();
          }
        },
        builder: (context, state) {
          final sending = state.status == ComposerSendStatus.sending;
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _controller,
                      enabled: !sending,
                      minLines: 1,
                      maxLines: 4,
                      decoration: InputDecoration(
                        hintText: str.groupChatSendHint,
                        filled: true,
                        fillColor: scheme.surfaceContainerHighest,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 10,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(24),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  IconButton(
                    onPressed: sending
                        ? null
                        : () => context.read<ChatSendCubit>().send(
                            conversationId: widget.conversationId,
                            text: _controller.text,
                          ),
                    icon: sending
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.send),
                    tooltip: str.groupChatSendTooltip,
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
