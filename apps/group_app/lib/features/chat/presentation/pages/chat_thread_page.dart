import 'dart:async';

import 'package:adawy_l10n/l10n_x.dart';
import 'package:adawy_l10n/app_strings_group.dart';
import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../injection.dart';
import '../../data/chat_cache.dart';
import '../../data/realtime/chat_realtime_service.dart';
import '../cubit/chat_inbox_cubit.dart';
import '../widgets/message_bubble.dart';
import '../widgets/message_composer.dart';

/// One open conversation (G4c read path): cached messages oldest-first plus
/// the live realtime feed for this thread. The send path lives in the
/// [MessageComposer] below the feed (G4b, Mock-first); the page itself
/// never writes.
class ChatThreadPage extends StatefulWidget {
  final String conversationId;

  const ChatThreadPage({super.key, required this.conversationId});

  @override
  State<ChatThreadPage> createState() => _ChatThreadPageState();
}

class _ChatThreadPageState extends State<ChatThreadPage> {
  late final ChatInboxCubit _cubit;

  @override
  void initState() {
    super.initState();
    _cubit = ChatInboxCubit(sl<ChatCache>())..select(widget.conversationId);
    unawaited(_attach());
  }

  /// The service is started by the chat tab on sign-in; a direct deep link
  /// that skipped the tab still renders the cached thread without it.
  Future<void> _attach() async {
    try {
      await _cubit.watchThread(sl<ChatRealtimeService>());
    } catch (_) {
      // No live feed — the cached messages still render below.
    }
  }

  @override
  void dispose() {
    unawaited(_cubit.close());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    return Scaffold(
      appBar: AdawyAppBar(title: str.groupChatInboxTitle),
      body: Column(
        children: [
          Expanded(
            child: BlocProvider.value(
              value: _cubit,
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
          ),
          MessageComposer(conversationId: widget.conversationId),
        ],
      ),
    );
  }
}
