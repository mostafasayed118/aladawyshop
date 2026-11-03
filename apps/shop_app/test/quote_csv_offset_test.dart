import 'package:adawy_core/adawy_core.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:shop_app/data/database/app_database.dart';
import 'package:shop_app/data/database/seed.dart';
import 'package:shop_app/data/repositories/repositories.dart';
import 'package:shop_app/features/quote/presentation/cubit/cart_cubit.dart';
import 'package:shop_app/features/quote/services/quote_csv.dart';
import 'package:shop_app/features/quote/services/quote_service.dart';

/// Q-AUD-25: the CSV date cell carries an explicit timezone offset
/// (`+HH:MM` / `-HH:MM` right after the seconds/millis) so spreadsheet
/// consumers can tell local from UTC; the rest of the row and the
/// RFC-4180 escaping are unaffected.
void main() {
  late AppDatabase db;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    await seedSupplies(db, CompanyConfig('supplies'));
  });

  tearDown(() => db.close());

  /// The offset suffix the date cell must end with, computed from the
  /// quote's own DateTime (Egypt observes DST: the offset is
  /// date-dependent, never taken from DateTime.now()).
  String expectedSuffix(DateTime dt) {
    final off = dt.timeZoneOffset;
    final h = off.inHours.abs().toString().padLeft(2, '0');
    final m = (off.inMinutes.abs() % 60).toString().padLeft(2, '0');
    return '${off.isNegative ? '-' : '+'}$h:$m';
  }

  /// The date-cell shape: local ISO + an explicit offset suffix right
  /// after the seconds/millis.
  final dateShape = RegExp(
    r'^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(\.\d{3})?[+-]\d{2}:\d{2}$',
  );

  test(
    'Q-AUD-25: the date cell carries the offset suffix, row intact',
    () async {
      final supplies = CompanyConfig('supplies');
      final products = ProductRepository(db: db, company: supplies);
      final service = QuoteService(
        quotes: QuoteRepository(db: db, company: supplies),
        items: QuoteItemRepository(db: db, company: supplies),
        products: products,
        outbox: OutboxService(db: db, company: supplies),
        company: supplies,
      );
      final p229 = (await products.byCode('229'))!;
      final id = await service.submitQuote(
        lines: [CartLine(product: p229, qty: 24)],
        wholesale: false,
        customerName: 'سعيد',
        customerPhone: '01000000000',
      );

      final shelf = {for (final p in await products.all()) p.id: p};
      final quotes = await QuoteRepository(db: db, company: supplies).all();
      final csv = buildQuotesCsv(
        quotes: quotes,
        items: await QuoteItemRepository(db: db, company: supplies).all(),
        products: shelf,
      );
      final lines = csv.trim().split('\n');
      expect(lines, hasLength(2));
      // Plain-name row: no cell is quoted, naive split is the 8 cells.
      final cells = lines[1].split(',');
      expect(cells, hasLength(8));
      expect(cells[0], id);
      // Plain name/phone verbatim, tier/status/items/total untouched.
      expect(cells[2], 'سعيد');
      expect(cells[3], '01000000000');
      expect(cells[4], 'retail');
      expect(cells[5], 'sent');
      expect(cells[6], '229 x24');
      expect(cells[7], '960.0'); // 24 × 40, double toString

      // The date cell: local ISO + an explicit offset suffix right after
      // the seconds/millis, matching the quote's own device offset.
      final dateCell = cells[1];
      final dt = DateTime.fromMillisecondsSinceEpoch(quotes.single.createdAt);
      expect(dateCell, startsWith(dt.toIso8601String()));
      expect(dateCell, endsWith(expectedSuffix(dt)));
      expect(dateCell, matches(dateShape));
    },
  );

  test('Q-AUD-25: RFC-4180 escaping unaffected by the offset suffix', () async {
    final supplies = CompanyConfig('supplies');
    final products = ProductRepository(db: db, company: supplies);
    final service = QuoteService(
      quotes: QuoteRepository(db: db, company: supplies),
      items: QuoteItemRepository(db: db, company: supplies),
      products: products,
      outbox: OutboxService(db: db, company: supplies),
      company: supplies,
    );
    final p229 = (await products.byCode('229'))!;
    await service.submitQuote(
      lines: [CartLine(product: p229, qty: 24)],
      wholesale: false,
      // The comma + quote cell exercises the RFC-4180 escaping.
      customerName: 'سعيد, "الأمين"',
    );

    final shelf = {for (final p in await products.all()) p.id: p};
    final csv = buildQuotesCsv(
      quotes: await QuoteRepository(db: db, company: supplies).all(),
      items: await QuoteItemRepository(db: db, company: supplies).all(),
      products: shelf,
    );
    final lines = csv.trim().split('\n');
    // Headers unchanged.
    expect(
      lines.first,
      'id,date,customer_name,customer_phone,tier,status,items,total',
    );
    // Escaped cell: quoted, inner quotes doubled (verbatim, as before).
    expect(lines[1], contains('"سعيد, ""الأمين"""'));
    // The date cell keeps the offset shape: +/-, digits and colons are
    // not in the RFC-4180 quoting set, the cell rides verbatim.
    final dateCell = lines[1].split(',').elementAt(1);
    expect(dateCell, matches(dateShape));
  });
}
