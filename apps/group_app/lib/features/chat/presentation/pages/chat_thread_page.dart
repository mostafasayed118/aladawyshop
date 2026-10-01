import 'package:adawy_l10n/l10n_x.dart';
import 'package:adawy_l10n/app_strings_group.dart';
import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../injection.dart';
import '../../data/chat_cache.dart';
import '../cubit/chat_inbox_cubit.dart';
import '../widgets/message_bubble.dart';

/// One open conversation (G4c read path): cached messages oldest-first.
/// Realtime updates + the customer SEND path arrive in later tasks — this
/// page never writes.
class ChatThreadPage extends StatelessWidget {
  final String conversationId;

  const ChatThreadPage({super.key, required this.conversationId});

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    return Scaffold(
      appBar: AdawyAppBar(title: str.groupChatInboxTitle),
      body: BlocProvider(
        create: (_) =>
            ChatInboxCubit(sl<ChatCache>())..select(conversationId),
        child: BlocBuilder<ChatInboxCubit, ChatInboxState>(
          builder: (context, state) {
            if (state.messagesLoading && state.messages.isEmpty) {
              return Center(child: Text(str.groupChatInboxLoading));
            }
            if (state.messages.isEmpty) {
              return Center(child: Text(str.groupChatInboxEmpty));
            }
            return ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: state.messages.length,
              itemBuilder: (context, i) =>
                  MessageBubble(message: state.messages[i]),
            );
          },
        ),
      ),
    );
  }
}
