import 'package:adawy_l10n/l10n_x.dart';
import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';

/// Chat tab — AI assistant with human handoff, placeholder until the chat
/// backend + UI land (Tasks G4b/G4c).
class GroupChatPage extends StatelessWidget {
  const GroupChatPage({super.key});

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    return Scaffold(
      appBar: AdawyAppBar(title: str.groupAppName),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          SectionHeader(title: str.groupNavChat),
          const SizedBox(height: 32),
          Center(
            child: Text(
              str.groupComingSoon,
              style: Theme.of(context).textTheme.bodyLarge,
            ),
          ),
        ],
      ),
    );
  }
}
