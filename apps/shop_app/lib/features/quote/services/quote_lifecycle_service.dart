import 'package:shop_app/data/repositories/repositories.dart';
import 'package:shop_app/features/quote/services/quote_lifecycle_transport.dart';

/// Server lifecycle vocabulary the client persists back onto the local rows —
/// the `quotes_status_check` set (20261006000007) minus `draft`: a local
/// history row was already SENT, so a server `draft` read-back would downgrade
/// local truth (R2: anything outside this set is ignored, row kept local).
const _persistableStatuses = {'sent', 'confirmed', 'ordered', 'cancelled'};

/// Lifecycle refresh window: badges matter for recent history; a bounded
/// window keeps the PostgREST `id=in.(...)` filter from growing forever.
const _refreshWindow = 200;

/// QUOTES-LIFECYCLE: read-back of the server quote lifecycle
/// (sent→confirmed→ordered→cancelled) onto the local Drift rows, so
/// QuoteSyncBadge renders real states across restarts.
///
/// One silent refresh per QuotesHistoryPage open (R3): DIRECT PostgREST GET
/// with the signed-in member JWT (R1), results persisted into the local
/// `quotes.status` column via [QuoteRepository.writeServerStatuses]  only
/// ids the server returned, only known status strings (R2). No server-side
/// change, no Drift schema change (R6  the column exists).
///
/// NEVER throws: no signed-in member JWT (R4), offline, 401, network error or
/// a malformed body is a silent no-op  no error UI, no new l10n strings, and
/// the local list keeps working exactly as before.
class QuoteLifecycleService {
  final QuoteRepository quotes;
  final QuoteLifecycleTransport transport;

  /// Signed-in member JWT seam (R4)  null/empty ⇒ skip silently. Tear-off
  /// injection mirrors [QuoteService.resolveUid]; production wiring is
  /// `ShopAuthUid.memberJwt`, tests fake it outright.
  final Future<String?> Function()? resolveToken;

  QuoteLifecycleService({
    required this.quotes,
    required this.transport,
    this.resolveToken,
  });

  /// Best-effort refresh  see the class contract. Safe to fire unawaited.
  Future<void> refreshStatuses() async {
    try {
      final token = await resolveToken?.call();
      if (token == null || token.isEmpty) return; // R4: no member JWT
      final ids = await quotes.recentQuoteIds(limit: _refreshWindow);
      if (ids.isEmpty) return; // `id=in.()` is not a valid filter
      final statuses = await transport.fetchStatuses(ids: ids, token: token);
      final persistable = <String, String>{
        for (final e in statuses.entries)
          if (_persistableStatuses.contains(e.value)) e.key: e.value,
      };
      if (persistable.isEmpty) return;
      // Only server-returned rows are touched; the outbox table is never
      // written (R2  the write lives in the repository, tenant-scoped).
      await quotes.writeServerStatuses(persistable);
    } catch (_) {
      // R3: silent no-op  offline/401/network must not surface any error.
    }
  }
}
