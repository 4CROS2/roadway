import 'package:material_ui/material_ui.dart';
import 'package:roadway/src/core/environment/environment.dart';
import 'package:roadway/src/core/geo/map_viewport.dart';
import 'package:roadway/src/core/theme/roadway_palette.dart';
import 'package:roadway/src/core/ui/map/map_overlay.dart';
import 'package:roadway/src/core/ui/map/static_map_layer.dart';
import 'package:roadway/src/core/ui/map/terrain_map.dart';
import 'package:roadway/src/features/planner/domain/entity/trip_plan.dart';

/// A leg's route options on a map: the chosen one in the route color over
/// the alternatives in a muted ink, start and end marked. Mapbox terrain
/// when a token is configured, a procedural relief otherwise.
class PlanMap extends StatelessWidget {
  const PlanMap({super.key, required this.leg, required this.selected});

  final LegPlan leg;
  final int selected;

  @override
  Widget build(BuildContext context) {
    final RoadwayPalette palette = context.palette;
    final List<RouteOption> options = leg.options;
    final List<MapOverlay> overlays = <MapOverlay>[
      for (int i = 0; i < options.length; i++)
        if (i != selected && options[i].path.length >= 2)
          MapPolyline(
            points: options[i].path,
            color: palette.ink.withValues(alpha: 0.35),
            width: 3,
            casing: palette.surface.withValues(alpha: 0.6),
          ),
      if (selected < options.length && options[selected].path.length >= 2)
        MapPolyline(
          points: options[selected].path,
          color: palette.routes,
          width: 5,
          casing: palette.surface,
        ),
      MapMarker(
        point: leg.origin,
        color: palette.routes,
        radius: 7,
        ring: palette.surface,
      ),
      MapMarker(
        point: leg.destination,
        color: palette.places,
        radius: 8,
        ring: palette.surface,
      ),
    ];
    final List<GeoPoint> bounds = <GeoPoint>[
      leg.origin,
      leg.destination,
      for (final RouteOption option in options) ...option.path,
    ];

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final MapViewport viewport = MapViewport.fit(
          bounds,
          constraints.biggest,
          padding: const EdgeInsets.all(36),
        );
        if (Environment().mapboxAccessToken.isNotEmpty) {
          return TerrainMap(
            buildings3d: false,
            overlays: overlays,
            camera: MapCamera(center: viewport.center, zoom: viewport.zoom),
          );
        }
        return StaticMapLayer(
          viewport: viewport,
          reliefSeed: 2.7,
          overlays: overlays,
        );
      },
    );
  }
}
