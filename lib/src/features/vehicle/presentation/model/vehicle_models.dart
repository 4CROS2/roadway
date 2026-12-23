import 'dart:isolate';

import 'package:flutter/services.dart';
import 'package:roadway/src/features/vehicle/domain/entity/vehicle.dart';
import 'package:roadway/src/features/vehicle/presentation/model/glb_mesh.dart';

/// A real 3D model of a vehicle, bundled as glTF in metres with its front
/// along +x and y up, with the body material named [paintMaterial] so it can
/// take the traveller's color.
final class VehicleModelAsset {
  const VehicleModelAsset({
    required this.asset,
    required this.previewAsset,
    required this.credit,
    this.paintMaterial = 'paint',
  });

  /// Full detail, for the map.
  final String asset;

  /// A lighter version for the on-screen viewer.
  final String previewAsset;

  /// Attribution the model's license requires wherever it is shown.
  final String credit;
  final String paintMaterial;
}

/// The real models Roadway ships, by make and model. Vehicles without one
/// fall back to the generated silhouette.
abstract final class VehicleModels {
  static const Map<String, VehicleModelAsset> _byModel =
      <String, VehicleModelAsset>{
        'nissan qashqai': VehicleModelAsset(
          asset: 'assets/models/nissan_qashqai_2022.glb',
          previewAsset: 'assets/models/nissan_qashqai_2022_lod.glb',
          credit:
              'Modelo 3D: «2022 Nissan Qashqai», de tonielpro520 '
              '(CC BY 4.0), simplificado',
        ),
      };

  static VehicleModelAsset? of(Vehicle vehicle) =>
      _byModel['${vehicle.make} ${vehicle.model}'.toLowerCase().trim()];

  static final Map<String, Future<List<GlbPart>>> _previews =
      <String, Future<List<GlbPart>>>{};

  /// The preview mesh, parsed off the UI thread and kept for the session.
  static Future<List<GlbPart>> preview(VehicleModelAsset model) =>
      _previews.putIfAbsent(model.previewAsset, () async {
        final ByteData data = await rootBundle.load(model.previewAsset);
        final Uint8List bytes = data.buffer.asUint8List(
          data.offsetInBytes,
          data.lengthInBytes,
        );
        return Isolate.run(() => GlbMesh.parse(bytes));
      });
}
