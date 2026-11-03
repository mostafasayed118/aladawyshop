import 'package:adawy_l10n/adawy_l10n.dart';
import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

/// W4: the shared async-status view contract  exactly one branch builds
/// ([ready] -> [loading] -> failure), each of the first two returned
/// verbatim; the failure branch is a centered [failureText] with an
/// optional `str.retry` FilledButton 12px below it.
void main() {
  Widget host(AdawyStatusView view) => MaterialApp(
    locale: const Locale('ar'),
    supportedLocales: const [Locale('ar'), Locale('en')],
    localizationsDelegates: const [
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    home: Scaffold(body: view),
  );

  testWidgets('ready wins over loading and retry, returned verbatim', (
    tester,
  ) async {
    var tapped = false;
    await tester.pumpWidget(
      host(
        AdawyStatusView(
          ready: const Text('R'),
          loading: const Text('L'),
          failureText: 'F',
          onRetry: () => tapped = true,
        ),
      ),
    );
    expect(find.text('R'), findsOneWidget);
    expect(find.text('L'), findsNothing);
    expect(find.text('F'), findsNothing);
    expect(find.byType(FilledButton), findsNothing);
    expect(tapped, isFalse);
    expect(
      find.ancestor(of: find.text('R'), matching: find.byType(Center)),
      findsNothing,
    );
  });

  testWidgets('loading builds when ready is null, over failure+retry', (
    tester,
  ) async {
    await tester.pumpWidget(
      host(
        AdawyStatusView(
          loading: const Text('L'),
          failureText: 'F',
          onRetry: () {},
        ),
      ),
    );
    expect(find.text('L'), findsOneWidget);
    expect(find.text('F'), findsNothing);
    expect(find.byType(FilledButton), findsNothing);
    expect(
      find.ancestor(of: find.text('L'), matching: find.byType(Center)),
      findsNothing,
    );
  });

  testWidgets('failure = centered text, no button without onRetry', (
    tester,
  ) async {
    await tester.pumpWidget(host(const AdawyStatusView(failureText: 'F')));
    expect(find.text('F'), findsOneWidget);
    expect(find.byType(FilledButton), findsNothing);
    expect(
      find.ancestor(of: find.text('F'), matching: find.byType(Center)),
      findsOneWidget,
    );
  });

  testWidgets(
    'failure + onRetry: str.retry FilledButton 12px below, taps fire',
    (tester) async {
      var taps = 0;
      await tester.pumpWidget(
        host(AdawyStatusView(failureText: 'F', onRetry: () => taps++)),
      );
      final str = AppStrings('ar');
      expect(find.text('F'), findsOneWidget);
      expect(find.widgetWithText(FilledButton, str.retry), findsOneWidget);

      final failureRect = tester.getRect(find.text('F'));
      final buttonRect = tester.getRect(find.byType(FilledButton));
      expect(buttonRect.top - failureRect.bottom, 12);

      await tester.tap(find.byType(FilledButton));
      await tester.pump();
      expect(taps, 1);
    },
  );

  testWidgets('failureStyle is applied to the failure text', (tester) async {
    const style = TextStyle(fontSize: 30, fontWeight: FontWeight.bold);
    await tester.pumpWidget(
      host(const AdawyStatusView(failureText: 'F', failureStyle: style)),
    );
    final text = tester.widget<Text>(find.text('F'));
    expect(text.style, style);
  });
}
