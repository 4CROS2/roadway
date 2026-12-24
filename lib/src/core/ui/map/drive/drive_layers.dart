// Rain, snow and the atmosphere are only offered as experimental API.
// ignore_for_file: experimental_member_use
import 'dart:async';
import 'dart:convert';
import 'dart:ui' show Color;

import 'package:equatable/equatable.dart';
import 'package:flutter/foundation.dart';
import 'package:mapbox_maps_flutter/mapbox_maps_flutter.dart';
import 'package:roadway/src/core/ui/map/drive/drive_geo_json.dart';
import 'package:roadway/src/core/ui/map/drive/drive_sign_layer.dart';
import 'package:roadway/src/core/ui/map/drive/mercator_point.dart';
import 'package:roadway/src/core/ui/map/drive/route_track.dart';
import 'package:roadway/src/core/ui/map/drive_scene.dart';
import 'package:roadway/src/core/ui/map/signs/toll_model_files.dart';
import 'package:roadway/src/core/ui/map/terrain_map.dart' show MapModel;

/// Everything the style draws: what [DriveLayers] works towards.
final class DriveContent extends Equatable {
  const DriveContent({
    required this.scene,
    required this.track,
    required this.colors,
    required this.dark,
    this.vehicle,
  });

  final DriveScene scene;

  /// [scene]'s route, measured.
  final RouteTrack? track;
  final DriveMapColors colors;
  final bool dark;
  final MapModel? vehicle;

  @override
  List<Object?> get props => <Object?>[
    scene,
    colors,
    dark,
    vehicle?.uri,
    vehicle?.scale,
  ];
}

/// The driving map's sources and layers. Takes the content wanted and brings
/// the style to it one change at a time, touching only what differs; a
/// reloaded style is filled again from scratch.
final class DriveLayers {
  DriveLayers(this._map);

  static const String _dem = 'drive-dem';
  static const String _route = 'drive-route';
  static const String _casingLayer = 'drive-route-casing';
  static const String _drivenLayer = 'drive-route-driven';
  static const String _aheadLayer = 'drive-route-ahead';
  static const String _jams = 'drive-jams';
  static const String _tollModels = 'drive-toll-models';
  static const String _tollLabels = 'drive-toll-labels';
  static const String _weather = 'drive-weather';
  static const String _vehicle = 'drive-vehicle';

  static const List<String> _font = <String>[
    'DIN Pro Bold',
    'Arial Unicode MS Bold',
  ];

  /// The booth is drawn larger than life, like the vehicle, so it reads from
  /// the driving camera.
  static const double _tollScale = 2;

  /// Metres above the road the price floats at, just clear of the roof.
  static const double _priceHeight =
      TollModelFiles.roofHeight * _tollScale + 1.5;

  final MapboxMap _map;

  DriveContent? _wanted;
  DriveContent? _applied;
  DriveSignLayer? _signs;

  /// The vehicle's file, and whether its layer is on the map: it is added
  /// with its first position.
  String? _vehicleUri;
  bool _vehiclePlaced = false;

  /// Metres along the route each of the applied jams ends at.
  List<double> _jamEnds = const <double>[];
  int _jamsPassed = 0;
  bool _tollsReady = false;
  bool _styleLoaded = false;
  bool _working = false;
  bool _disposed = false;

  /// Counts style loads, so work meant for a replaced style stops.
  int _style = 0;

  /// Called each time the style shows new content. What moves, the vehicle
  /// and the driven part of the route, has to be sent again.
  VoidCallback? onApplied;

  bool get isReady => !_disposed && _applied != null;

  void show(DriveContent content) {
    if (content == _wanted) return;
    _wanted = content;
    unawaited(_work());
  }

  void styleLoaded() {
    _style++;
    _styleLoaded = true;
    _applied = null;
    _signs = null;
    _vehicleUri = null;
    _vehiclePlaced = false;
    _tollsReady = false;
    unawaited(_work());
  }

  void dispose() {
    _disposed = true;
    onApplied = null;
  }

  /// Moves the vehicle's model; does nothing until its file is known.
  Future<void> moveVehicle(MercatorPoint position, double heading) async {
    final String? uri = _vehicleUri;
    if (!isReady || uri == null) return;
    final List<PlacedModel> models = <PlacedModel>[
      (id: _vehicle, uri: uri, point: position.toGeo(), heading: heading),
    ];
    if (_vehiclePlaced) {
      await _map.setStyleSourceProperties(
        _vehicle,
        DriveGeoJson.modelPlaces(models),
      );
    } else {
      await _placeVehicle(_style, DriveGeoJson.modelSource(models));
    }
  }

  /// Dims the route up to [along] metres.
  Future<void> trimRoute(double along) async {
    final DriveContent? content = _applied;
    final RouteTrack? track = content?.track;
    if (!isReady || content == null || track == null) return;
    await _map.setStyleLayerProperty(_aheadLayer, 'line-trim-offset', <double>[
      0,
      track.fractionAt(along),
    ]);
    final int passed = _jamEnds.where((double end) => end < along).length;
    if (passed == _jamsPassed || !isReady) return;
    _jamsPassed = passed;
    await _setData(
      _jams,
      DriveGeoJson.jams(<JamStretch>[
        for (final (int i, JamStretch jam) in content.scene.jams.indexed)
          if (i >= _jamEnds.length || _jamEnds[i] >= along) jam,
      ], content.colors),
    );
  }

  /// Turns the signs for a camera looking towards [bearing].
  void turnSigns(double bearing, MercatorPoint center) {
    if (isReady) _signs?.turn(bearing, center);
  }

  bool _alive(int style) => !_disposed && style == _style;

  Future<void> _work() async {
    if (_working || !_styleLoaded || _disposed) return;
    _working = true;
    try {
      while (!_disposed && _wanted != null && _applied != _wanted) {
        final int style = _style;
        final DriveContent wanted = _wanted!;
        final DriveContent? applied = _applied;
        if (applied == null) {
          await _fill(style, wanted);
        } else {
          await _change(style, applied, wanted);
        }
        if (!_alive(style)) continue;
        _applied = wanted;
        onApplied?.call();
      }
    } finally {
      _working = false;
    }
  }

  /// Runs one step. A step that fails (a style without that option, a model
  /// not ready) leaves its piece out instead of the whole map.
  Future<void> _step(
    int style,
    String what,
    Future<void> Function() run,
  ) async {
    if (!_alive(style)) return;
    try {
      await run();
    } on Object catch (error) {
      if (_alive(style)) _report(what, error);
    }
  }

  static void _report(String what, Object error) =>
      debugPrint('DriveMap: could not $what: $error');

  Future<void> _fill(int style, DriveContent content) async {
    final DriveScene scene = content.scene;
    final DriveMapColors colors = content.colors;
    final DriveSignLayer signs = DriveSignLayer(
      _map,
      isAlive: () => _alive(style),
      onError: _report,
    );

    await _step(style, 'light the map', () => _light(content));
    await _step(style, 'calm the basemap', _calm);
    await _step(style, 'raise the terrain', _raiseTerrain);

    await _step(
      style,
      'add the route',
      () => _map.addSource(
        GeoJsonSource(
          id: _route,
          data: DriveGeoJson.route(scene.route),
          // Needed to trim the driven part.
          lineMetrics: true,
        ),
      ),
    );
    await _step(
      style,
      'draw the route casing',
      () => _map.addLayer(
        _line(_casingLayer, _route, DriveGeoJson.css(colors.casing), extra: 3),
      ),
    );
    await _step(
      style,
      'draw the driven route',
      () => _map.addLayer(
        _line(_drivenLayer, _route, DriveGeoJson.css(_driven(colors))),
      ),
    );
    await _step(
      style,
      'draw the route ahead',
      () => _map.addLayer(
        _line(_aheadLayer, _route, DriveGeoJson.css(colors.route))
          ..lineTrimOffset = const <double>[0, 0],
      ),
    );

    _measureJams(content);
    await _step(
      style,
      'add the traffic',
      () => _map.addSource(
        GeoJsonSource(id: _jams, data: DriveGeoJson.jams(scene.jams, colors)),
      ),
    );
    await _step(
      style,
      'draw the traffic',
      () => _map.addLayer(_line(_jams, _jams, const <Object>['get', 'color'])),
    );

    await _step(style, 'add the tolls', () => _addTolls(style, scene.tolls));
    await _step(
      style,
      'load the vehicle',
      () => _setVehicle(style, content.vehicle),
    );
    await _step(style, 'add the signs', signs.add);
    if (_alive(style)) {
      _signs = signs..show(scene.signs, content.track, dark: content.dark);
    }

    await _step(
      style,
      'add the weather',
      () => _map.addSource(
        GeoJsonSource(id: _weather, data: DriveGeoJson.weather(scene.weather)),
      ),
    );
    await _step(
      style,
      'label the weather',
      () => _map.addLayer(_weatherLabels(colors)),
    );
    await _step(
      style,
      'add the toll prices',
      () => _map.addSource(
        GeoJsonSource(
          id: _tollLabels,
          data: DriveGeoJson.tollLabels(scene.tolls),
        ),
      ),
    );
    await _step(
      style,
      'label the tolls',
      () => _map.addLayer(_tollPrices(colors)),
    );
    if (scene.precipitation != DrivePrecipitation.none) {
      await _step(style, 'make it rain or snow', () => _fall(scene, null));
    }
  }

  Future<void> _change(int style, DriveContent from, DriveContent to) async {
    final DriveScene old = from.scene;
    final DriveScene scene = to.scene;
    final DriveMapColors colors = to.colors;
    final bool routeChanged = !listEquals(old.route, scene.route);
    final bool recolored = from.colors != colors;

    if (from.dark != to.dark) {
      await _step(style, 'light the map', () => _light(to));
    } else if (recolored) {
      await _step(style, 'paint the sky', () => _paintSky(to));
    }
    if (routeChanged) {
      await _step(style, 'change the route', () async {
        await _setData(_route, DriveGeoJson.route(scene.route));
      });
    }
    if (recolored) {
      await _step(style, 'recolor the map', () => _recolor(colors));
    }
    if (recolored || routeChanged || !listEquals(old.jams, scene.jams)) {
      _measureJams(to);
      await _step(
        style,
        'change the traffic',
        () => _setData(_jams, DriveGeoJson.jams(scene.jams, colors)),
      );
    }
    if (!listEquals(old.tolls, scene.tolls)) {
      await _step(
        style,
        'change the toll prices',
        () => _setData(_tollLabels, DriveGeoJson.tollLabels(scene.tolls)),
      );
    }
    if (!_tollsReady || !listEquals(old.tolls, scene.tolls)) {
      await _step(
        style,
        'change the tolls',
        () => _tollsReady
            ? _setTolls(style, scene.tolls)
            : _addTolls(style, scene.tolls),
      );
    }
    if (_vehicleUri == null ||
        from.vehicle?.uri != to.vehicle?.uri ||
        from.vehicle?.scale != to.vehicle?.scale) {
      await _step(
        style,
        'change the vehicle',
        () => _setVehicle(style, to.vehicle),
      );
    }
    if (_alive(style)) {
      if (routeChanged ||
          from.dark != to.dark ||
          !listEquals(old.signs, scene.signs)) {
        _signs?.show(scene.signs, to.track, dark: to.dark);
      } else {
        _signs?.retry();
      }
    }
    if (!listEquals(old.weather, scene.weather)) {
      await _step(
        style,
        'change the weather',
        () => _setData(_weather, DriveGeoJson.weather(scene.weather)),
      );
    }
    if (old.precipitation != scene.precipitation ||
        old.precipitationIntensity != scene.precipitationIntensity) {
      await _step(
        style,
        'change the rain or snow',
        () => _fall(scene, old.precipitation),
      );
    }
  }

  void _measureJams(DriveContent content) {
    final RouteTrack? track = content.track;
    _jamsPassed = 0;
    _jamEnds = <double>[
      if (track != null)
        for (final JamStretch jam in content.scene.jams)
          if (jam.points.isEmpty)
            0
          else
            track.project(MercatorPoint.fromGeo(jam.points.last)).along,
    ];
  }

  Future<void> _setData(String source, String data) =>
      _map.setStyleSourceProperty(source, 'data', data);

  Future<void> _recolor(DriveMapColors colors) async {
    await Future.wait(<Future<void>>[
      for (final (String layer, String property, Color color)
          in <(String, String, Color)>[
            (_casingLayer, 'line-color', colors.casing),
            (_drivenLayer, 'line-color', _driven(colors)),
            (_aheadLayer, 'line-color', colors.route),
            (_weather, 'text-color', colors.label),
            (_weather, 'text-halo-color', colors.labelHalo),
            (_tollLabels, 'text-color', colors.label),
            (_tollLabels, 'text-halo-color', colors.labelHalo),
          ])
        _map.setStyleLayerProperty(layer, property, DriveGeoJson.css(color)),
    ]);
  }

  /// The light of the Standard style, and a sky over the horizon to match.
  Future<void> _light(DriveContent content) async {
    await _map.setStyleImportConfigProperty(
      'basemap',
      'lightPreset',
      content.dark ? 'night' : 'day',
    );
    await _paintSky(content);
  }

  Future<void> _paintSky(DriveContent content) => _map.setStyleAtmosphere(
    Atmosphere(
      color: content.colors.sky.toARGB32(),
      highColor: content.colors.skyHigh.toARGB32(),
      spaceColor: content.colors.space.toARGB32(),
      horizonBlend: 0.08,
      range: <double>[1, 12],
      starIntensity: content.dark ? 0.25 : 0,
    ),
  );

  /// Fewer labels that say nothing to someone driving.
  Future<void> _calm() async {
    await _map.setStyleImportConfigProperty('basemap', 'show3dObjects', true);
    await _map.setStyleImportConfigProperty(
      'basemap',
      'showPointOfInterestLabels',
      false,
    );
    await _map.setStyleImportConfigProperty(
      'basemap',
      'showTransitLabels',
      false,
    );
  }

  Future<void> _raiseTerrain() async {
    await _map.addSource(
      RasterDemSource(
        id: _dem,
        url: 'mapbox://mapbox.mapbox-terrain-dem-v1',
        tileSize: 514,
        maxzoom: 14,
      ),
    );
    await _map.setStyleTerrain(
      jsonEncode(<String, Object>{'source': _dem, 'exaggeration': 1}),
    );
  }

  Future<void> _addTolls(int style, List<DriveToll> tolls) async {
    if (tolls.isEmpty) return;
    final List<PlacedModel> models = await _booths(tolls);
    if (!_alive(style)) return;
    await _map.addStyleSource(_tollModels, DriveGeoJson.modelSource(models));
    if (!_alive(style)) return;
    await _map.addLayer(
      ModelLayer(
        id: _tollModels,
        sourceId: _tollModels,
        minZoom: 13,
        modelScale: const <double>[_tollScale, _tollScale, _tollScale],
        modelCastShadows: true,
        modelReceiveShadows: true,
        modelEmissiveStrength: 0.4,
      ),
    );
    _tollsReady = _alive(style);
  }

  Future<void> _setTolls(int style, List<DriveToll> tolls) async {
    final List<PlacedModel> models = await _booths(tolls);
    if (!_alive(style)) return;
    await _map.setStyleSourceProperties(
      _tollModels,
      DriveGeoJson.modelPlaces(models),
    );
  }

  static Future<List<PlacedModel>> _booths(List<DriveToll> tolls) async {
    final String uri = (await TollModelFiles.uri()).toString();
    return <PlacedModel>[
      for (final DriveToll toll in tolls)
        (id: toll.id, uri: uri, point: toll.point, heading: toll.heading),
    ];
  }

  Future<void> _setVehicle(int style, MapModel? vehicle) async {
    if (vehicle == null) {
      _vehicleUri = null;
      if (!_vehiclePlaced) return;
      _vehiclePlaced = false;
      await _map.removeStyleLayer(_vehicle);
      await _map.removeStyleSource(_vehicle);
      return;
    }
    final String uri = (await vehicle.uri).toString();
    if (!_alive(style)) return;
    _vehicleUri = uri;
    if (_vehiclePlaced) {
      await _map.setStyleLayerProperty(
        _vehicle,
        'model-scale',
        List<double>.filled(3, vehicle.scale),
      );
    }
  }

  /// Adds the vehicle as a model source, like Mapbox's own 3D location puck:
  /// moving it applies at once, while GeoJSON is cut into tiles in the
  /// background and would trail behind the camera.
  Future<void> _placeVehicle(int style, String source) async {
    final double scale = _applied?.vehicle?.scale ?? 1;
    _vehiclePlaced = true;
    await _map.addStyleSource(_vehicle, source);
    if (!_alive(style)) return;
    await _map.addLayer(
      ModelLayer(
        id: _vehicle,
        sourceId: _vehicle,
        // Drawn over buildings (still hidden by terrain): in a dense block
        // the car would otherwise vanish behind them.
        modelType: ModelType.LOCATION_INDICATOR,
        modelScale: <double>[scale, scale, scale],
        modelCastShadows: true,
        modelReceiveShadows: true,
        modelEmissiveStrength: 0.6,
      ),
    );
  }

  /// Rain or snow around the camera, fading out as the map zooms away.
  Future<void> _fall(DriveScene scene, DrivePrecipitation? old) async {
    final double strength = scene.precipitationIntensity.clamp(0, 1);
    List<Object> near(double value) => <Object>[
      'interpolate',
      <Object>['linear'],
      <Object>['zoom'],
      11,
      0,
      13,
      value,
    ];

    if (old == DrivePrecipitation.rain &&
        scene.precipitation != DrivePrecipitation.rain) {
      await _map.setStyleRain(null);
    }
    if (old == DrivePrecipitation.snow &&
        scene.precipitation != DrivePrecipitation.snow) {
      await _map.setStyleSnow(null);
    }
    switch (scene.precipitation) {
      case DrivePrecipitation.none:
        break;
      case DrivePrecipitation.rain:
        await _map.setStyleRain(
          Rain(
            densityExpression: near(0.15 + 0.6 * strength),
            intensity: 0.4 + 0.6 * strength,
            opacity: 0.35 + 0.35 * strength,
            vignetteExpression: near(0.5 * strength),
          ),
        );
      case DrivePrecipitation.snow:
        await _map.setStyleSnow(
          Snow(
            densityExpression: near(0.2 + 0.65 * strength),
            intensity: 0.3 + 0.5 * strength,
            opacity: 0.6 + 0.3 * strength,
            vignetteExpression: near(0.4 * strength),
          ),
        );
    }
  }

  /// The route's color most of the way to its casing. Opaque, or the casing
  /// underneath would show at the line's edges.
  static Color _driven(DriveMapColors colors) =>
      Color.lerp(colors.casing, colors.route, 0.4)!;

  /// A line over the roads and below buildings, 3D models and labels, with
  /// the width of the street it follows. [color] is a color or an expression.
  static LineLayer _line(
    String id,
    String source,
    Object color, {
    double extra = 0,
  }) => LineLayer(
    id: id,
    sourceId: source,
    slot: LayerSlot.MIDDLE,
    lineCapExpression: const <Object>['literal', 'round'],
    lineJoinExpression: const <Object>['literal', 'round'],
    lineColorExpression: color is List<Object>
        ? color
        : <Object>['to-color', color],
    lineWidthExpression: <Object>[
      'interpolate',
      const <Object>['exponential', 1.6],
      const <Object>['zoom'],
      8,
      4 + extra * 0.5,
      14,
      7 + extra,
      19,
      20 + extra * 2,
    ],
    lineEmissiveStrength: 1,
  );

  static SymbolLayer _tollPrices(DriveMapColors colors) => SymbolLayer(
    id: _tollLabels,
    sourceId: _tollLabels,
    minZoom: 10,
    textFieldExpression: const <Object>[
      'format',
      <Object>['get', 'price'],
      <String, Object>{'font-scale': 1.0},
      '\n',
      <String, Object>{},
      <Object>['get', 'name'],
      <String, Object>{'font-scale': 0.62},
    ],
    textFont: _font,
    textSize: 21,
    textAnchor: TextAnchor.BOTTOM,
    textMaxWidth: 12,
    textColor: colors.label.toARGB32(),
    textHaloColor: colors.labelHalo.toARGB32(),
    textHaloWidth: 2,
    textEmissiveStrength: 1,
    // Never hidden by another label, a building or its own booth.
    textAllowOverlap: true,
    textIgnorePlacement: true,
    textOcclusionOpacity: 1,
    symbolZOffset: _priceHeight,
  );

  static SymbolLayer _weatherLabels(DriveMapColors colors) => SymbolLayer(
    id: _weather,
    sourceId: _weather,
    textFieldExpression: const <Object>['get', 'label'],
    textFont: _font,
    textSize: 14,
    textAnchor: TextAnchor.BOTTOM,
    textOffset: const <double>[0, -1],
    textColor: colors.label.toARGB32(),
    textHaloColor: colors.labelHalo.toARGB32(),
    textHaloWidth: 1.5,
    textEmissiveStrength: 1,
  );
}
