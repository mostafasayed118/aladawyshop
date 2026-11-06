import 'dart:async';

import 'package:adawy_l10n/l10n_x.dart';
import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../injection.dart';
import '../../data/chat_cache.dart';
import '../../data/realtime/chat_realtime_service.dart';
import '../cubit/chat_inbox_cubit.dart';
import '../widgets/chat_thread_view.dart';

/// Pushed full-screen thread (mobile presentation): its OWN inbox cubit -
/// the tab's signed-in view is not on screen behind the push, so the page
/// owns a cubit the same way it always has. The body itself is the shared
/// [ChatThreadView], also used as the tablet+ right pane.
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
      // No live feed  the cached messages still render below.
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
      body: AdawyContentWidth(
        child: BlocProvider.value(
          value: _cubit,
          child: ChatThreadView(conversationId: widget.conversationId),
        ),
      ),
    );
  }
}
