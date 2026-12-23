import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roadway_icons/roadway_icons.dart';

Widget _host(Widget child, {IconThemeData? theme}) => Directionality(
  textDirection: TextDirection.ltr,
  child: IconTheme(
    data: theme ?? const IconThemeData(size: 24, color: Color(0xFF000000)),
    child: Center(child: child),
  ),
);

List<TextSpan> _glyphSpans(WidgetTester tester) => tester
    .widgetList<RichText>(
      find.descendant(
        of: find.byType(DuotoneIcon),
        matching: find.byType(RichText),
      ),
    )
    .map((t) => t.text as TextSpan)
    .toList();

void main() {
  testWidgets('stacks the secondary glyph under the primary glyph', (
    tester,
  ) async {
    const primary = Color(0xFF0A7A6B);
    const secondary = Color(0xFFFFA000);
    await tester.pumpWidget(
      _host(
        const DuotoneIcon(
          RoadwayIcons.car,
          size: 40,
          color: primary,
          secondaryColor: secondary,
        ),
      ),
    );

    final spans = _glyphSpans(tester);
    expect(spans, hasLength(2));
    // Paint order: first child is painted first (underneath).
    expect(spans[0].text!.runes.single, RoadwayIcons.car.secondary.codePoint);
    expect(spans[0].style!.color, secondary);
    expect(spans[1].text!.runes.single, RoadwayIcons.car.primary.codePoint);
    expect(spans[1].style!.color, primary);
    for (final span in spans) {
      expect(span.style!.fontFamily, 'packages/roadway_icons/RoadwayIcons');
      expect(span.style!.fontSize, 40);
      expect(span.style!.height, 1.0);
    }
    expect(tester.getSize(find.byType(DuotoneIcon)), const Size(40, 40));
    // Both layers occupy exactly the same box.
    final boxes = find.descendant(
      of: find.byType(DuotoneIcon),
      matching: find.byType(RichText),
    );
    expect(tester.getRect(boxes.at(0)), tester.getRect(boxes.at(1)));
  });

  testWidgets('derives size and colors from IconTheme', (tester) async {
    const themeColor = Color(0xFF3366FF);
    await tester.pumpWidget(
      _host(
        const DuotoneIcon(RoadwayIcons.house),
        theme: const IconThemeData(size: 32, color: themeColor),
      ),
    );

    final spans = _glyphSpans(tester);
    expect(spans[1].style!.color, themeColor);
    expect(
      spans[0].style!.color,
      themeColor.withValues(alpha: kDuotoneSecondaryOpacity),
    );
    expect(spans[0].style!.fontSize, 32);
    expect(tester.getSize(find.byType(DuotoneIcon)), const Size(32, 32));
  });

  testWidgets('applies IconTheme opacity to both layers', (tester) async {
    await tester.pumpWidget(
      _host(
        const DuotoneIcon(RoadwayIcons.star),
        theme: const IconThemeData(color: Color(0xFF000000), opacity: 0.5),
      ),
    );

    final spans = _glyphSpans(tester);
    expect(spans[1].style!.color!.a, closeTo(0.5, 0.01));
    expect(
      spans[0].style!.color!.a,
      closeTo(0.5 * kDuotoneSecondaryOpacity, 0.01),
    );
  });

  testWidgets('exposes a single semantics label', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      _host(const DuotoneIcon(RoadwayIcons.bell, semanticLabel: 'Alertas')),
    );
    expect(find.bySemanticsLabel('Alertas'), findsOneWidget);
    handle.dispose();
  });

  testWidgets('null icon keeps the box size', (tester) async {
    await tester.pumpWidget(_host(const DuotoneIcon(null, size: 20)));
    expect(tester.getSize(find.byType(DuotoneIcon)), const Size(20, 20));
    expect(_glyphSpans(tester), isEmpty);
  });

  testWidgets('primary glyph works in a plain Icon', (tester) async {
    await tester.pumpWidget(_host(Icon(RoadwayIcons.gear.primary)));
    final text = tester.widget<RichText>(find.byType(RichText)).text;
    expect(text.toPlainText().runes.single, 0xE000 + 2 * 38);
  });
}
