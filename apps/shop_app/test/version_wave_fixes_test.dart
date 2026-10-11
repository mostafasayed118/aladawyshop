import 'dart:convert';
import 'dart:typed_data';

import 'package:adawy_l10n/adawy_l10n.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:shop_app/features/version/data/min_version_transport.dart';
import 'package:shop_app/features/version/domain/semver_compare.dart';
import 'package:shop_app/features/version/presentation/version_banner.dart';
import 'package:shop_app/features/version/store_launcher.dart';
import 'package:shop_app/features/version/version_gate.dart';

/// The final bug-hunt wave's additive version pins (no existing file
/// touched): R-FIX-9's STRICT hard-verdict guard, R-FIX-11's documented
/// pre-release posture, and R-FIX-13's 48dp banner buttons. R-FIX-8 is
/// FROZEN-BLOCKED (any UpdateLauncher interface growth breaks the four
/// `implements UpdateLauncher` fakes)  no reported-handoff pins here.
/// Fakes only; no platform channels.

class _StubAdapter implements HttpClientAdapter {
  final int status;
  final String body;
  _StubAdapter(this.status, [this.body = '[]']);

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async => ResponseBody.fromString(body, status);

  @override
  void close({bool force = false}) {}
}

class _FakeMinVersionTransport implements MinVersionTransport {
  ({String minVersion, bool hard})? row;

  @override
  Future<({String minVersion, bool hard})?> fetchShopMinVersion() async => row;
}

/// The FROZEN fakes' shape: overrides ONLY [openStorePage].
class _LegacyLauncher extends UpdateLauncher {
  int calls = 0;

  @override
  void openStorePage() => calls++;
}

const _delegates = [
  GlobalMaterialLocalizations.delegate,
  GlobalWidgetsLocalizations.delegate,
  GlobalCupertinoLocalizations.delegate,
];

Widget bannerHarness(VersionGate gate) => MaterialApp(
  locale: const Locale('ar'),
  supportedLocales: const [Locale('ar'), Locale('en')],
  localizationsDelegates: _delegates,
  home: Scaffold(body: Column(children: [VersionBanner(gate: gate)])),
);

void main() {
  final str = const AppStrings('ar');

  Future<void> pumpSteps(WidgetTester t, {int steps = 4}) async {
    for (var i = 0; i < steps; i++) {
      await t.pump(const Duration(milliseconds: 20));
    }
  }

  group('R-FIX-9  the STRICT hard-verdict guard', () {
    Future<({String minVersion, bool hard})?> fetchRow(
      Map<String, Object?> row,
    ) async {
      final dio = Dio();
      dio.httpClientAdapter = _StubAdapter(200, jsonEncode([row]));
      return DioMinVersionTransport(
        dio: dio,
        endpoint: '/rest/v1/app_min_versions',
        anonKey: 'anon-test-key',
      ).fetchShopMinVersion();
    }

    test(
      "a string-typed hard:'true' no longer degrades to a SOFT banner  "
      'the row is rejected (fail-open, gate idle)',
      () async {
        expect(
          await fetchRow(
            <String, Object?>{'min_version': '2.0.0', 'hard': 'true'},
          ),
          isNull,
        );
      },
    );

    test('a numeric hard (1) is rejected too', () async {
      expect(
        await fetchRow(<String, Object?>{'min_version': '2.0.0', 'hard': 1}),
        isNull,
      );
    });

    test('real bools map unchanged (true and false)', () async {
      final hard = await fetchRow(
        <String, Object?>{'min_version': '2.0.0', 'hard': true},
      );
      expect(hard!.minVersion, '2.0.0');
      expect(hard.hard, isTrue);
      final soft = await fetchRow(
        <String, Object?>{'min_version': '2.0.0', 'hard': false},
      );
      expect(soft!.minVersion, '2.0.0');
      expect(soft.hard, isFalse);
    });
  });

  group('R-FIX-11  the documented pre-release posture', () {
    test('a pre-release server version reads as no-update (fail-open)', () {
      // 2.0.0-beta degrades to 0.0.0 -> a real 1.9.0 local NEVER fires.
      expect(compareSemver('1.9.0', '2.0.0-beta'), 1);
      expect(compareSemver('0.0.1', '2.0.0-beta'), 1);
    });
  });

  group('R-FIX-13  the banner buttons meet the 48dp touch target', () {
    testWidgets('both banner buttons are 48 tall', (tester) async {
      final gate = VersionGate(
        transport: _FakeMinVersionTransport()
          ..row = (minVersion: '1.1.0', hard: false),
        launcher: _LegacyLauncher(),
        isAndroid: true,
      );
      await gate.load();
      await tester.pumpWidget(bannerHarness(gate));
      await pumpSteps(tester);
      expect(
        tester
            .getSize(find.widgetWithText(TextButton, str.updateNow))
            .height,
        greaterThanOrEqualTo(48),
      );
      expect(
        tester
            .getSize(find.widgetWithText(TextButton, str.updateLater))
            .height,
        greaterThanOrEqualTo(48),
      );
      gate.dispose();
    });
  });
}
