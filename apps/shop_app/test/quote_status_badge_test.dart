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
        quoteSyncStateForQuote(status: 'sent', sync: QuoteSyncState.synced),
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

  group('QuoteSyncBadge (dedicated lifecycle labels)', () {
    Widget wrap(Locale locale, Set<QuoteSyncState> states) => MaterialApp(
      home: Scaffold(
        body: Column(
          children: [for (final s in states) QuoteSyncBadge(state: s)],
        ),
      ),
      locale: locale,
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
    );

    testWidgets(
      'confirmed/ordered/cancelled render their dedicated copy (AR)',
      (t) async {
        final str = AppStrings('ar');
        await t.pumpWidget(
          wrap(const Locale('ar'), {
            QuoteSyncState.confirmed,
            QuoteSyncState.ordered,
            QuoteSyncState.cancelled,
          }),
        );
        expect(find.text(str.orderConfirmed), findsOneWidget);
        expect(find.text(str.orderOrdered), findsOneWidget);
        expect(find.text(str.orderCancelled), findsOneWidget);
      },
    );

    testWidgets(
      'confirmed/ordered/cancelled render their dedicated copy (EN)',
      (t) async {
        final str = AppStrings('en');
        await t.pumpWidget(
          wrap(const Locale('en'), {
            QuoteSyncState.confirmed,
            QuoteSyncState.ordered,
            QuoteSyncState.cancelled,
          }),
        );
        expect(find.text(str.orderConfirmed), findsOneWidget);
        expect(find.text(str.orderOrdered), findsOneWidget);
        expect(find.text(str.orderCancelled), findsOneWidget);
      },
    );

    testWidgets('the three outbox badge labels are unchanged', (t) async {
      final str = AppStrings('ar');
      await t.pumpWidget(
        wrap(const Locale('ar'), {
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
