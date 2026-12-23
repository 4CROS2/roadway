import 'dart:io';
import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:roadway/src/features/vehicle/presentation/model/glb_mesh.dart';

void main() {
  final Uint8List glb = File('assets/models/nissan_qashqai_2022_lod.glb')
      .readAsBytesSync();

  test('reads the Qashqai in metres, front along +x, on the ground', () {
    final List<GlbPart> parts = GlbMesh.parse(glb);
    double minX = 0, maxX = 0, minY = 1, maxY = 0;
    for (final GlbPart part in parts) {
      for (int i = 0; i < part.positions.length; i += 3) {
        minX = part.positions[i] < minX ? part.positions[i] : minX;
        maxX = part.positions[i] > maxX ? part.positions[i] : maxX;
        minY = part.positions[i + 1] < minY ? part.positions[i + 1] : minY;
        maxY = part.positions[i + 1] > maxY ? part.positions[i + 1] : maxY;
      }
    }
    expect(maxX - minX, closeTo(4.5, 0.1));
    expect(minY, closeTo(0, 0.02));
    expect(maxY, closeTo(1.67, 0.05));
    expect(parts.map((GlbPart p) => p.material), contains('paint'));
  });

  test('repaints the body and keeps the file valid', () {
    final Uint8List red = GlbMesh.repaint(
      glb,
      'paint',
      const Color(0xFFCC0000),
    );
    final GlbPart body = GlbMesh.parse(red)
        .firstWhere((GlbPart p) => p.material == 'paint');
    expect(body.color.r, closeTo(0.8, 0.01));
    expect(body.color.g, closeTo(0, 0.01));
    expect(ByteData.sublistView(red).getUint32(8, Endian.little), red.length);
  });
}
