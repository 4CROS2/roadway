import 'dart:convert';

import 'package:mapbox_maps_flutter/mapbox_maps_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roadway/src/core/geo/map_viewport.dart';
import 'package:roadway/src/core/ui/map/map_overlay.dart';

/// Where a 3D map's camera looks from.
@immutable
final class MapCamera {
  const MapCamera({
    required this.center,
    required this.zoom,
    this.bearing = 0,
    this.pitch = 0,
    this.padding = EdgeInsets.zero,
  });

  final GeoPoint center;
  final double zoom;

  /// Degrees clockwise from north the camera faces.
  final double bearing;

  /// Degrees of tilt; 0 looks straight down.
  final double pitch;

  /// Moves the camera's focus point inside the view.
  final EdgeInsets padding;

  CameraOptions toOptions() => CameraOptions(
    center: Point(coordinates: Position(center.longitude, center.latitude)),
    zoom: zoom,
    bearing: bearing,
    pitch: pitch,
    padding: MbxEdgeInsets(
      top: padding.top,
      left: padding.left,
      bottom: padding.bottom,
      right: padding.right,
    ),
  );
}

/// A 3D model placed on the map: a glTF file at [position], turned to
/// [bearing] and scaled by [scale] so it reads at the camera's zoom.
@immutable
final class MapModel {
  const MapModel({
    required this.uri,
    required this.position,
    this.bearing = 0,
    this.scale = 1,
  });

  /// File or network URI of a .glb in metres, front along +x, y up.
  final Future<Uri> uri;
  final GeoPoint position;

  /// Compass bearing the model's front faces, in degrees.
  final double bearing;
  final double scale;
}

/// A non-interactive Mapbox map in 3D: terrain raised from Mapbox's elevation
/// tiles, a tilted [camera], and [overlays] drawn as style layers so they lie
/// on the terrain in perspective. It ignores touches so the page around it
/// scrolls. With [flyIn], the camera arrives from above the first time.
class TerrainMap extends StatefulWidget {
  const TerrainMap({
    super.key,
    required this.camera,
    this.overlays = const <MapOverlay>[],
    this.model,
    this.styleUri = MapboxStyles.STANDARD,
    this.exaggeration = 1.5,
    this.flyIn = false,
    this.ornamentMargin = const EdgeInsets.all(8),
  });

  final MapCamera camera;
  final List<MapOverlay> overlays;

  /// A 3D model standing on the terrain, such as the traveller's vehicle.
  final MapModel? model;
  final String styleUri;

  /// Vertical scale of the terrain.
  final double exaggeration;
  final bool flyIn;

  /// Distance of the Mapbox logo and attribution from the bottom-left corner,
  /// to keep them clear of anything drawn over the map.
  final EdgeInsets ornamentMargin;

  @override
  State<TerrainMap> createState() => _TerrainMapState();
}

class _TerrainMapState extends State<TerrainMap> {
  static const String _demSource = 'roadway-dem';
  static const String _linesSource = 'roadway-lines';
  static const String _pointsSource = 'roadway-points';

  MapboxMap? _map;
  bool _styleReady = false;

  Future<void> _onMapCreated(MapboxMap map) async {
    _map = map;
    await Future.wait(<Future<void>>[
      map.gestures.updateSettings(
        GesturesSettings(
          rotateEnabled: false,
          pinchToZoomEnabled: false,
          scrollEnabled: false,
          pitchEnabled: false,
          doubleTapToZoomInEnabled: false,
          doubleTouchToZoomOutEnabled: false,
          quickZoomEnabled: false,
          simultaneousRotateAndPinchToZoomEnabled: false,
        ),
      ),
      map.scaleBar.updateSettings(ScaleBarSettings(enabled: false)),
      map.compass.updateSettings(CompassSettings(enabled: false)),
      map.logo.updateSettings(
        LogoSettings(
          marginLeft: widget.ornamentMargin.left,
          marginBottom: widget.ornamentMargin.bottom,
        ),
      ),
      map.attribution.updateSettings(
        AttributionSettings(
          marginLeft: widget.ornamentMargin.left + 88,
          marginBottom: widget.ornamentMargin.bottom,
        ),
      ),
    ]);

    final CameraOptions target = widget.camera.toOptions();
    if (widget.flyIn) {
      await map.setCamera(
        CameraOptions(
          center: target.center,
          zoom: widget.camera.zoom - 2.2,
          bearing: widget.camera.bearing - 40,
          pitch: 0,
          padding: target.padding,
        ),
      );
    } else {
      await map.setCamera(target);
    }
  }

  Future<void> _onStyleLoaded(StyleLoadedEventData _) async {
    final MapboxMap? map = _map;
    if (map == null) return;
    final MapboxMap style = map;

    await style.addSource(
      RasterDemSource(
        id: _demSource,
        url: 'mapbox://mapbox.mapbox-terrain-dem-v1',
        tileSize: 514,
        maxzoom: 14,
      ),
    );
    await style.setStyleTerrain(
      jsonEncode(<String, Object>{
        'source': _demSource,
        'exaggeration': widget.exaggeration,
      }),
    );

    await style.addSource(GeoJsonSource(id: _linesSource, data: _linesJson()));
    await style.addSource(
      GeoJsonSource(id: _pointsSource, data: _pointsJson()),
    );
    await style.addLayer(
      LineLayer(
        id: 'roadway-casing',
        sourceId: _linesSource,
        lineCapExpression: const <Object>['literal', 'round'],
        lineJoinExpression: const <Object>['literal', 'round'],
        lineColorExpression: const <Object>['get', 'casing'],
        lineWidthExpression: const <Object>[
          '+',
          <Object>['get', 'width'],
          4,
        ],
        lineEmissiveStrength: 1,
      ),
    );
    await style.addLayer(
      LineLayer(
        id: 'roadway-lines',
        sourceId: _linesSource,
        lineCapExpression: const <Object>['literal', 'round'],
        lineJoinExpression: const <Object>['literal', 'round'],
        lineColorExpression: const <Object>['get', 'color'],
        lineWidthExpression: const <Object>['get', 'width'],
        lineEmissiveStrength: 1,
      ),
    );
    await style.addLayer(
      CircleLayer(
        id: 'roadway-points',
        sourceId: _pointsSource,
        circleColorExpression: const <Object>['get', 'color'],
        circleRadiusExpression: const <Object>['get', 'radius'],
        circleStrokeColorExpression: const <Object>['get', 'ring'],
        circleStrokeWidth: 3,
        circlePitchAlignment: CirclePitchAlignment.MAP,
        circleEmissiveStrength: 1,
      ),
    );
    try {
      await _addModel(style);
    } on Object catch (error) {
      debugPrint('TerrainMap: the 3D model could not be added: $error');
    }
    _styleReady = true;

    if (!mounted) return;
    if (widget.flyIn) {
      await map.flyTo(
        widget.camera.toOptions(),
        MapAnimationOptions(duration: 2600),
      );
    } else {
      // A camera set before the style loads can be dropped (the map then
      // shows flat, from above); set it again now that the map is ready.
      await map.setCamera(widget.camera.toOptions());
    }
  }

  Future<void> _addModel(MapboxMap style) async {
    final MapModel? model = widget.model;
    if (model == null) return;
    final Uri uri = await model.uri;
    await style.addStyleModel('roadway-model', uri.toString());
    await style.addSource(
      GeoJsonSource(
        id: 'roadway-model-source',
        data: jsonEncode(<String, Object>{
          'type': 'Feature',
          'properties': <String, Object>{},
          'geometry': <String, Object>{
            'type': 'Point',
            'coordinates': <double>[
              model.position.longitude,
              model.position.latitude,
            ],
          },
        }),
      ),
    );
    await style.addLayer(
      ModelLayer(
        id: 'roadway-model',
        sourceId: 'roadway-model-source',
        modelId: 'roadway-model',
        modelType: ModelType.COMMON_3D,
        modelScale: <double>[model.scale, model.scale, model.scale],
        // The model's front is +x (east); Mapbox turns it clockwise by z.
        modelRotation: <double>[0, 0, model.bearing - 90],
        modelCastShadows: true,
        modelReceiveShadows: true,
        modelEmissiveStrength: 0.6,
      ),
    );
  }

  @override
  void didUpdateWidget(covariant TerrainMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    final MapboxMap? map = _map;
    if (map == null || !_styleReady) return;
    if (oldWidget.overlays != widget.overlays) {
      map.setStyleSourceProperty(_linesSource, 'data', _linesJson());
      map.setStyleSourceProperty(_pointsSource, 'data', _pointsJson());
    }
  }

  String _linesJson() => jsonEncode(<String, Object>{
    'type': 'FeatureCollection',
    'features': <Object>[
      for (final MapOverlay overlay in widget.overlays)
        if (overlay case final MapPolyline line)
          <String, Object>{
            'type': 'Feature',
            'properties': <String, Object>{
              'color': _css(line.color),
              'casing': _css(line.casing ?? const Color(0x00000000)),
              'width': line.width,
            },
            'geometry': <String, Object>{
              'type': 'LineString',
              'coordinates': <List<double>>[
                for (final GeoPoint p in line.points)
                  <double>[p.longitude, p.latitude],
              ],
            },
          },
    ],
  });

  String _pointsJson() => jsonEncode(<String, Object>{
    'type': 'FeatureCollection',
    'features': <Object>[
      for (final MapOverlay overlay in widget.overlays)
        if (overlay case final MapMarker marker)
          <String, Object>{
            'type': 'Feature',
            'properties': <String, Object>{
              'color': _css(marker.color),
              'ring': _css(marker.ring ?? const Color(0x00000000)),
              'radius': marker.radius,
            },
            'geometry': <String, Object>{
              'type': 'Point',
              'coordinates': <double>[
                marker.point.longitude,
                marker.point.latitude,
              ],
            },
          },
    ],
  });

  static String _css(Color color) =>
      'rgba(${(color.r * 255).round()}, ${(color.g * 255).round()}, '
      '${(color.b * 255).round()}, ${color.a.toStringAsFixed(3)})';

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: MapWidget(
        styleUri: widget.styleUri,
        onMapCreated: _onMapCreated,
        onStyleLoadedListener: _onStyleLoaded,
      ),
    );
  }
}
