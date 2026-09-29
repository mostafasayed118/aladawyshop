import 'dart:convert';

import 'package:dio/dio.dart';

import '../net/company_config.dart';
import 'outbox_service.dart';

Object? _tryDecode(String body) {
  try {
    return jsonDecode(body);
  } catch (_) {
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

/// Fetches one page of server records newer than [since].
/// Implementations own NOTHING else — no merging, no cursors.
abstract class PullTransport {
  Future<PullPage> fetchPage({
    required String scope,
    required int since,
    required int limit,
    required int offset,
  });
}

/// GETs `?since=&company_id=&limit=&offset=`, expects a JSON list of maps.
/// `X-Company-ID` comes from the injected Dio's interceptors; `company_id`
/// also rides as a query param per the sync contract. Endpoint injected —
/// never hardcoded here.
class DioPullTransport implements PullTransport {
  final Dio dio;
  final String endpoint;
  final String companyId;

  DioPullTransport({required this.dio, required this.endpoint, required String companyId})
      : companyId = companyId;

  DioPullTransport.withConfig({
    required this.dio,
    required this.endpoint,
    required CompanyConfig company,
  }) : companyId = company.companyId;

  @override
  Future<PullPage> fetchPage({
    required String scope,
    required int since,
    required int limit,
    required int offset,
  }) async {
    try {
      final res = await dio.get<Object>(
        endpoint,
        queryParameters: {
          'scope': scope,
          'since': since,
          'company_id': companyId,
          'limit': limit,
          'offset': offset,
        },
      );
      final data = res.data is String ? _tryDecode(res.data as String) : res.data;
      if (data is List) {
        return PullPage(data.whereType<Map<String, dynamic>>().toList());
      }
      throw const PullException('expected a JSON list page');
    } on DioException catch (e) {
      final status = e.response?.statusCode;
      throw PullException(status == null ? 'network: ${e.type.name}' : 'HTTP $status');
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
/// transaction as the apply (sync-design.md §5) — a crash between pages
/// resumes cleanly from the last committed cursor.
///
/// Paging rule (T11 §10 fix — the old code double-skipped): every fetch goes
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
/// returns an empty page. No timers, no background work — one call per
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
    var cursor = await outbox.getLastPull(scope) ?? 0;
    var pages = 0;
    var applied = 0;

    while (true) {
      if (pages >= maxPages) {
        throw PullException('page guard tripped for scope "$scope"');
      }
      // offset is always 0: `since` scopes the window, so the wanted page
      // is always the window head (see class doc — T11 §10 fix).
      final page = await transport.fetchPage(
        scope: scope,
        since: cursor,
        limit: pageSize,
        offset: 0,
      );
      pages++;
      if (page.records.isEmpty) break;

      final pageMax = _pageMax(page.records);
      await outbox.db.transaction(() async {
        await apply(page.records);
        if (pageMax != null && pageMax > cursor) {
          await outbox.setLastPull(scope, pageMax);
          cursor = pageMax;
        }
      });
      applied += page.records.length;
    }
    return PullReport(scope: scope, pagesFetched: pages, recordsApplied: applied, cursor: cursor);
  }

  static int? _pageMax(List<Map<String, dynamic>> records) {
    int? max;
    for (final r in records) {
      final ts = r['server_updated_at'];
      if (ts is num && (max == null || ts.toInt() > max)) max = ts.toInt();
    }
    return max;
  }
}
