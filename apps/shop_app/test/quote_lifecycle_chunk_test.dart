import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:shop_app/features/quote/services/quote_lifecycle_transport.dart';

/// Q-FIX-20: the lifecycle read-back's URL chunking. `id=in.(…)` rides the
/// URL — unbounded id lists die with URI-Too-Long as history grows, so
/// [DioQuoteLifecycleTransport] chunks the ids (100/request) and MERGES the
/// per-chunk `{id: status}` maps. These pins capture every outgoing request
/// through a scripted Dio adapter (same pattern as coupon_catalog_test).
class _ScriptedAdapter implements HttpClientAdapter {
  /// Per-call scripted body (chunk index → JSON list); a thrower throws a
  /// connection error for that chunk instead.
  final String Function(int call, List<String> chunkIds) body;
  final List<String> seenIdFilters = [];

  _ScriptedAdapter(this.body);

  int calls = 0;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final idFilter = options.queryParameters['id'] as String;
    seenIdFilters.add(idFilter);
    final chunkIds = _idsOf(idFilter);
    final index = calls++;
    final value = body(index, chunkIds);
    if (value.startsWith('THROW')) {
      throw DioException.connectionError(
        reason: value,
        requestOptions: options,
      );
    }
    return ResponseBody.fromString(value, 200);
  }

  static List<String> _idsOf(String idFilter) {
    expect(idFilter, startsWith('in.('));
    expect(idFilter, endsWith(')'));
    final inner = idFilter.substring(4, idFilter.length - 1);
    return inner.isEmpty ? const [] : inner.split(',');
  }

  @override
  void close({bool force = false}) {}
}

DioQuoteLifecycleTransport _transportFor(_ScriptedAdapter adapter) {
  final dio = Dio();
  dio.httpClientAdapter = adapter;
  return DioQuoteLifecycleTransport(
    dio: dio,
    endpoint: '/rest/v1/quotes',
    anonKey: 'anon-test-key',
  );
}

List<String> uuids(int n) => [
  for (var i = 0; i < n; i++)
    '00000000-0000-0000-0000-${i.toString().padLeft(12, '0')}',
];

void main() {
  test(
    '250 ids → 3 chunked requests (100/100/50), merged map covers all',
    () async {
      final ids = uuids(250);
      final adapter = _ScriptedAdapter(
        (call, chunk) => jsonEncode([
          for (final id in chunk) {'id': id, 'status': 'confirmed'},
        ]),
      );

      final out = await _transportFor(
        adapter,
      ).fetchStatuses(ids: ids, token: 'jwt-member');

      expect(adapter.calls, 3);
      expect(
        adapter.seenIdFilters[0].length,
        lessThan('in.('.length + 100 * 40),
      );
      // Each request carries AT MOST the chunk of 100 ids.
      for (final filter in adapter.seenIdFilters) {
        expect(_ScriptedAdapter._idsOf(filter).length, lessThanOrEqualTo(100));
      }
      // Merge: every id answered exactly once with its server status.
      expect(out, hasLength(250));
      for (final id in ids) {
        expect(out[id], 'confirmed');
      }
      // Every local id went out exactly once across the chunks.
      final sent = [
        for (final f in adapter.seenIdFilters) ..._ScriptedAdapter._idsOf(f),
      ];
      expect(sent, hasLength(250));
      expect(sent.toSet(), ids.toSet());
    },
  );

  test('≤100 ids → wire shape unchanged: exactly ONE request', () async {
    final ids = uuids(3);
    final adapter = _ScriptedAdapter(
      (call, chunk) => jsonEncode([
        for (final id in chunk) {'id': id, 'status': 'ordered'},
      ]),
    );

    final out = await _transportFor(
      adapter,
    ).fetchStatuses(ids: ids, token: 'jwt-member');

    expect(adapter.calls, 1);
    expect(out, hasLength(3));
    // Same filter shape the single-request transport always sent.
    expect(adapter.seenIdFilters.single, 'in.(${ids.join(',')})');
  });

  test(
    'chunks answer disjoint subsets: merge keeps only returned rows',
    () async {
      final ids = uuids(150);
      final adapter = _ScriptedAdapter(
        (call, chunk) => jsonEncode([
          // Chunk 0 answers only its first id; chunk 1 answers only its last.
          if (call == 0) {'id': chunk.first, 'status': 'sent'},
          if (call == 1) {'id': chunk.last, 'status': 'cancelled'},
        ]),
      );

      final out = await _transportFor(
        adapter,
      ).fetchStatuses(ids: ids, token: 'jwt-member');

      expect(adapter.calls, 2);
      expect(out, {ids.first: 'sent', ids.last: 'cancelled'});
    },
  );

  test(
    'a failed chunk throws the whole refresh away (no partial map)',
    () async {
      final ids = uuids(250);
      final adapter = _ScriptedAdapter((call, chunk) {
        if (call == 1) return 'THROW-uri-too-long';
        return jsonEncode([
          for (final id in chunk) {'id': id, 'status': 'sent'},
        ]);
      });

      await expectLater(
        _transportFor(adapter).fetchStatuses(ids: ids, token: 'jwt-member'),
        throwsA(isA<QuoteLifecycleReadException>()),
      );
      // The service contract: ANY throw → silent no-op, no partial persist.
      expect(adapter.calls, 2);
    },
  );
}
