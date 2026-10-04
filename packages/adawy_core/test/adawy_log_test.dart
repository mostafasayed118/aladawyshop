import 'package:adawy_core/adawy_core.dart';
import 'package:flutter_test/flutter_test.dart';

/// OBSERVE-SEED: the AdawyLog facade — level routing + sink capture.
/// The default sink is dart:developer (unassertable in tests); tests swap
/// in a capturing sink and MUST restore it (the sink is process-global).
void main() {
  late List<AdawyLogEntry> captured;

  setUp(() {
    captured = <AdawyLogEntry>[];
    AdawyLog.sink = _CapturingSink(captured);
  });

  tearDown(() => AdawyLog.sink = const DeveloperLogSink());

  test('DeveloperLogSink emits without throwing (dart:developer smoke)', () {
    const DeveloperLogSink().emit(
      const AdawyLogEntry(level: AdawyLogLevel.error, message: 'smoke'),
    );
    const DeveloperLogSink().emit(
      const AdawyLogEntry(
        level: AdawyLogLevel.warning,
        message: 'code=x',
        context: 'ctx',
      ),
    );
  });

  test('debug routes a debug-level entry', () {
    AdawyLog.debug('sync.batch_done attempted=20 acked=18', context: 'a');
    expect(captured.single.level, AdawyLogLevel.debug);
  });

  test('info routes an info-level entry', () {
    AdawyLog.info('app_open', context: 'a');
    expect(captured.single.level, AdawyLogLevel.info);
  });

  test('warning routes a warning-level entry', () {
    AdawyLog.warning('code=shop.auth.malformed_jwt', context: 'a');
    expect(captured.single.level, AdawyLogLevel.warning);
  });

  test('error routes an error-level entry', () {
    AdawyLog.error('code=shop.auth.storage', context: 'a');
    expect(captured.single.level, AdawyLogLevel.error);
  });

  test('context is carried on the entry', () {
    AdawyLog.warning('code=x', context: 'shop.shop_auth_uid');
    expect(captured.single.context, 'shop.shop_auth_uid');
  });

  test('re-assigning the sink re-routes subsequent calls only', () {
    final second = <AdawyLogEntry>[];
    AdawyLog.error('before');
    AdawyLog.sink = _CapturingSink(second);
    AdawyLog.error('after');
    expect(captured.map((e) => e.message), ['before']);
    expect(second.map((e) => e.message), ['after']);
  });
}

class _CapturingSink implements AdawyLogSink {
  final List<AdawyLogEntry> entries;
  _CapturingSink(this.entries);

  @override
  void emit(AdawyLogEntry entry) => entries.add(entry);
}
