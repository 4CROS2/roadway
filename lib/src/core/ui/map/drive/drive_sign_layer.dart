import 'dart:async';

import 'package:mapbox_maps_flutter/mapbox_maps_flutter.dart';
import 'package:roadway/src/core/geo/map_viewport.dart';
import 'package:roadway/src/core/ui/map/drive/drive_geo_json.dart';
import 'package:roadway/src/core/ui/map/drive/mercator_point.dart';
import 'package:roadway/src/core/ui/map/drive/route_track.dart';
import 'package:roadway/src/core/ui/map/drive/sign_views.dart';
import 'package:roadway/src/core/ui/map/drive_scene.dart';
import 'package:roadway/src/core/ui/map/signs/road_sign_sprites.dart';

/// The road signs as upright icons. Each shows the pre-rendered view that
/// matches the camera, so it seems to stand still in 3D while the map turns.
///
/// Rendering a view takes most of a frame, so they are made one at a time as
/// they are needed: the nearest sign first, then the views next to the ones
/// showing. Until a view is ready its sign keeps the previous one.
final class DriveSignLayer {
  DriveSignLayer(this._map, {required this.isAlive, required this.onError});

  static const String _source = 'drive-signs';
  static const String _layer = 'drive-signs';

  /// Metres; views of signs further away are not worth updating.
  static const double _reach = 3000;

  /// Changing a view lays the layer out again; at most this often.
  static const Duration _interval = Duration(milliseconds: 90);

  final MapboxMap _map;

  /// Whether the style this layer was added to is still on screen.
  final bool Function() isAlive;
  final void Function(String what, Object error) onError;

  /// Pictures the style has.
  final Set<String> _ready = <String>{};

  /// Pictures that failed, left alone until the next scene.
  final Set<String> _failed = <String>{};
  final Stopwatch _sinceTurn = Stopwatch()..start();

  List<PlantedSign> _signs = const <PlantedSign>[];
  bool _dark = false;
  bool _working = false;

  /// The signs differ from the ones on the map, other than by their view.
  bool _changed = false;
  double _bearing = 0;
  MercatorPoint? _center;
  Timer? _later;

  Future<void> add() async {
    await _map.addSource(
      GeoJsonSource(
        id: _source,
        data: DriveGeoJson.signs(const <({GeoPoint point, String image})>[]),
      ),
    );
    if (!isAlive()) return;
    await _map.addLayer(
      SymbolLayer(
        id: _layer,
        sourceId: _source,
        minZoom: 9,
        iconImageExpression: const <Object>['get', 'image'],
        iconAnchor: IconAnchor.BOTTOM,
        // The picture leaves room for a shadow under the post.
        iconOffset: const <double>[0, RoadSignSprites.footInset],
        iconPitchAlignment: IconPitchAlignment.VIEWPORT,
        iconRotationAlignment: IconRotationAlignment.VIEWPORT,
        iconAllowOverlap: true,
        iconIgnorePlacement: true,
        iconSizeExpression: const <Object>[
          'interpolate',
          <Object>['linear'],
          <Object>['zoom'],
          9,
          0.3,
          14,
          0.6,
          18,
          1,
        ],
        // Lit by its own shader already.
        iconEmissiveStrength: 1,
      ),
    );
  }

  void show(List<DriveSign> signs, RouteTrack? route, {required bool dark}) {
    final Map<String, String?> shown = <String, String?>{
      for (final PlantedSign sign in _signs) sign.sign.id: sign.shown,
    };
    _signs = <PlantedSign>[
      for (final DriveSign sign in signs)
        PlantedSign.beside(route, sign)
          ..shown = shown[sign.id]
          ..turnTo(_bearing),
    ];
    _dark = dark;
    _changed = true;
    retry();
  }

  /// Tries again the pictures that could not be rendered.
  void retry() {
    _failed.clear();
    unawaited(_work());
  }

  /// Follows the camera, looking towards [bearing] from around [center].
  void turn(double bearing, MercatorPoint center) {
    _bearing = bearing;
    _center = center;
    _turnSigns();
  }

  void _turnSigns() {
    if (_signs.isEmpty || !isAlive()) return;
    final Duration wait = _interval - _sinceTurn.elapsed;
    if (wait > Duration.zero) {
      // Come back for the last turn of the camera, or it would be missed.
      if (!(_later?.isActive ?? false)) _later = Timer(wait, _turnSigns);
      return;
    }
    _sinceTurn.reset();
    bool turned = false;
    for (final PlantedSign sign in _signs) {
      if (_isNear(sign) && sign.turnTo(_bearing)) turned = true;
    }
    if (turned) unawaited(_work());
  }

  /// Works until the map shows every sign as it should, looking again at what
  /// matters most after each picture.
  Future<void> _work() async {
    if (_working) return;
    _working = true;
    try {
      while (isAlive()) {
        await _write();
        if (!isAlive()) return;
        final (PlantedSign, int)? next = _nextPicture();
        if (next == null) return;
        await _render(next.$1, next.$2);
      }
    } on Object catch (error) {
      if (isAlive()) onError('update the road signs', error);
    } finally {
      _working = false;
    }
  }

  /// Sends the signs whose picture is ready, if any of them changed.
  Future<void> _write() async {
    bool changed = _changed;
    for (final PlantedSign sign in _signs) {
      final String image = _image(sign, sign.view ?? 0);
      if (sign.shown == image || !_ready.contains(image)) continue;
      sign.shown = image;
      changed = true;
    }
    if (!changed) return;
    _changed = false;
    await _map.setStyleSourceProperty(
      _source,
      'data',
      DriveGeoJson.signs(<({GeoPoint point, String image})>[
        for (final PlantedSign sign in _signs)
          if (sign.shown case final String image)
            (point: sign.position.toGeo(), image: image),
      ]),
    );
  }

  (PlantedSign, int)? _nextPicture() {
    final MercatorPoint? center = _center;
    final List<PlantedSign> signs = <PlantedSign>[..._signs];
    if (center != null) {
      final Map<PlantedSign, double> distances = <PlantedSign, double>{
        for (final PlantedSign sign in signs)
          sign: sign.position.metersTo(center),
      };
      signs.sort(
        (PlantedSign a, PlantedSign b) =>
            distances[a]!.compareTo(distances[b]!),
      );
    }
    for (final PlantedSign sign in signs) {
      final int view = sign.view ?? 0;
      if (_isMissing(sign, view)) return (sign, view);
    }
    for (final PlantedSign sign in signs) {
      if (center == null || !_isNear(sign)) continue;
      for (final int side in const <int>[1, -1]) {
        final int view = ((sign.view ?? 0) + side) % RoadSignSprites.views;
        if (_isMissing(sign, view)) return (sign, view);
      }
    }
    return null;
  }

  Future<void> _render(PlantedSign sign, int view) async {
    final String id = _image(sign, view);
    try {
      final MapSprite sprite = await RoadSignSprites.render(
        sign.kind,
        view: view,
        dark: _dark,
        speedLimit: sign.sign.speedLimit,
      );
      if (!isAlive()) return;
      await _map.addImage(
        id,
        sprite.scale,
        StyleImage.rgba(
          width: sprite.width,
          height: sprite.height,
          pixels: sprite.rgba,
        ),
      );
      _ready.add(id);
    } on Object catch (error) {
      _failed.add(id);
      if (isAlive()) onError('draw the sign $id', error);
    }
  }

  bool _isMissing(PlantedSign sign, int view) {
    final String id = _image(sign, view);
    return !_ready.contains(id) && !_failed.contains(id);
  }

  bool _isNear(PlantedSign sign) {
    final MercatorPoint? center = _center;
    return center != null && sign.position.metersTo(center) < _reach;
  }

  String _image(PlantedSign sign, int view) =>
      'drive-sign-${sign.kind.key}-${sign.sign.speedLimit ?? 0}'
      '-${_dark ? 'dark' : 'light'}-$view';
}
