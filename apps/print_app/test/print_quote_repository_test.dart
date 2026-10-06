import 'package:flutter_test/flutter_test.dart';
import 'package:print_app/features/builder/data/print_quote_repository.dart';
import 'package:print_app/shared/domain/print_models.dart';

class _FakeRepo implements PrintQuoteRepository {
  final PrintQuoteResult result;
  _FakeRepo(this.result);
  @override
  Future<PrintQuoteResult> submitQuote(PrintQuoteSpec spec) async => result;
}

void main() {
  group('PrintQuoteRepository seam', () {
    test(
      'mock resolves the quote AFTER the simulated 600ms round-trip',
      () async {
        final repo = MockPrintQuoteRepository();
        final watch = Stopwatch()..start();
        final result = await repo.submitQuote(const PrintQuoteSpec());
        watch.stop();
        expect(result, isA<PrintQuoteSuccess>());
        // DEMO-ONLY latency contract — keep in sync with the class doc.
        expect(watch.elapsed.inMilliseconds, greaterThanOrEqualTo(600));
      },
    );

    test(
      'reference format PT-<year>-<seq> and monotonically increments',
      () async {
        final repo = MockPrintQuoteRepository();
        final year = DateTime.now().year;
        final r1 =
            await repo.submitQuote(const PrintQuoteSpec()) as PrintQuoteSuccess;
        final r2 =
            await repo.submitQuote(const PrintQuoteSpec()) as PrintQuoteSuccess;
        expect(
          RegExp('^PT-$year-\\d+\$').hasMatch(r1.reference),
          isTrue,
          reason: 'ref was ${r1.reference}',
        );
        expect(
          int.parse(r2.reference.split('-').last),
          int.parse(r1.reference.split('-').last) + 1,
        );
      },
    );

    test(
      'failure is a SINGLE typed state; detail stays diagnostic-only',
      () async {
        // Seam contract: a repository (future remote) collapses every throw
        // into [PrintQuoteFailure]; the UI pattern-matches the sealed result.
        final repo = _FakeRepo(const PrintQuoteFailure('DioException x'));
        final result = await repo.submitQuote(const PrintQuoteSpec());
        expect(result, isA<PrintQuoteFailure>());
        final failure = switch (result) {
          final PrintQuoteSuccess s => throw StateError('unexpected $s'),
          final PrintQuoteFailure f => f,
        };
        expect(failure.detail, 'DioException x');
      },
    );
  });
}
