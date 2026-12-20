import 'dart:io';
import 'dart:typed_data';
import 'dart:ui';

import 'package:roadway/src/features/vehicle/domain/entity/vehicle.dart';
import 'package:roadway/src/features/vehicle/presentation/model/vehicle_glb_builder.dart';
import 'package:roadway/src/features/vehicle/presentation/model/vehicle_silhouette.dart';

/// Writes each vehicle's generated .glb once per model and paint, so maps can
/// load it by file URI.
abstract final class VehicleModelFiles {
  static final Map<String, Future<Uri>> _files = <String, Future<Uri>>{};

  static Future<Uri> uriFor(Vehicle vehicle) {
    final String key =
        '${vehicle.make}-${vehicle.model}-${vehicle.paintArgb.toRadixString(16)}'
            .toLowerCase()
            .replaceAll(RegExp('[^a-z0-9-]'), '-');
    return _files.putIfAbsent(key, () => _write(key, vehicle));
  }

  static Future<Uri> _write(String key, Vehicle vehicle) async {
    final Uint8List glb = VehicleGlbBuilder(
      VehicleSilhouettes.of(vehicle),
      Color(vehicle.paintArgb),
    ).build();
    final Directory directory = Directory(
      '${Directory.systemTemp.path}/roadway-vehicles',
    );
    await directory.create(recursive: true);
    final File file = File('${directory.path}/$key.glb');
    await file.writeAsBytes(glb, flush: true);
    return file.uri;
  }
}
