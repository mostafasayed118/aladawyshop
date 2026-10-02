import 'package:group_app/features/chat/presentation/cubit/chat_send_cubit.dart';

/// Mock-first fake: simulates the network round-trip (300ms) and returns
/// the VERDICTS QUEUED at construction, in order (default: always sent).
/// The backend session's real gateway (SupabaseChatSendGateway, wired in
/// injection.dart) implements [ChatSendGateway] directly and drops in
/// without touching the cubit or composer.
class MockChatSendGateway implements ChatSendGateway {
  final List<ChatSendVerdict> verdicts;
  int _cursor = 0;

  MockChatSendGateway({this.verdicts = const []});

  @override
  Future<ChatSendVerdict> send(String conversationId, String text) async {
    await Future<void>.delayed(const Duration(milliseconds: 300));
    if (_cursor < verdicts.length) return verdicts[_cursor++];
    return const ChatSendSent();
  }
}
