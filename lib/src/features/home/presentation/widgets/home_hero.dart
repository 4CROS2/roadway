import 'dart:math' as math;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:material_ui/material_ui.dart';
import 'package:roadway/src/core/environment/environment.dart';
import 'package:roadway/src/core/geo/geo_polyline.dart';
import 'package:roadway/src/core/geo/map_viewport.dart';
import 'package:roadway/src/core/theme/roadway_palette.dart';
import 'package:roadway/src/core/ui/map/map_overlay.dart';
import 'package:roadway/src/core/ui/map/static_map_layer.dart';
import 'package:roadway/src/core/ui/map/terrain_map.dart';
import 'package:roadway/src/core/ui/widgets/app_glyph.dart';
import 'package:roadway/src/core/ui/widgets/raised_panel.dart';
import 'package:roadway/src/features/home/presentation/widgets/home_labels.dart';
import 'package:roadway/src/features/trip/domain/entity/trip_progress.dart';
import 'package:roadway/src/features/vehicle/domain/entity/vehicle.dart';
import 'package:roadway/src/features/vehicle/presentation/widgets/vehicle_model_view.dart';

/// The top of the home. The trip's map fills it and dissolves into the page;
/// the traveller's own vehicle stands in front of the route in 3D, turning and
/// lifting as the page scrolls, with the greeting above and the search field
/// floating on the edge.
class HomeHero extends StatelessWidget {
  const HomeHero({
    super.key,
    required this.travellerName,
    required this.vehicle,
    required this.scroll,
    required this.carYaw,
    required this.onSearch,
    this.progress,
    this.reveal = const AlwaysStoppedAnimation<double>(1),
    this.flyIn = false,
  });

  /// Whether the 3D camera arrives from above, the first time only.
  final bool flyIn;

  final String travellerName;
  final Vehicle vehicle;
  final TripProgress? progress;

  /// The page's scroll offset in logical pixels, for parallax.
  final ValueListenable<double> scroll;

  /// Extra turn of the vehicle, derived from the scroll by the page.
  final ValueListenable<double> carYaw;
  final VoidCallback onSearch;

  /// Draws the travelled part of the route in.
  final Animation<double> reveal;

  static const double _mapHeight = 470;
  static const double _carHeight = 230;
  static const double _searchHeight = 60;

  /// Total height, including the overlapping search field.
  static double heightFor(BuildContext context) =>
      MediaQuery.paddingOf(context).top + _mapHeight + _searchHeight / 2;

  @override
  Widget build(BuildContext context) {
    final RoadwayPalette palette = context.palette;
    final double topInset = MediaQuery.paddingOf(context).top;
    final double mapHeight = topInset + _mapHeight;

    return SizedBox(
      height: heightFor(context),
      child: Stack(
        clipBehavior: Clip.none,
        children: <Widget>[
          // Map, scrolling slower than the page.
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: mapHeight,
            child: ValueListenableBuilder<double>(
              valueListenable: scroll,
              // A native map view cannot be shader-masked, so the map fades
              // into the page under a gradient of the page's own color.
              child: Stack(
                fit: StackFit.expand,
                children: <Widget>[
                  LayoutBuilder(
                    builder: (
                      BuildContext context,
                      BoxConstraints constraints,
                    ) => _map(context, palette, constraints.biggest, topInset),
                  ),
                  IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: <Color>[
                            palette.background.withValues(alpha: 0),
                            palette.background.withValues(alpha: 0),
                            palette.background,
                          ],
                          stops: const <double>[0, 0.58, 0.97],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              builder: (BuildContext context, double offset, Widget? child) {
                return Transform.translate(
                  offset: Offset(0, math.max(0, offset) * 0.45),
                  child: child,
                );
              },
            ),
          ),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: topInset + 150,
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: <Color>[
                      palette.background.withValues(alpha: 0.95),
                      palette.background.withValues(alpha: 0.6),
                      palette.background.withValues(alpha: 0),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            top: topInset,
            left: 0,
            right: 0,
            child: _Header(name: travellerName, onSearch: onSearch),
          ),
          Positioned(
            top: topInset + 64,
            left: 24,
            right: 24,
            child: _Greeting(name: travellerName, progress: progress),
          ),
          // The vehicle, rising and turning with the scroll.
          Positioned(
            left: 0,
            right: 0,
            bottom: _searchHeight - 6,
            height: _carHeight,
            child: ValueListenableBuilder<double>(
              valueListenable: scroll,
              child: VehicleModelView(
                paint: Color(vehicle.paintArgb),
                semanticLabel: 'Modelo 3D de tu ${vehicle.name}',
                yawBias: carYaw,
                initialYaw: 0.75,
                pitch: 0.2,
              ),
              builder: (BuildContext context, double offset, Widget? child) {
                final double t = (offset / 320).clamp(0.0, 1.0);
                return Transform.translate(
                  offset: Offset(0, -t * 40),
                  child: Transform.scale(scale: 1 - t * 0.12, child: child),
                );
              },
            ),
          ),
          Positioned(
            left: 20,
            right: 20,
            bottom: 0,
            height: _searchHeight,
            child: _SearchField(onTap: onSearch),
          ),
        ],
      ),
    );
  }

  Widget _map(
    BuildContext context,
    RoadwayPalette palette,
    Size size,
    double topInset,
  ) {
    final TripProgress? active = progress;
    if (active == null) return const ReliefMap(seed: 2.4);

    final Color tint = palette.routes;
    final List<MapOverlay> overlays = <MapOverlay>[
      MapPolyline(
        points: active.routeAhead,
        color: palette.ink.withValues(alpha: 0.6),
        width: 4,
        casing: palette.surface,
      ),
      MapPolyline(
        points: active.travelledRoute,
        color: tint,
        width: 6,
        casing: palette.surface,
        drawn: reveal,
      ),
      for (final StopForecast forecast in active.upcoming)
        MapMarker(
          point: forecast.stop.position,
          color: forecast.stop.kind.color(palette),
          radius: 7,
          ring: palette.surface,
        ),
      MapMarker(
        point: active.position,
        color: tint,
        radius: 8,
        ring: palette.surface,
      ),
    ];

    if (Environment().mapboxAccessToken.isNotEmpty) {
      // Behind the vehicle, tilted, looking toward the next stop.
      final GeoPoint ahead =
          active.next?.stop.position ?? active.trip.route.last;
      return TerrainMap(
        flyIn: flyIn,
        overlays: overlays,
        camera: MapCamera(
          center: active.position,
          zoom: 8.6,
          pitch: 64,
          bearing: GeoPolyline.bearing(active.position, ahead),
          padding: EdgeInsets.only(top: size.height * 0.42),
        ),
        ornamentMargin: EdgeInsets.only(
          left: 24,
          bottom: size.height - topInset - 158,
        ),
      );
    }

    final MapViewport viewport = MapViewport.fit(
      active.trip.route,
      size,
      padding: EdgeInsets.fromLTRB(48, topInset + 150, 48, _carHeight - 10),
    );
    return StaticMapLayer(
      viewport: viewport,
      reliefSeed: 4.2,
      repaint: reveal,
      overlays: overlays,
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.name, required this.onSearch});

  final String name;
  final VoidCallback onSearch;

  @override
  Widget build(BuildContext context) {
    final RoadwayPalette palette = context.palette;
    return Padding(
      padding: const EdgeInsetsDirectional.only(start: 24, end: 16),
      child: SizedBox(
        height: 56,
        child: Row(
          children: <Widget>[
            Semantics(
              header: true,
              child: Text(
                'ROADWAY',
                style: context.textTheme.wordmark.copyWith(color: palette.ink),
              ),
            ),
            const Spacer(),
            Semantics(
              label: 'Perfil de $name',
              child: Container(
                width: 40,
                height: 40,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: palette.surface,
                  boxShadow: palette.raised(0.6),
                ),
                child: Text(
                  name.isEmpty ? '?' : name.characters.first.toUpperCase(),
                  style: context.textTheme.titleSmall!.copyWith(
                    color: palette.routes,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Greeting extends StatelessWidget {
  const _Greeting({required this.name, required this.progress});

  final String name;
  final TripProgress? progress;

  @override
  Widget build(BuildContext context) {
    final RoadwayPalette palette = context.palette;
    final TextTheme text = context.textTheme;
    final TripProgress? active = progress;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text('¡Hola, $name!', style: text.display.copyWith(color: palette.ink)),
        const SizedBox(height: 6),
        Text(
          active == null
              ? '¿A dónde vamos hoy?'
              : 'Vas camino a ${active.trip.destination}',
          style: text.titleMedium!.copyWith(
            color: palette.inkMuted,
            fontWeight: FontWeight.w400,
          ),
        ),
      ],
    );
  }
}

class _SearchField extends StatelessWidget {
  const _SearchField({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final RoadwayPalette palette = context.palette;
    return RaisedPanel(
      onTap: onTap,
      semanticLabel: 'Buscar destino o ruta',
      radius: 20,
      elevation: 1.4,
      padding: const EdgeInsetsDirectional.only(start: 18, end: 8),
      child: Row(
        children: <Widget>[
          AppGlyphIcon(AppGlyph.search, color: palette.inkMuted),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'Buscar destino o ruta',
              style: context.textTheme.bodyLarge!.copyWith(
                color: palette.inkMuted,
              ),
            ),
          ),
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: palette.routes,
              borderRadius: BorderRadius.circular(14),
            ),
            child: AppGlyphIcon(
              AppGlyph.routes,
              color: palette.surface,
              size: 22,
            ),
          ),
        ],
      ),
    );
  }
}
