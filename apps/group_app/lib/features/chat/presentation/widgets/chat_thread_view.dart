import 'package:adawy_l10n/l10n_x.dart';
import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../cubit/chat_inbox_cubit.dart';
import '../widgets/message_bubble.dart';
import '../widgets/message_composer.dart';

/// One open conversation's read + send surface (G4c read path, G4b send),
/// SHARED by the two presentations of the chat feature:
///
///  * mobile  `ChatThreadPage` (a pushed full-screen route with its own
///    [ChatInboxCubit]);
///  * tablet/desktop  the right pane of the chat tab's two-pane layout
///    (the inbox cubit comes from the signed-in view above it).
///
/// It therefore NEVER owns a cubit: a `ChatInboxCubit` must be provided
/// above. The page/pane wrapper owns the lifecycle (select + watchThread).
class ChatThreadView extends StatelessWidget {
  final String conversationId;

  const ChatThreadView({super.key, required this.conversationId});

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    return Column(
      children: [
        Expanded(
          child: BlocBuilder<ChatInboxCubit, ChatInboxState>(
            builder: (context, state) {
              if (state.messagesLoading && state.messages.isEmpty) {
                return Center(child: Text(str.groupChatInboxLoading));
              }
              if (state.messages.isEmpty) {
                return Center(child: Text(str.groupChatInboxEmpty));
              }
              // Load-more (G4c paging): the newest cache page loads with
              // select(); older history walks in page by page. Icon-only
              // affordance with a localized tooltip (hard rule 1).
              return ListView.builder(
                padding: const EdgeInsets.all(16),
                itemCount:
                    state.messages.length + (state.hasEarlierMessages ? 1 : 0),
                itemBuilder: (context, i) {
                  if (i == 0 && state.hasEarlierMessages) {
                    return Center(
                      child: state.earlierLoading
                          ? const Padding(
                              padding: EdgeInsets.all(8),
                              child: AdawyBusyIndicator(size: 20),
                            )
                          : IconButton(
                              tooltip: str.groupChatLoadEarlier,
                              icon: const Icon(
                                Icons.keyboard_double_arrow_up_rounded,
                              ),
                              onPressed: () => context
                                  .read<ChatInboxCubit>()
                                  .loadEarlierMessages(),
                            ),
                    );
                  }
                  final m =
                      state.messages[state.hasEarlierMessages ? i - 1 : i];
                  return MessageBubble(message: m);
                },
              );
            },
          ),
        ),
        MessageComposer(conversationId: conversationId),
      ],
    );
  }
}
