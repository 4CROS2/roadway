// Exports the app icon from RoadwayMarkPainter:
//
//   fvm flutter test tool/icon/export_icon_test.dart
//   fvm dart run flutter_launcher_icons
//
// Writes assets/icon/: the iOS icon (full bleed, no transparency) and its
// dark variant, the Android adaptive foreground and its monochrome (themed)
// layer; and the in-app logo, assets/png/ic_roadway.png.
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roadway/src/features/splash/presentation/widgets/roadway_mark.dart';

Future<void> export(String path, int size, CustomPainter painter) async {
  final ui.PictureRecorder recorder = ui.PictureRecorder();
  final Canvas canvas = Canvas(recorder);
  painter.paint(canvas, Size.square(size.toDouble()));
  final ui.Image image = await recorder.endRecording().toImage(size, size);
  final ByteData? png = await image.toByteData(format: ui.ImageByteFormat.png);
  File(path)
    ..createSync(recursive: true)
    ..writeAsBytesSync(png!.buffer.asUint8List());
}

void main() {
  test('exports the app icon', () async {
    await export(
      'assets/icon/icon.png',
      1024,
      RoadwayMarkPainter(background: RoadwayMarkColors.paper),
    );
    // Adaptive icons crop to a circle of 61 % of the layer: the map's
    // corners stay inside it.
    await export(
      'assets/icon/foreground.png',
      1024,
      RoadwayMarkPainter(scale: 0.72),
    );
    await export(
      'assets/icon/monochrome.png',
      1024,
      RoadwayMarkPainter(scale: 0.66, monochrome: true),
    );
    // iOS dark appearance: the system draws its own dark tile.
    await export('assets/icon/icon_dark.png', 1024, RoadwayMarkPainter());
    // The logo inside the app.
    await export('assets/png/ic_roadway.png', 1024, RoadwayMarkPainter());
  });

  test('exports the launch animation as a filmstrip, for review', () async {
    const int frames = 8;
    const int size = 200;
    final ui.PictureRecorder recorder = ui.PictureRecorder();
    final Canvas canvas = Canvas(recorder);
    for (int i = 0; i < frames; i++) {
      final double t = (i + 1) / frames;
      double phase(double from, double to) =>
          ((t - from) / (to - from)).clamp(0.0, 1.0);
      canvas.save();
      canvas.translate(i * size.toDouble(), 0);
      RoadwayMarkPainter(
        background: RoadwayMarkColors.paper,
        frame: RoadwayMarkFrame(
          unfold: phase(0, 0.45),
          start: phase(0.35, 0.6),
          route: phase(0.45, 0.85),
          flag: phase(0.75, 1),
        ),
      ).paint(canvas, const Size.square(200));
      canvas.restore();
    }
    final ui.Image image = await recorder.endRecording().toImage(
      frames * size,
      size,
    );
    final ByteData? png = await image.toByteData(
      format: ui.ImageByteFormat.png,
    );
    File('build/splash_filmstrip.png')
      ..createSync(recursive: true)
      ..writeAsBytesSync(png!.buffer.asUint8List());
  });
}
