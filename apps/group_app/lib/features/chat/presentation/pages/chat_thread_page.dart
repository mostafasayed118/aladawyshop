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
                  // Load-more (G4c paging): the newest cache page loads with
                  // select(); older history walks in page by page. Icon-only
                  // affordance with a localized tooltip (hard rule 1).
                  return ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount:
                        state.messages.length +
                        (state.hasEarlierMessages ? 1 : 0),
                    itemBuilder: (context, i) {
                      if (i == 0 && state.hasEarlierMessages) {
                        return Center(
                          child: state.earlierLoading
                              ? const Padding(
                                  padding: EdgeInsets.all(8),
                                  child: SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  ),
                                )
                              : IconButton(
                                  tooltip: str.groupChatLoadEarlier,
                                  icon: const Icon(
                                    Icons.keyboard_double_arrow_up_rounded,
                                  ),
                                  onPressed: () =>
                                      context
                                          .read<ChatInboxCubit>()
                                          .loadEarlierMessages(),
                                ),
                        );
                      }
                      final m = state.messages[state.hasEarlierMessages
                          ? i - 1
                          : i];
                      return MessageBubble(message: m);
                    },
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
