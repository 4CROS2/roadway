import 'package:material_ui/material_ui.dart';
import 'package:roadway/src/core/environment/environment.dart';
import 'package:roadway/src/core/theme/roadway_palette.dart';
import 'package:roadway/src/core/ui/map/terrain_map.dart';
import 'package:roadway/src/features/location/domain/entity/vehicle_spot.dart';
import 'package:roadway/src/features/vehicle/domain/entity/vehicle.dart';
import 'package:roadway/src/features/vehicle/presentation/model/vehicle_model_files.dart';
import 'package:roadway_icons/roadway_icons.dart';

/// With no trip in progress: the traveller's own car where they are, pulled
/// over on the street in the direction of traffic, close enough to read
/// the kerb.
class ParkedVehicleCard extends StatelessWidget {
  const ParkedVehicleCard({super.key, required this.vehicle, this.spot});

  final Vehicle vehicle;

  /// Null while the first position is on its way.
  final VehicleSpot? spot;

  @override
  Widget build(BuildContext context) {
    final RoadwayPalette palette = context.palette;
    final TextTheme text = context.textTheme;
    final VehicleSpot? spot = this.spot;
    final double heading = spot?.heading ?? 0;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: SizedBox(
              height: 240,
              child: spot == null
                  ? ColoredBox(
                      color: palette.surface,
                      child: Center(
                        child: Text(
                          'Buscando dónde estás…',
                          style: text.bodyMedium!.copyWith(
                            color: palette.inkMuted,
                          ),
                        ),
                      ),
                    )
                  : TerrainMap(
                      // Low and close: extruded blocks would hide the car.
                      buildings3d: false,
                      model: MapModel(
                        uri: VehicleModelFiles.uriFor(vehicle),
                        position: spot.position,
                        bearing: heading,
                        // Near life size, so it sits inside its lane.
                        scale: 1.5,
                      ),
                      camera: MapCamera(
                        center: spot.position,
                        zoom: 20.2,
                        pitch: 55,
                        // Three-quarters from behind, kerb side in view.
                        bearing: heading - 38,
                      ),
                    ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: <Widget>[
              DuotoneIcon(
                RoadwayIcons.mapPin,
                size: 22,
                color: palette.ink,
                secondaryColor: palette.routes.withValues(alpha: 0.45),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  _where(spot),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: text.bodyLarge!.copyWith(
                    color: palette.ink,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  String _where(VehicleSpot? spot) => switch (spot) {
    null => 'Ubicando tu ${vehicle.model}',
    VehicleSpot(kind: SpotKind.parking) => 'En el parqueadero',
    VehicleSpot(kind: SpotKind.road, :final String name) => 'Sobre $name',
    VehicleSpot(kind: SpotKind.road) => 'Orillado en la vía',
    _ => 'Donde estás',
  };

  /// The map needs a Mapbox token; without one the card is left out.
  static bool get available => Environment().mapboxAccessToken.isNotEmpty;
}
