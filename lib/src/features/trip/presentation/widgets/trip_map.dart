import 'package:material_ui/material_ui.dart';
import 'package:roadway/src/core/environment/environment.dart';
import 'package:roadway/src/core/geo/map_viewport.dart';
import 'package:roadway/src/core/theme/roadway_palette.dart';
import 'package:roadway/src/core/ui/map/map_overlay.dart';
import 'package:roadway/src/core/ui/map/static_map_layer.dart';
import 'package:roadway/src/core/ui/map/terrain_map.dart';
import 'package:roadway/src/features/home/presentation/widgets/home_labels.dart';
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
    this.reveal,
    this.flyIn = false,
    this.zoom = 15.8,
    this.ornamentMargin = const EdgeInsets.only(left: 12, bottom: 10),
  });

  final TripProgress progress;
  final Vehicle vehicle;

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
        width: 4,
        casing: palette.surface,
      ),
      MapPolyline(
        points: progress.travelledRoute,
        color: palette.routes,
        width: 6,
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

    if (Environment().mapboxAccessToken.isNotEmpty) {
      return TerrainMap(
        flyIn: flyIn,
        overlays: route,
        model: MapModel(
          uri: VehicleModelFiles.uriFor(vehicle),
          position: progress.position,
          bearing: progress.heading,
          scale: 34,
        ),
        camera: MapCamera(
          center: progress.position,
          zoom: zoom,
          pitch: 62,
          // Three-quarters from behind: the car's side and the road ahead.
          bearing: progress.heading - 38,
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
