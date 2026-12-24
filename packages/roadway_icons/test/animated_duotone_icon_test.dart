import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roadway_icons/roadway_icons.dart';

const Color rest = Color(0xFF888888);
const Color accent = Color(0xFF2458D8);

Widget host(bool selected, {bool still = false}) => MediaQuery(
  data: MediaQueryData(disableAnimations: still),
  child: Directionality(
    textDirection: TextDirection.ltr,
    child: Center(
      child: AnimatedDuotoneIcon(
        RoadwayIcons.house,
        selected: selected,
        color: rest,
        selectedColor: accent,
        semanticLabel: 'Inicio',
      ),
    ),
  ),
);

List<Icon> layers(WidgetTester tester) =>
    tester.widgetList<Icon>(find.byType(Icon)).toList();

void main() {
  testWidgets('selecting tints both layers once the animation ends', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(host(false));
    expect(layers(tester).last.color, rest);

    await tester.pumpWidget(host(true));
    await tester.pump(const Duration(milliseconds: 100));
    // Mid-way: neither the rest nor the selected color yet.
    expect(layers(tester).last.color, isNot(anyOf(rest, accent)));

    await tester.pumpAndSettle();
    expect(layers(tester).last.color, accent);
    expect(
      layers(tester).first.color,
      accent.withValues(alpha: accent.a * kDuotoneSecondaryOpacity),
    );
  });

  testWidgets('pops while being selected and settles at its size', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(host(false));
    await tester.pumpWidget(host(true));
    await tester.pump(const Duration(milliseconds: 120));
    final double popped = tester
        .widget<Transform>(find.byType(Transform).first)
        .transform
        .getMaxScaleOnAxis();
    expect(popped, greaterThan(1.05));
    await tester.pumpAndSettle();
    final double settled = tester
        .widget<Transform>(find.byType(Transform).first)
        .transform
        .getMaxScaleOnAxis();
    expect(settled, closeTo(1, 0.001));
  });

  testWidgets('without animations it changes at once', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(host(false, still: true));
    await tester.pumpWidget(host(true, still: true));
    await tester.pump();
    expect(layers(tester).last.color, accent);
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('announces its label and selection', (WidgetTester tester) async {
    final SemanticsHandle semantics = tester.ensureSemantics();
    await tester.pumpWidget(host(true));
    expect(
      tester.getSemantics(find.byType(AnimatedDuotoneIcon)),
      matchesSemantics(
        label: 'Inicio',
        isSelected: true,
        hasSelectedState: true,
      ),
    );
    semantics.dispose();
  });
}
