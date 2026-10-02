import 'package:group_app/features/chat/presentation/cubit/thread_actions_cubit.dart';

/// Test-only fake: simulates the network round-trip (300ms) and returns
/// the VERDICTS QUEUED at construction, in order (default: always sent).
/// The real gateway (SupabaseThreadActionsGateway) implements
/// [ThreadActionsGateway] directly and is the queue view's default — the
/// Mock drops in via the same gateway param in tests.
class MockThreadActionsGateway implements ThreadActionsGateway {
  final List<ThreadActionsVerdict> verdicts;
  int _cursor = 0;

  MockThreadActionsGateway({this.verdicts = const []});

  @override
  Future<ThreadActionsVerdict> assignToMe(String conversationId) => _next();

  @override
  Future<ThreadActionsVerdict> closeThread(String conversationId) => _next();

  Future<ThreadActionsVerdict> _next() async {
    await Future<void>.delayed(const Duration(milliseconds: 300));
    if (_cursor < verdicts.length) return verdicts[_cursor++];
    return const ThreadActionsSent();
  }
}
