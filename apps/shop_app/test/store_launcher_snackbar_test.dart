import 'package:adawy_l10n/adawy_l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:shop_app/features/version/store_launcher.dart';
import 'package:shop_app/shared/routing/router.dart';

/// L10N-GRANT-1 / R-FIX-8: a FAILED store launch (channel error under the
/// non-dismissible hard version sheet) surfaces the `storeOpenFailed`
/// snackbar through the app's global [rootScaffoldMessengerKey]; a
/// successful launch stays silent.
///
/// Channel mocking = the AGENTS.md path_provider precedent:
/// `defaultBinaryMessenger.setMockMethodCallHandler` + addTearDown clear.
/// Bounded 20ms pumps only  a visible SnackBar runs an auto-dismiss timer,
/// so pumpAndSettle is banned near it; the test ends by unmounting the
/// messenger (its dispose cancels the snackbar machinery).
void main() {
  const channel = MethodChannel('shop.app/updater');
  const en = AppStrings('en');

  Widget rootMessengerHost() => MaterialApp(
    scaffoldMessengerKey: rootScaffoldMessengerKey,
    locale: const Locale('en'),
    home: const Scaffold(body: SizedBox.shrink()),
  );

  void mockChannel(
    WidgetTester t,
    Future<Object?>? Function(MethodCall call)? handler,
  ) {
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, handler);
    addTearDown(() {
      t.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, null);
    });
  }

  testWidgets('store-launch failure shows the storeOpenFailed snackbar', (
    t,
  ) async {
    mockChannel(t, (call) async => throw PlatformException(code: 'crash'));
    await t.pumpWidget(rootMessengerHost());

    const PlatformUpdateLauncher().openStorePage();
    await t.pump(const Duration(milliseconds: 20));

    expect(find.text(en.storeOpenFailed), findsOneWidget);
  });

  testWidgets('store-launch success stays silent (no snackbar)', (t) async {
    mockChannel(t, (call) async => null);
    await t.pumpWidget(rootMessengerHost());

    const PlatformUpdateLauncher().openStorePage();
    await t.pump(const Duration(milliseconds: 20));

    expect(find.text(en.storeOpenFailed), findsNothing);
  });
}
