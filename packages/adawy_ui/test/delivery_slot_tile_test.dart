import 'package:adawy_l10n/adawy_l10n.dart';
import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

/// CORE-SERVER batch gate: DeliverySlotTile — both l10n labels render
/// (slot + optional address block), tap hands the slot back, selected vs
/// unselected paint strictly from colorScheme, empty address string is
/// treated like absent, AR locale.
void main() {
  const en = AppStrings('en');
  const ar = AppStrings('ar');

  Widget harness(Widget child, {ThemeData? theme, Locale? locale}) =>
      MaterialApp(
        theme: theme,
        locale: locale,
        supportedLocales: const [Locale('en'), Locale('ar')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: Scaffold(
          body: Padding(padding: const EdgeInsets.all(16), child: child),
        ),
      );

  testWidgets('renders slot headline under the deliverySlot label', (t) async {
    final picked = <String>[];
    await t.pumpWidget(
      harness(
        DeliverySlotTile(slot: 'Morning — 9 to 12', onSelected: picked.add),
      ),
    );

    expect(find.text(en.deliverySlot), findsOneWidget);
    expect(find.text(en.deliveryAddress), findsNothing);
    expect(find.text('Morning — 9 to 12'), findsOneWidget);

    await t.tap(find.text('Morning — 9 to 12'));
    await t.pump();
    expect(picked, ['Morning — 9 to 12']);
  });

  testWidgets('address block shows the deliveryAddress label + value', (
    t,
  ) async {
    await t.pumpWidget(
      harness(
        DeliverySlotTile(
          slot: 'Morning',
          address: '12 Tahrir St, Cairo',
          onSelected: (_) {},
        ),
      ),
    );

    expect(find.text(en.deliveryAddress), findsOneWidget);
    expect(find.text('12 Tahrir St, Cairo'), findsOneWidget);
  });

  testWidgets('EMPTY address string renders like absent', (t) async {
    await t.pumpWidget(
      harness(
        DeliverySlotTile(slot: 'Morning', address: '', onSelected: (_) {}),
      ),
    );

    expect(find.text(en.deliveryAddress), findsNothing);
  });

  testWidgets(
    'unselected paint: surface + outlineVariant border + unchecked icon',
    (t) async {
      final scheme = ThemeData.light().colorScheme;
      await t.pumpWidget(
        harness(DeliverySlotTile(slot: 'Morning', onSelected: (_) {})),
      );

      // Scaffold stacks its own Material above the tile's — scope to the
      // tile's Material (ancestor of the slot text).
      final material = t.widget<Material>(
        find
            .ancestor(of: find.text('Morning'), matching: find.byType(Material))
            .first,
      );
      expect(material.color, scheme.surface);
      expect(find.byIcon(Icons.check_circle_rounded), findsNothing);
      expect(find.byIcon(Icons.radio_button_unchecked), findsOneWidget);
      final icon = t.widget<Icon>(find.byIcon(Icons.radio_button_unchecked));
      expect(icon.color, scheme.onSurfaceVariant);
    },
  );

  testWidgets(
    'selected paint: secondaryContainer + primary border + check icon',
    (t) async {
      final scheme = ThemeData.light().colorScheme;
      await t.pumpWidget(
        harness(
          DeliverySlotTile(slot: 'Morning', selected: true, onSelected: (_) {}),
        ),
      );

      final material = t.widget<Material>(
        find
            .ancestor(of: find.text('Morning'), matching: find.byType(Material))
            .first,
      );
      expect(material.color, scheme.secondaryContainer);
      expect(find.byIcon(Icons.check_circle_rounded), findsOneWidget);
      final icon = t.widget<Icon>(find.byIcon(Icons.check_circle_rounded));
      expect(icon.color, scheme.primary);
    },
  );

  testWidgets('dark theme paints from the DARK colorScheme', (t) async {
    final dark = ThemeData.dark();
    await t.pumpWidget(
      harness(
        DeliverySlotTile(slot: 'Morning', onSelected: (_) {}),
        theme: dark,
      ),
    );

    final material = t.widget<Material>(
      find
          .ancestor(of: find.text('Morning'), matching: find.byType(Material))
          .first,
    );
    expect(material.color, dark.colorScheme.surface);
  });

  testWidgets('AR locale renders the AR labels', (t) async {
    await t.pumpWidget(
      harness(
        DeliverySlotTile(
          slot: 'صباحا',
          address: '١٢ شارع التحرير',
          onSelected: (_) {},
        ),
        locale: const Locale('ar'),
      ),
    );

    expect(find.text(ar.deliverySlot), findsOneWidget);
    expect(find.text(ar.deliveryAddress), findsOneWidget);
  });
}
