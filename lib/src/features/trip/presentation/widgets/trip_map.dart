import 'package:material_ui/material_ui.dart';
import 'package:roadway/src/core/environment/environment.dart';
import 'package:roadway/src/core/geo/map_viewport.dart';
import 'package:roadway/src/core/theme/roadway_palette.dart';
import 'package:roadway/src/core/ui/map/map_overlay.dart';
import 'package:roadway/src/core/ui/map/static_map_layer.dart';
import 'package:roadway/src/core/ui/map/terrain_map.dart';
import 'package:roadway/src/features/home/presentation/widgets/home_labels.dart';
import 'package:roadway/src/features/location/domain/entity/vehicle_spot.dart';
import 'package:roadway/src/features/trip/domain/entity/trip_progress.dart';
import 'package:roadway/src/features/vehicle/domain/entity/vehicle.dart';
import 'package:roadway/src/features/vehicle/presentation/model/vehicle_model_files.dart';

/// The trip in progress on a map: the road behind in the route color, the road
/// ahead in ink, the stops still to come, and the traveller's own vehicle on
/// the road in 3D. Mapbox terrain when a token is configured, a procedural
/// relief with the same overlays otherwise.
class TripMap extends StatelessWidget {
  const TripMap({
    super.key,
    required this.progress,
    required this.vehicle,
    this.spot,
    this.reveal,
    this.flyIn = false,
    this.zoom = 18.9,
    this.ornamentMargin = const EdgeInsets.only(left: 12, bottom: 10),
  });

  final TripProgress progress;
  final Vehicle vehicle;

  /// Where the vehicle really is, from the device; null places it at the
  /// trip's recorded progress.
  final VehicleSpot? spot;

  /// Draws the travelled route in, on the procedural fallback.
  final Animation<double>? reveal;
  final bool flyIn;
  final double zoom;
  final EdgeInsets ornamentMargin;

  @override
  Widget build(BuildContext context) {
    final RoadwayPalette palette = context.palette;
    final List<MapOverlay> route = <MapOverlay>[
      MapPolyline(
        points: progress.routeAhead,
        color: palette.ink.withValues(alpha: 0.55),
        width: 3,
        casing: palette.surface.withValues(alpha: 0.7),
      ),
      MapPolyline(
        points: progress.travelledRoute,
        color: palette.routes,
        width: 4,
        casing: palette.surface,
        drawn: reveal,
      ),
      for (final StopForecast forecast in progress.upcoming)
        MapMarker(
          point: forecast.stop.position,
          color: forecast.stop.kind.color(palette),
          radius: 7,
          ring: palette.surface,
        ),
    ];

    final GeoPoint position = spot?.position ?? progress.position;
    final double heading = spot?.heading ?? progress.heading;
    if (Environment().mapboxAccessToken.isNotEmpty) {
      return TerrainMap(
        flyIn: flyIn,
        // At the device's real spot the car is usually in town, where
        // extruded blocks would hide it from this low camera.
        buildings3d: spot == null,
        overlays: route,
        model: MapModel(
          uri: VehicleModelFiles.uriFor(vehicle),
          position: position,
          bearing: heading,
          // Slightly larger than life so it reads at this zoom, still narrower
          // than the street it drives on.
          scale: 3.4,
        ),
        camera: MapCamera(
          center: position,
          zoom: zoom,
          pitch: 52,
          // Three-quarters from behind: the car's side and the road ahead.
          bearing: heading - 38,
        ),
        ornamentMargin: ornamentMargin,
      );
    }

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        return StaticMapLayer(
          viewport: MapViewport.fit(
            progress.trip.route,
            constraints.biggest,
            padding: const EdgeInsets.all(32),
          ),
          reliefSeed: 4.2,
          repaint: reveal,
          overlays: <MapOverlay>[
            ...route,
            MapMarker(
              point: progress.position,
              color: palette.routes,
              radius: 8,
              ring: palette.surface,
            ),
          ],
        );
      },
    );
  }
}
