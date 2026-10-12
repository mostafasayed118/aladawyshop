import 'dart:convert';

import 'package:adawy_core/adawy_core.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

/// Second pull transport (TASK QUOTES-PULL): GETs the `quotes` table straight
/// from PostgREST  NO read RPC exists for quotes. The gate is RLS
/// (`quotes_read` company-wide + `quotes_owner_read`), the credential is the
/// user's own JWT riding the injected Dio's `AuthInterceptor`; `apikey` rides
/// the same Dio's headers.
///
/// Cursor: the engine's composite `(updated_at, id)` maps to ONE PostgREST
/// window filter  `updated_at.gt.<since>` OR (`updated_at.eq.<since>` AND
/// `id.gt.<sinceId>`)  ordered ascending, so page N+1 continues exactly
/// after page N's last row even when many rows share a timestamp (bulk
/// updates stamp ties; a scalar cursor silently drops them). The first page
/// has an empty `sinceId` and uses the bare `gt` filter: `id` is uuid and
/// `gt.""` is not valid uuid input. `offset` is ignored  always 0 (T11 §10):
/// the window head is re-queried after every cursor commit; accumulating an
/// offset on top of an advancing cursor double-skips (proven data-loss bug).
///
/// Rows come back shaped for [PullEngine]: every record carries the canonical
/// `server_id`/`server_updated_at` keys (the engine's composite cursor reads
/// exactly these) plus the raw columns and the embedded `quote_items` page
/// for the applier. Endpoint injected  never hardcoded here.
class DioQuotesPullTransport implements PullTransport {
  final Dio dio;
  final String endpoint;

  /// Tenant this transport instance is bound to (travels as
  /// `company_id=eq.<id>`  PostgREST filters AND-combine with the window).
  final String companyId;

  /// Embedded detail rows ride one request (FK embedding  no N+1).
  /// `note` (T2a): optional per-line free text on server quote_items —
  /// additive; rows written before 20261006000005 return null.
  /// `customer_name`/`customer_phone` (B10-1, 20261006000010): optional
  /// quote identity  additive; pre-migration rows return null.
  /// `delivery_address`/`delivery_slot` (B11-6, 20261006000011): optional
  /// delivery texts  additive; pre-migration rows return null.
  /// `tier` (E4-PERLINE, 2026-10-12): the per-line tier rides the pull  the
  /// quotes-level tier pull = deferred with schema v17.
  static const _select =
      'id,status,total_retail,total_wholesale,deleted_at,'
      'created_at,updated_at,customer_name,customer_phone,'
      'delivery_address,delivery_slot,tier,'
      'quote_items(id,product_id,qty,price_snapshot,note,tier)';

  DioQuotesPullTransport({
    required this.dio,
    required this.endpoint,
    required this.companyId,
  });

  DioQuotesPullTransport.withConfig({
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
    String sinceId = '',
  }) async {
    // First page (no tie-breaker yet): bare `gt`  `id.gt.""` would be
    // invalid uuid input. Later pages: the composite `or` window.
    final filters = <String, Object?>{
      'select': _select,
      'company_id': 'eq.$companyId',
      'order': 'updated_at.asc,id.asc',
      'limit': limit,
      if (sinceId.isEmpty)
        'updated_at': 'gt.$since'
      else
        'or': '(updated_at.gt.$since,and(updated_at.eq.$since,id.gt.$sinceId))',
    };
    try {
      final res = await dio.get<Object>(endpoint, queryParameters: filters);
      // SHOP-PERF P2: the chunk decode runs OFF the UI isolate. The
      // isolate boundary is exactly [_tryDecode]  a top-level function
      // taking the raw body String IN, returning pure decoded JSON OUT.
      // Drift rows / domain objects NEVER cross: the record normalization
      // below (Map.from + canonical cursor keys) stays on the main
      // isolate, mapping the decoded maps to rows there.
      final data = res.data is String
          ? await compute(_tryDecode, res.data as String)
          : res.data;
      if (data is! List) {
        throw const PullException('expected a JSON list page');
      }
      final records = <Map<String, dynamic>>[];
      for (final row in data) {
        // S-FIX-8: malformed entries must be LOUD, never cursor-skipped 
        // a non-object row, or one without the id/updated_at cursor keys,
        // can never be applied or cursor-tracked; silently advancing past
        // it is permanent loss. Throwing = no cursor advance = the engine
        // retries loudly (house rule: loud, never silent).
        if (row is! Map) {
          throw const PullException('malformed record: expected an object');
        }
        final r = Map<String, dynamic>.from(row);
        // Canonical keys the engine's composite cursor reads  PostgREST
        // returns the raw column names.
        final id = r['id'];
        final ts = r['updated_at'];
        if (id is! String || id.isEmpty || ts is! num) {
          throw const PullException(
            'malformed record: missing id/updated_at cursor keys',
          );
        }
        r['server_id'] = id;
        r['server_updated_at'] = ts.toInt();
        records.add(r);
      }
      return PullPage(records);
    } on DioException catch (e) {
      final status = e.response?.statusCode;
      throw PullException(
        status == null ? 'network: ${e.type.name}' : 'HTTP $status',
      );
    }
  }
}

/// SHOP-PERF P2: the decode seam. MUST stay top-level (compute() requires a
/// static/top-level callback) and PURE: String in, decoded JSON out  nothing
/// else crosses the isolate boundary in either direction.
Object? _tryDecode(String body) {
  try {
    return jsonDecode(body);
  } catch (_) {
    return null;
  }
}
