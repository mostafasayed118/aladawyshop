import 'package:group_app/features/chat/data/chat_cache.dart';

/// Timer-free unread source for shell-pumping widget tests: the shell's
/// StreamBuilder only needs the empty case here (badge absent), which is
/// exactly what these smoke tests asserted before GROUP-BADGE existed.
/// A live Drift watch leaves a pending Timer in the testWidgets FakeAsync
/// zone and trips the teardown assertion — Stream.value creates none.
/// Every other ChatCache behavior (upserts, reads) stays REAL via super,
/// so data-setup calls like `sl<ChatCache>().upsertConversation()` are
/// unaffected.
class FakeUnreadChatCache extends ChatCache {
  FakeUnreadChatCache(super.db);

  @override
  Stream<Map<String, int>> watchUnreadCounts() =>
      Stream<Map<String, int>>.value(const {});
}
