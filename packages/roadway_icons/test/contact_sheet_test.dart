@Tags(['golden'])
library;

import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roadway_icons/roadway_icons.dart';

/// Renders every icon so primary/secondary alignment can be eyeballed.
///
/// Row pairs: the default duotone look, then a debug look with the fill in
/// opaque orange under a black outline. Icons follow `tool/icons.txt` order.
/// Update with `flutter test --update-goldens test/contact_sheet_test.dart`.
void main() {
  setUpAll(() async {
    final loader = FontLoader('packages/roadway_icons/RoadwayIcons')
      ..addFont(
        Future.value(
          ByteData.sublistView(
            File('fonts/RoadwayIcons.ttf').readAsBytesSync(),
          ),
        ),
      );
    await loader.load();
  });

  testWidgets(
    'contact sheet',
    (tester) async {
      const columns = 10;
      const cell = 64.0;
      final icons = RoadwayIcons.values.values.toList();
      final rows = (icons.length / columns).ceil();
      final size = Size(columns * cell, rows * 2 * cell);
      tester.view
        ..physicalSize = size
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      Widget grid(Color primary, Color secondary) => Wrap(
        children: [
          for (final icon in icons)
            SizedBox.square(
              dimension: cell,
              child: Center(
                child: DuotoneIcon(
                  icon,
                  size: 48,
                  color: primary,
                  secondaryColor: secondary,
                ),
              ),
            ),
        ],
      );

      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: RepaintBoundary(
            child: ColoredBox(
              color: const Color(0xFFFFFFFF),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  grid(const Color(0xFF0A6E62), const Color(0x400A6E62)),
                  grid(const Color(0xFF000000), const Color(0xFFFF8A00)),
                ],
              ),
            ),
          ),
        ),
      );

      await expectLater(
        find.byType(RepaintBoundary).first,
        matchesGoldenFile('goldens/contact_sheet.png'),
      );
    },
    // Glyph rasterization differs across platforms; the golden is macOS-made.
    skip: !Platform.isMacOS,
  );
}
