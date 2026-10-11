import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../logging/adawy_log.dart';
import '../net/company_config.dart';
import 'outbox_service.dart';

Object? _tryDecode(String body) {
  try {
    return jsonDecode(body);
  } catch (_) {
    // Benign probe (string bodies are the exception, not the rule)  debug.
    AdawyLog.debug(
      'code=sync.pull_body_not_json  string body undecodable; treated as '
      'a non-list page',
      context: 'sync.pull',
    );
    return null;
  }
}

/// One page of pulled records. Engine stops paging on an empty page.
class PullPage {
  final List<Map<String, dynamic>> records;
  const PullPage(this.records);
}

/// Transport failure (network, unexpected shape, page guard tripped).
class PullException implements Exception {
  final String message;
  const PullException(this.message);
  @override
  String toString() => 'PullException: $message';
}

/// Fetches one page of server records newer than the cursor.
/// Implementations own NOTHING else  no merging, no cursors.
///
/// [sinceId] is the tie-breaker half of the cursor. `since` alone is not a
/// unique sort key: a bulk seed or bulk update stamps many rows with the same
/// `updated_at`, and an exclusive timestamp window would then skip the entire
/// tied group on the next page. Transports that page on a genuinely unique key
/// may ignore it  it defaults to the empty string, which sorts before every
/// row id and therefore means "no tie-breaker yet".
abstract class PullTransport {
  Future<PullPage> fetchPage({
    required String scope,
    required int since,
    required int limit,
    required int offset,
    String sinceId = '',
  });
}

/// POSTs the RPC payload `{company, since, sinceId, limit, offset}` to a
/// PostgREST-style RPC endpoint and expects a JSON list of maps back.
///
/// POST (not GET) because Supabase exposes Postgres functions at
/// `/rest/v1/rpc/<name>` and those take a JSON body. `X-Company-ID` still
/// rides on the injected Dio's interceptors; the company also travels in the
/// body so the function can filter server-side. Endpoint injected  never
/// hardcoded here.
class DioRpcPullTransport implements PullTransport {
  final Dio dio;
  final String endpoint;
  final String companyId;

  /// Name of the RPC parameter carrying the tenant. Kept configurable so the
  /// same transport can talk to differently-shaped functions.
  final String companyParam;
  final String sinceParam;
  final String sinceIdParam;
  final String limitParam;
  final String offsetParam;

  DioRpcPullTransport({
    required this.dio,
    required this.endpoint,
    required this.companyId,
    this.companyParam = 'p_company_id',
    this.sinceParam = 'p_since',
    this.sinceIdParam = 'p_since_id',
    this.limitParam = 'p_limit',
    this.offsetParam = 'p_offset',
  });

  DioRpcPullTransport.withConfig({
    required this.dio,
    required this.endpoint,
    required CompanyConfig company,
    this.companyParam = 'p_company_id',
    this.sinceParam = 'p_since',
    this.sinceIdParam = 'p_since_id',
    this.limitParam = 'p_limit',
    this.offsetParam = 'p_offset',
  }) : companyId = company.companyId;

  @override
  Future<PullPage> fetchPage({
    required String scope,
    required int since,
    required int limit,
    required int offset,
    String sinceId = '',
  }) async {
    try {
      final res = await dio.post<Object>(
        endpoint,
        data: {
          companyParam: companyId,
          sinceParam: since,
          sinceIdParam: sinceId,
          limitParam: limit,
          offsetParam: offset,
        },
      );
      // C-AUD-3: the decode runs OFF the main isolate via compute  same
      // seam as the shop transport (SHOP-PERF P2): top-level pure
      // [_tryDecode], String in / decoded JSON out, nothing else crosses
      // the isolate boundary.
      final data = res.data is String
          ? await compute(_tryDecode, res.data as String)
          : res.data;
      if (data is! List) {
        throw const PullException('expected a JSON list page');
      }
      // C-AUD-1: a non-map entry is a corrupt page  LOUD, never
      // cursor-skipped. The old whereType silently dropped it: a corrupt
      // page read as "end of data", or the cursor silently advanced past
      // unapplied rows = permanent loss. Mirror of the shop transport's
      // S-FIX-8 shape (same loudness class): throwing = no cursor advance =
      // the page repeats (the maxPages guard stays the loud backstop). A
      // genuinely-empty list remains a legitimate end-of-data.
      final records = <Map<String, dynamic>>[];
      for (final row in data) {
        if (row is! Map) {
          throw const PullException('malformed record: expected an object');
        }
        records.add(Map<String, dynamic>.from(row));
      }
      return PullPage(records);
    } on DioException catch (e) {
      final status = e.response?.statusCode;
      // AUDIT 2026-10-04b #3: the pull failure used to be invisible  the
      // caller sees only PullException. Codes only; e.message can embed a
      // URL, which stays out of the log.
      AdawyLog.warning(
        'code=sync.pull_transport_failed '
        'detail=${status == null ? e.type.name : 'HTTP $status'}',
        context: 'sync.pull',
      );
      throw PullException(
        status == null ? 'network: ${e.type.name}' : 'HTTP $status',
      );
    }
  }
}

/// What one [PullEngine.pullScope] run did.
class PullReport {
  final String scope;
  final int pagesFetched;
  final int recordsApplied;
  final int cursor;
  const PullReport({
    required this.scope,
    required this.pagesFetched,
    required this.recordsApplied,
    required this.cursor,
  });
}

/// Applies one page of records to the app's domain tables. Domain merge
/// semantics live HERE (app side, T7 repos): master = upsert by
/// `server_updated_at` + tombstones; transactional = upsert by `server_id`
/// skipping anything [OutboxService.hasPendingOutbox] flags as unacked.
typedef PullApplier = Future<void> Function(List<Map<String, dynamic>> records);

/// Paged since-pull: fetches until an empty page, applies each page, and
/// advances `last_pull_at` to the page's max `server_updated_at` IN THE SAME
/// transaction as the apply (sync-design.md §5)  a crash between pages
/// resumes cleanly from the last committed cursor.
///
/// Paging rule (T11 §10 fix  the old code double-skipped): every fetch goes
/// out with `offset: 0` against the CURRENT cursor. `since` already scopes the
/// server window (`ts > since`), so accumulating an offset on top of an
/// advancing cursor skips records (proven by `sync_recovery_test`: record 500
/// never arrived). Pages are the window head re-queried after each commit.
///
/// Backstop: a page whose max does not advance the cursor (e.g. records with
/// no `server_updated_at`) repeats the same fetch until [maxPages] trips —
/// loud [PullException], never silent loss.
///
/// Transaction note: the tx runs on [OutboxService.db]. Domain writes join
/// it only if the app shares ONE executor/connection between its domain
/// database and the sync database (shop_app wires this; same-connection
/// statements are atomic even across drift facades).
///
/// A failed page throws [PullException] WITHOUT moving the cursor past the
/// last committed page. [maxPages] guards against a server that never
/// returns an empty page. No timers, no background work  one call per
/// trigger, like the push engine.
class PullEngine {
  final OutboxService outbox;
  final PullTransport transport;

  PullEngine({required this.outbox, required this.transport});

  Future<PullReport> pullScope({
    required String scope,
    required PullApplier apply,
    int pageSize = 100,
    int maxPages = 200,
  }) async {
    var (cursor, cursorId) = await outbox.getPullCursor(scope);
    var pages = 0;
    var applied = 0;

    while (true) {
      if (pages >= maxPages) {
        throw PullException('page guard tripped for scope "$scope"');
      }
      // offset is always 0: the cursor scopes the window, so the wanted page
      // is always the window head (see class doc  T11 §10 fix).
      final page = await transport.fetchPage(
        scope: scope,
        since: cursor,
        sinceId: cursorId,
        limit: pageSize,
        offset: 0,
      );
      pages++;
      if (page.records.isEmpty) break;

      final pageMax = _pageCursor(page.records);
      await outbox.db.transaction(() async {
        await apply(page.records);
        if (pageMax != null && _isAfter(pageMax, cursor, cursorId)) {
          await outbox.setPullCursor(scope, pageMax.$1, pageMax.$2);
          cursor = pageMax.$1;
          cursorId = pageMax.$2;
        }
      });
      applied += page.records.length;
    }
    return PullReport(
      scope: scope,
      pagesFetched: pages,
      recordsApplied: applied,
      cursor: cursor,
    );
  }

  /// The composite cursor of the page: `(max updated_at, its row id)`.
  ///
  /// Ties are broken by id, so the cursor is TOTAL even when many rows share
  /// one timestamp  which is the normal case for a bulk seed or bulk update.
  /// A row whose `server_id` is present but NOT a String is SKIPPED from
  /// cursor selection (C-AUD-2 last-resort guard: the old
  /// `(r['server_id'] ?? '') as String` let it throw a raw TypeError that
  /// escaped the [PullException] contract). A MISSING/null id keeps the
  /// legacy `''` tie-breaker  the products scope's cursor is
  /// timestamp-only (its records carry no `server_id`), proven by the
  /// frozen sync_recovery_test. A page where every row lacks
  /// `server_updated_at` yields null and leaves the cursor alone (the
  /// maxPages guard then trips loudly, never silently).
  static (int, String)? _pageCursor(List<Map<String, dynamic>> records) {
    (int, String)? best;
    for (final r in records) {
      final ts = r['server_updated_at'];
      if (ts is! num) continue;
      final rawId = r['server_id'] as Object?;
      if (rawId != null && rawId is! String) continue;
      final id = rawId is String ? rawId : '';
      final candidate = (ts.toInt(), id);
      if (best == null || _isAfter(candidate, best.$1, best.$2)) {
        best = candidate;
      }
    }
    return best;
  }

  /// True when `(ts, id)` sorts strictly after the cursor.
  static bool _isAfter(
    (int, String) candidate,
    int cursorTs,
    String cursorId,
  ) =>
      candidate.$1 > cursorTs ||
      (candidate.$1 == cursorTs && candidate.$2.compareTo(cursorId) > 0);
}
