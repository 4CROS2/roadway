import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roadway/injection_container.dart';
import 'package:roadway/src/core/platform/haptics.dart';
import 'package:roadway/src/core/theme/roadway_palette.dart';
import 'package:roadway/src/features/shell/presentation/widgets/roadway_tab_bar.dart';
import 'package:roadway_icons/roadway_icons.dart';
import 'package:roadway_native_navigation/roadway_native_navigation.dart';

class _SilentHaptics implements Haptics {
  @override
  void impact() {}

  @override
  void selection() {}
}

const List<NativeNavigationItem> _items = <NativeNavigationItem>[
  NativeNavigationItem(label: 'Inicio', icon: NativeNavigationIcon.home),
  NativeNavigationItem(label: 'Buscar', icon: NativeNavigationIcon.search),
  NativeNavigationItem(label: 'Perfil', icon: NativeNavigationIcon.favorites),
];

Widget _bar({
  required int selected,
  required ValueChanged<int> onSelected,
  Brightness brightness = Brightness.light,
}) => MaterialApp(
  theme: ThemeData(
    brightness: brightness,
    extensions: <ThemeExtension<dynamic>>[
      if (brightness == Brightness.light)
        RoadwayPalette.light
      else
        RoadwayPalette.dark,
    ],
  ),
  home: MediaQuery(
    data: const MediaQueryData(
      size: Size(400, 800),
      padding: EdgeInsets.only(bottom: 24),
      disableAnimations: true,
    ),
    child: Scaffold(
      extendBody: true,
      body: const SizedBox.expand(),
      bottomNavigationBar: RoadwayTabBar(
        items: _items,
        icons: const <DuotoneIconData?>[RoadwayIcons.house],
        selectedIndex: selected,
        onSelected: onSelected,
      ),
    ),
  ),
);

void main() {
  setUpAll(() {
    if (!sl.isRegistered<Haptics>()) {
      sl.registerSingleton<Haptics>(_SilentHaptics());
    }
  });

  testWidgets('paints every item with its label', (WidgetTester tester) async {
    await tester.pumpWidget(_bar(selected: 0, onSelected: (_) {}));
    for (final NativeNavigationItem item in _items) {
      expect(find.text(item.label), findsOneWidget);
    }
  });

  testWidgets('tapping another tab reports it; the open one does not', (
    WidgetTester tester,
  ) async {
    final List<int> taps = <int>[];
    await tester.pumpWidget(_bar(selected: 0, onSelected: taps.add));
    await tester.tap(find.text('Buscar'));
    await tester.tap(find.text('Inicio'));
    expect(taps, <int>[1]);
  });

  testWidgets('the indicator sits under the selected tab', (
    WidgetTester tester,
  ) async {
    for (final int selected in <int>[0, 2, 1]) {
      await tester.pumpWidget(_bar(selected: selected, onSelected: (_) {}));
      await tester.pumpAndSettle();
      final Rect indicator = tester.getRect(
        find.byKey(RoadwayTabBar.indicatorKey),
      );
      final double label = tester
          .getCenter(find.text(_items[selected].label))
          .dx;
      expect(indicator.left, lessThan(label));
      expect(indicator.right, greaterThan(label));
      expect(indicator.center.dx, moreOrLessEquals(label, epsilon: 1));
    }
  });

  testWidgets('floats clear of the edges and the gesture area', (
    WidgetTester tester,
  ) async {
    tester.view
      ..physicalSize = const Size(400, 800)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_bar(selected: 0, onSelected: (_) {}));
    final Rect capsule = tester.getRect(
      find.descendant(
        of: find.byType(RoadwayTabBar),
        matching: find.byType(ClipRRect),
      ),
    );
    expect(capsule.left, RoadwayTabBar.sideMargin);
    expect(capsule.right, 400 - RoadwayTabBar.sideMargin);
    expect(capsule.height, RoadwayTabBar.height);
    expect(capsule.bottom, 800 - RoadwayTabBar.bottomMarginFor(24));
    expect(RoadwayTabBar.extentFor(24), RoadwayTabBar.height + 32);
  });

  testWidgets('tabs are selectable buttons with their label, large enough', (
    WidgetTester tester,
  ) async {
    final SemanticsHandle semantics = tester.ensureSemantics();
    await tester.pumpWidget(_bar(selected: 1, onSelected: (_) {}));
    expect(
      tester.getSemantics(find.bySemanticsLabel('Buscar')),
      isSemantics(label: 'Buscar', isButton: true, isSelected: true),
    );
    expect(
      tester.getSemantics(find.bySemanticsLabel('Inicio')),
      isSemantics(label: 'Inicio', isButton: true, isSelected: false),
    );
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    semantics.dispose();
  });

  testWidgets('renders in the dark theme', (WidgetTester tester) async {
    await tester.pumpWidget(
      _bar(selected: 0, onSelected: (_) {}, brightness: Brightness.dark),
    );
    expect(tester.takeException(), isNull);
    expect(find.byType(BackdropFilter), findsOneWidget);
  });
}
