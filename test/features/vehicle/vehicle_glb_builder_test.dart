import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:roadway/src/features/vehicle/presentation/model/vehicle_glb_builder.dart';
import 'package:roadway/src/features/vehicle/presentation/model/vehicle_silhouette.dart';

Map<String, Object?> readJson(Uint8List glb) {
  final ByteData data = ByteData.sublistView(glb);
  final int jsonLength = data.getUint32(12, Endian.little);
  return jsonDecode(utf8.decode(glb.sublist(20, 20 + jsonLength)))
      as Map<String, Object?>;
}

void main() {
  final Uint8List glb = VehicleGlbBuilder(
    VehicleSilhouette.toyotaCorollaCross,
    const Color(0xFF24477F),
  ).build();

  test('writes a valid glTF 2.0 binary container', () {
    final ByteData data = ByteData.sublistView(glb);
    expect(data.getUint32(0, Endian.little), 0x46546C67);
    expect(data.getUint32(4, Endian.little), 2);
    expect(data.getUint32(8, Endian.little), glb.length);
    expect(glb.length % 4, 0);
  });

  test('has paint, glass, lights, tyres and rims', () {
    final List<Object?> materials =
        readJson(glb)['materials']! as List<Object?>;
    final Set<String> names = <String>{
      for (final Object? m in materials)
        (m! as Map<String, Object?>)['name']! as String,
    };
    expect(
      names,
      containsAll(<String>[
        'paint',
        'glass',
        'tyre',
        'rim',
        'headlight',
        'taillight',
      ]),
    );
  });

  test('is the size of a Corolla Cross, front along +x', () {
    final Map<String, Object?> json = readJson(glb);
    final List<Object?> accessors = json['accessors']! as List<Object?>;
    double minX = 0, maxX = 0, maxY = 0, maxZ = 0;
    for (final Object? a in accessors) {
      final Map<String, Object?> accessor = a! as Map<String, Object?>;
      final List<Object?>? min = accessor['min'] as List<Object?>?;
      final List<Object?>? max = accessor['max'] as List<Object?>?;
      if (min == null || max == null) continue;
      minX = minX < (min[0]! as num) ? minX : (min[0]! as num).toDouble();
      maxX = maxX > (max[0]! as num) ? maxX : (max[0]! as num).toDouble();
      maxY = maxY > (max[1]! as num) ? maxY : (max[1]! as num).toDouble();
      maxZ = maxZ > (max[2]! as num) ? maxZ : (max[2]! as num).toDouble();
    }
    expect(maxX - minX, closeTo(4.47, 0.05));
    expect(maxY, closeTo(1.62, 0.02));
    expect(maxZ * 2, closeTo(1.83, 0.03));
  });
}
