import 'package:adawy_l10n/adawy_l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:shop_app/features/quote/presentation/pages/quote_receipt_page.dart';

/// SHOP-CLIENT task 2: the QuoteSyncState display mapping extends with
/// confirmed/ordered/cancelled — UI badge ONLY. Real local rows still write
/// 'sent' and resolve through the outbox, so the new states stay inert until
/// the server exposes a status column for pull (SERVER-NEEDED in the report).
void main() {
  group('quoteSyncStateForQuote (status overrides, outbox fallback)', () {
    test('lifecycle statuses override the outbox-derived state', () {
      for (final sync in QuoteSyncState.values.take(3)) {
        expect(
          quoteSyncStateForQuote(status: 'confirmed', sync: sync),
          QuoteSyncState.confirmed,
        );
        expect(
          quoteSyncStateForQuote(status: 'ordered', sync: sync),
          QuoteSyncState.ordered,
        );
        expect(
          quoteSyncStateForQuote(status: 'cancelled', sync: sync),
          QuoteSyncState.cancelled,
        );
      }
    });

    test("client-written 'sent' / unknown / null fall back to the outbox", () {
      expect(
        quoteSyncStateForQuote(
          status: 'sent',
          sync: QuoteSyncState.synced,
        ),
        QuoteSyncState.synced,
      );
      expect(
        quoteSyncStateForQuote(status: 'mystery', sync: QuoteSyncState.failed),
        QuoteSyncState.failed,
      );
      expect(
        quoteSyncStateForQuote(status: null, sync: QuoteSyncState.queued),
        QuoteSyncState.queued,
      );
    });
  });

  group('QuoteSyncBadge (labels reuse the closest existing str.*)', () {
    final str = AppStrings('ar');

    Widget wrap(Set<QuoteSyncState> states) => MaterialApp(
      home: Scaffold(
        body: Column(
          children: [
            for (final s in states) QuoteSyncBadge(state: s),
          ],
        ),
      ),
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
    );

    testWidgets('confirmed/ordered/cancelled render their mapped copy', (
      t,
    ) async {
      await t.pumpWidget(
        wrap({
          QuoteSyncState.confirmed,
          QuoteSyncState.ordered,
          QuoteSyncState.cancelled,
        }),
      );
      // confirmed → shopQuoteReceiptSynced ('تم التأكيد' — L10N-NEEDED EN copy).
      expect(find.text(str.shopQuoteReceiptSynced), findsOneWidget);
      // ordered → tabs[2] ('الأوردرات' — L10N-NEEDED dedicated badge copy).
      expect(find.text(str.tabs[2]), findsOneWidget);
      // cancelled → remove ('حذف' — L10N-NEEDED dedicated badge copy).
      expect(find.text(str.remove), findsOneWidget);
    });

    testWidgets('the three outbox badge labels are unchanged', (t) async {
      await t.pumpWidget(
        wrap({
          QuoteSyncState.queued,
          QuoteSyncState.synced,
          QuoteSyncState.failed,
        }),
      );
      expect(find.text(str.shopQuoteReceiptQueued), findsOneWidget);
      expect(find.text(str.shopQuoteReceiptSynced), findsOneWidget);
      expect(find.text(str.shopQuoteReceiptFailed), findsOneWidget);
    });
  });
}
