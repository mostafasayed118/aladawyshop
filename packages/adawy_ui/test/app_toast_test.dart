import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// The house toast (2026-11-08): tone → surface pair, action wiring, the
/// single-toast replacement rule, and the no-Scaffold degradation. Colors are
/// asserted through the theme's ColorScheme (HARD RULE 2: no hardcoded
/// surface/text colors), never by literal ARGB.
void main() {
  Widget host(Widget child, {ThemeData? theme}) => MaterialApp(
    theme: theme ?? ThemeData.light(),
    home: Scaffold(body: Builder(builder: (_) => child)),
  );

  Future<void> tapAndPump(WidgetTester t, VoidCallback action) async {
    action.call();
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));
  }

  testWidgets('info toast uses the inverse surface and shows the message', (
    t,
  ) async {
    final scheme = ThemeData.light().colorScheme;
    late BuildContext ctx;
    await t.pumpWidget(
      host(
        Builder(
          builder: (c) {
            ctx = c;
            return const SizedBox.shrink();
          },
        ),
      ),
    );

    await tapAndPump(t, () => showAppToast(ctx, 'تم الحفظ'));
    expect(find.text('تم الحفظ'), findsOneWidget);

    final bar = t.widget<SnackBar>(find.byType(SnackBar));
    expect(bar.backgroundColor, scheme.inverseSurface);
    expect(bar.behavior, SnackBarBehavior.floating);
    expect(bar.action, isNull);
  });

  testWidgets(
    'success toast carries the tick; error toast uses errorContainer',
    (t) async {
      final scheme = ThemeData.light().colorScheme;
      late BuildContext ctx;
      await t.pumpWidget(
        host(
          Builder(
            builder: (c) {
              ctx = c;
              return const SizedBox.shrink();
            },
          ),
        ),
      );

      await tapAndPump(
        t,
        () => showAppToast(ctx, 'تم', tone: AppToastTone.success),
      );
      expect(find.byIcon(Icons.check_circle_outline_rounded), findsOneWidget);
      expect(
        t.widget<SnackBar>(find.byType(SnackBar)).backgroundColor,
        scheme.inverseSurface,
      );

      await tapAndPump(
        t,
        () => showAppToast(ctx, 'فشل', tone: AppToastTone.error),
      );
      expect(find.byIcon(Icons.error_outline_rounded), findsOneWidget);
      expect(
        t.widget<SnackBar>(find.byType(SnackBar)).backgroundColor,
        scheme.errorContainer,
      );
    },
  );

  testWidgets('action label + callback are wired (View cart pattern)', (
    t,
  ) async {
    var tapped = 0;
    late BuildContext ctx;
    await t.pumpWidget(
      host(
        Builder(
          builder: (c) {
            ctx = c;
            return const SizedBox.shrink();
          },
        ),
      ),
    );

    await tapAndPump(
      t,
      () => showAppToast(
        ctx,
        'أُضيف للعربة',
        actionLabel: 'اعرض العربة',
        onAction: () => tapped++,
      ),
    );
    expect(find.text('اعرض العربة'), findsOneWidget);
    await t.tap(find.text('اعرض العربة'));
    await t.pump();
    expect(tapped, 1);
  });

  testWidgets('hideCurrent replaces instead of queueing a backlog', (t) async {
    late BuildContext ctx;
    await t.pumpWidget(
      host(
        Builder(
          builder: (c) {
            ctx = c;
            return const SizedBox.shrink();
          },
        ),
      ),
    );

    await tapAndPump(t, () => showAppToast(ctx, 'one'));
    await tapAndPump(t, () => showAppToast(ctx, 'two'));
    await tapAndPump(t, () => showAppToast(ctx, 'three'));
    // Only the last message is on screen; the earlier two were replaced.
    expect(find.text('three'), findsOneWidget);
    expect(find.byType(SnackBar), findsOneWidget);
  });

  testWidgets('no Scaffold ancestor: silently drops (never throws)', (t) async {
    late BuildContext ctx;
    await t.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (c) {
            ctx = c;
            return const SizedBox.shrink();
          },
        ),
      ),
    );
    expect(() => showAppToast(ctx, 'no scaffold'), returnsNormally);
    await t.pump();
    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets('dark theme still resolves both surfaces from the scheme', (
    t,
  ) async {
    final theme = ThemeData.dark();
    final scheme = theme.colorScheme;
    late BuildContext ctx;
    await t.pumpWidget(
      host(
        Builder(
          builder: (c) {
            ctx = c;
            return const SizedBox.shrink();
          },
        ),
        theme: theme,
      ),
    );
    await tapAndPump(
      t,
      () => showAppToast(ctx, 'خطأ', tone: AppToastTone.error),
    );
    expect(
      t.widget<SnackBar>(find.byType(SnackBar)).backgroundColor,
      scheme.errorContainer,
    );
  });
}
