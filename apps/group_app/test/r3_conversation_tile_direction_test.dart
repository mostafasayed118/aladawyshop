import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:group_app/features/chat/data/chat_database.dart';
import 'package:group_app/features/chat/presentation/widgets/conversation_tile.dart';

/// R3 test session: the inbox tile's trailing chevron is direction-AWARE —
/// it points forward in the ambient reading direction (RTL flips the LTR
/// chevron), so the affordance never points "backwards" for Arabic users.
void main() {
  ChatConversation conversation({String id = 'c1'}) => ChatConversation(
        id: id,
        companyId: 'group',
        customerId: 'cust-1',
        status: 'queued',
        mode: 'ai',
        createdAt: 1000,
        updatedAt: 1000,
      );

  Widget host(TextDirection direction) => MaterialApp(
        home: Directionality(
          textDirection: direction,
          child: Scaffold(
            body: ConversationTile(
              conversation: conversation(),
              onTap: () {},
            ),
          ),
        ),
      );

  testWidgets('LTR: chevron points right (forward)', (t) async {
    await t.pumpWidget(host(TextDirection.ltr));
    final tile = t.widget<ListTile>(find.byType(ListTile));
    expect((tile.trailing as Icon).icon, Icons.chevron_right_rounded);
  });

  testWidgets('RTL (ar): chevron flips left (forward)', (t) async {
    await t.pumpWidget(host(TextDirection.rtl));
    final tile = t.widget<ListTile>(find.byType(ListTile));
    expect((tile.trailing as Icon).icon, Icons.chevron_left_rounded);
  });
}
