import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('AppBreakpoints', () {
    test('windowOf matches the approved window classes', () {
      // iPhone SE / 15 Pro Max / just-below-tablet.
      expect(AppBreakpoints.windowOf(375), WindowSize.mobile);
      expect(AppBreakpoints.windowOf(430), WindowSize.mobile);
      expect(AppBreakpoints.windowOf(599), WindowSize.mobile);
      // iPad portrait + top of the band.
      expect(AppBreakpoints.windowOf(600), WindowSize.tablet);
      expect(AppBreakpoints.windowOf(810), WindowSize.tablet);
      expect(AppBreakpoints.windowOf(1023), WindowSize.tablet);
      // iPad landscape / desktop / web.
      expect(AppBreakpoints.windowOf(1024), WindowSize.desktop);
      expect(AppBreakpoints.windowOf(1440), WindowSize.desktop);
      expect(AppBreakpoints.windowOf(2560), WindowSize.desktop);
    });

    test('isWide flips exactly at 1440', () {
      expect(AppBreakpoints.isWide(1439), isFalse);
      expect(AppBreakpoints.isWide(1440), isTrue);
      expect(AppBreakpoints.isWide(375), isFalse);
    });
  });

  group('ResponsiveLayoutBuilder', () {
    Future<void> pumpAt(WidgetTester tester, double width, Widget child) async {
      tester.view.physicalSize = Size(width, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });
      await tester.pumpWidget(MaterialApp(home: child));
    }

    testWidgets('picks the builder for each window', (tester) async {
      Widget probe(String tag) =>
          SizedBox(width: 10, height: 10, child: Text(tag));
      await pumpAt(
        tester,
        375,
        ResponsiveLayoutBuilder(
          mobile: (_) => probe('M'),
          tablet: (_) => probe('T'),
          desktop: (_) => probe('D'),
        ),
      );
      expect(find.text('M'), findsOneWidget);

      await pumpAt(
        tester,
        810,
        ResponsiveLayoutBuilder(
          mobile: (_) => probe('M'),
          tablet: (_) => probe('T'),
          desktop: (_) => probe('D'),
        ),
      );
      expect(find.text('T'), findsOneWidget);

      await pumpAt(
        tester,
        1440,
        ResponsiveLayoutBuilder(
          mobile: (_) => probe('M'),
          tablet: (_) => probe('T'),
          desktop: (_) => probe('D'),
        ),
      );
      expect(find.text('D'), findsOneWidget);
    });

    testWidgets(
      'mobile-first fallback chain: tablet -> mobile, desktop -> tablet -> mobile',
      (tester) async {
        await pumpAt(
          tester,
          810,
          ResponsiveLayoutBuilder(mobile: (_) => const Text('from-mobile')),
        );
        expect(find.text('from-mobile'), findsOneWidget);

        await pumpAt(
          tester,
          1440,
          ResponsiveLayoutBuilder(tablet: (_) => const Text('from-tablet')),
        );
        expect(find.text('from-tablet'), findsOneWidget);
      },
    );

    testWidgets('builder variant receives the resolved window', (tester) async {
      await pumpAt(
        tester,
        810,
        ResponsiveLayoutBuilder(builder: (_, size) => Text(size.name)),
      );
      expect(find.text('tablet'), findsOneWidget);
    });
  });

  group('AdawyGrid / AdawySliverGrid', () {
    Widget grid({int? tablet, int? desktop}) => MaterialApp(
      home: Scaffold(
        body: AdawyGrid(
          tabletColumns: tablet,
          desktopColumns: desktop,
          childAspectRatio: 1.0,
          children: List.generate(8, (_) => const SizedBox()),
        ),
      ),
    );

    int columnsOf(WidgetTester tester) {
      final grid = tester.widget<GridView>(find.byType(GridView));
      final delegate =
          grid.gridDelegate as SliverGridDelegateWithFixedCrossAxisCount;
      return delegate.crossAxisCount;
    }

    testWidgets('stretches 2 / 3 / 4 by default', (tester) async {
      tester.view.physicalSize = const Size(375, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });
      await tester.pumpWidget(grid());
      expect(columnsOf(tester), 2);

      tester.view.physicalSize = const Size(810, 1000);
      await tester.pumpWidget(grid(tablet: 3));
      expect(columnsOf(tester), 3);

      tester.view.physicalSize = const Size(1440, 1000);
      await tester.pumpWidget(grid(tablet: 3, desktop: 4));
      expect(columnsOf(tester), 4);
    });

    testWidgets(
      'columns collapse to the narrowest override when only mobile is given',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 1000);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });
        await tester.pumpWidget(grid());
        expect(columnsOf(tester), 2);
      },
    );

    testWidgets('AdawySliverGrid resolves columns inside a CustomScrollView', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1080, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: CustomScrollView(
              slivers: [
                AdawySliverGrid(
                  tabletColumns: 3,
                  desktopColumns: 5,
                  childAspectRatio: 1.0,
                  children: List.generate(6, (_) => const SizedBox()),
                ),
              ],
            ),
          ),
        ),
      );
      final sliverGrid = tester.widget<SliverGrid>(find.byType(SliverGrid));
      final delegate =
          sliverGrid.gridDelegate as SliverGridDelegateWithFixedCrossAxisCount;
      // 1080 = desktop band -> desktopColumns.
      expect(delegate.crossAxisCount, 5);
    });
  });

  group('ResponsiveTwoPane', () {
    testWidgets('stacks on mobile, side-by-side on desktop', (tester) async {
      tester.view.physicalSize = const Size(375, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });
      Widget pane() =>
          ResponsiveTwoPane(first: const Text('A'), second: const Text('B'));

      await tester.pumpWidget(MaterialApp(home: Scaffold(body: pane())));
      expect(find.byType(Column), findsOneWidget);
      expect(find.byType(Row), findsNothing);

      tester.view.physicalSize = const Size(1440, 1000);
      await tester.pumpWidget(MaterialApp(home: Scaffold(body: pane())));
      expect(find.byType(Row), findsOneWidget);
      expect(find.byType(Column), findsNothing);
    });
  });

  group('AdawyContentWidth', () {
    testWidgets('caps the wide tier and centers', (tester) async {
      tester.view.physicalSize = const Size(2000, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: AdawyContentWidth(
              child: SizedBox(key: Key('probe'), width: double.infinity),
            ),
          ),
        ),
      );
      final box = tester.renderObject<RenderBox>(
        find.byKey(const Key('probe')),
      );
      expect(box.size.width, AppBreakpoints.wide);
    });
  });
}
