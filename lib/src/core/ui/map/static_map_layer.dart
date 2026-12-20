import 'package:material_ui/material_ui.dart';
import 'package:roadway/src/core/environment/environment.dart';
import 'package:roadway/src/core/geo/map_viewport.dart';
import 'package:roadway/src/core/geo/mapbox_static_map.dart';
import 'package:roadway/src/core/theme/roadway_palette.dart';
import 'package:roadway/src/core/ui/map/map_overlay.dart';
import 'package:roadway/src/core/ui/shaders/shader_surface.dart';

final class _ReliefUniforms implements ShaderUniforms {
  const _ReliefUniforms({required this.seed, required this.palette});

  final double seed;
  final RoadwayPalette palette;

  @override
  void write(UniformWriter writer, Size size) {
    writer
      ..size(size)
      ..vec2(seed * 13.7, seed * 7.3)
      ..float(3.2)
      ..color(palette.surface)
      ..color(palette.ink)
      ..color(palette.terrainLow)
      ..color(palette.terrainHigh);
  }

  @override
  bool operator ==(Object other) =>
      other is _ReliefUniforms &&
      other.seed == seed &&
      other.palette == palette;

  @override
  int get hashCode => Object.hash(seed, palette);
}

/// Procedural relief drawn on the GPU: the map's ground while the Mapbox image
/// loads, and the whole map when no token is configured or offline.
class ReliefMap extends StatelessWidget {
  const ReliefMap({super.key, this.seed = 0});

  /// Picks the landscape, so each trip keeps its own.
  final double seed;

  @override
  Widget build(BuildContext context) {
    final RoadwayPalette palette = context.palette;
    return ShaderSurface<_ReliefUniforms>(
      shader: AppShader.reliefMap,
      uniforms: _ReliefUniforms(seed: seed, palette: palette),
      placeholder: ColoredBox(color: palette.terrainLow),
    );
  }
}

/// A non-interactive map: a Mapbox static image for [viewport] over the relief
/// fallback, with [overlays] drawn in the same projection. Cheap to scroll and
/// safe to mask, unlike an embedded native map view.
class StaticMapLayer extends StatelessWidget {
  const StaticMapLayer({
    super.key,
    required this.viewport,
    this.overlays = const <MapOverlay>[],
    this.style = MapboxStyle.outdoors,
    this.reliefSeed = 0,
    this.repaint,
    this.mapbox,
    this.attributionPadding = const EdgeInsetsDirectional.only(
      end: 8,
      bottom: 8,
    ),
    this.colorFilter,
  });

  /// Grades the Mapbox image, for example [muted] to calm a busy style.
  final ColorFilter? colorFilter;

  /// 55% saturation with a slight lift toward white.
  static const ColorFilter muted = ColorFilter.matrix(_desaturate);

  final MapViewport viewport;
  final List<MapOverlay> overlays;
  final MapboxStyle style;
  final double reliefSeed;

  /// Repaints the overlays, for animated lines.
  final Listenable? repaint;

  /// Defaults to the token from the environment.
  final MapboxStaticMap? mapbox;

  /// Where the Mapbox attribution sits from the bottom-end corner; move it up
  /// when the bottom of the map is masked.
  final EdgeInsetsDirectional attributionPadding;

  @override
  Widget build(BuildContext context) {
    final MapboxStaticMap source =
        mapbox ?? MapboxStaticMap(accessToken: Environment().mapboxAccessToken);
    final RoadwayPalette palette = context.palette;

    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        ReliefMap(seed: reliefSeed),
        if (source.isConfigured) _image(source),
        CustomPaint(
          painter: MapOverlayPainter(
            viewport: viewport,
            overlays: overlays,
            repaint: repaint,
          ),
        ),
        if (source.isConfigured)
          PositionedDirectional(
            end: attributionPadding.end,
            bottom: attributionPadding.bottom,
            child: Text(
              '© Mapbox © OpenStreetMap',
              style: context.textTheme.labelSmall!.copyWith(
                color: palette.inkMuted,
                fontSize: 9,
              ),
            ),
          ),
      ],
    );
  }

  Widget _image(MapboxStaticMap source) {
    final Widget image = Image.network(
      source.imageUri(viewport, style: style).toString(),
      fit: BoxFit.cover,
      gaplessPlayback: true,
      excludeFromSemantics: true,
      frameBuilder: (_, Widget child, int? frame, bool synchronous) {
        return AnimatedOpacity(
          opacity: synchronous || frame != null ? 1 : 0,
          duration: const Duration(milliseconds: 360),
          curve: Curves.easeOutCubic,
          child: child,
        );
      },
      errorBuilder: (_, _, _) => const SizedBox.shrink(),
    );
    final ColorFilter? filter = colorFilter;
    return filter == null
        ? image
        : ColorFiltered(colorFilter: filter, child: image);
  }

  /// 55% saturation with a slight lift toward white.
  static const List<double> _desaturate = <double>[
    0.66, 0.30, 0.04, 0, 12, //
    0.13, 0.83, 0.04, 0, 12, //
    0.13, 0.30, 0.57, 0, 12, //
    0, 0, 0, 1, 0, //
  ];
}
