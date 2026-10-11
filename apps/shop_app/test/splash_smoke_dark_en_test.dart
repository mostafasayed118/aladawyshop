import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:shop_app/features/splash/presentation/splash_page.dart';

/// SPLASH-FIX WAVE C7 (additive): the smoke suite (shop_theme_locale_smoke_
/// test.dart, FROZEN  not edited here) sweeps the money pages but never the
/// splash overlay. ONE smoke-style case: the overlay plays its FULL pass
/// under EN + dark at both smoke viewports, with zero exceptions (RenderFlex
/// overflow throws in the test framework) and exactly one completion.
///
/// Bounded 20 ms pumps only  the overlay owns an AnimationController;
/// pumpAndSettle is forbidden near it (splash harness doctrine).
void main() {
  const viewports = [
    Size(390, 844), // iPhone-ish (the smoke suite's phone viewport)
    Size(810, 1080), // tablet band
  ];

  for (final size in viewports) {
    testWidgets(
      'EN + dark: splash overlay plays clean at ${size.width}x${size.height}',
      (tester) async {
        await tester.binding.setSurfaceSize(size);
        addTearDown(() => tester.binding.setSurfaceSize(null));

        var completions = 0;
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.dark(),
            locale: const Locale('en'),
            supportedLocales: const [Locale('ar'), Locale('en')],
            localizationsDelegates: const [
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            home: Scaffold(
              body: SplashOverlay(onCompleted: () => completions++),
            ),
          ),
        );

        // The full 1800ms pass (plus the controller's start offset) in
        // bounded steps; any overflow/exception surfaces here.
        for (var i = 0; i < 120; i++) {
          await tester.pump(const Duration(milliseconds: 20));
        }

        expect(tester.takeException(), isNull);
        expect(completions, 1);
      },
    );
  }
}
