import 'dart:convert';
import 'dart:ui' show Color;

import 'package:roadway/src/core/entities/road_sign.dart';
import 'package:roadway/src/core/geo/map_viewport.dart';
import 'package:roadway/src/core/ui/map/drive/critical_spring.dart';
import 'package:roadway/src/core/ui/map/drive_scene.dart';

/// A .glb standing on the map, its front towards [heading] compass degrees.
typedef PlacedModel = ({String id, String uri, GeoPoint point, double heading});

/// The driving map's sources, as the JSON Mapbox reads.
abstract final class DriveGeoJson {
  static String route(List<GeoPoint> route) => _collection(<Object>[
    if (route.length >= 2) _line(route, const <String, Object>{}),
  ]);

  static String jams(Iterable<JamStretch> jams, DriveMapColors colors) =>
      _collection(<Object>[
        for (final JamStretch jam in jams)
          if (jam.points.length >= 2)
            if (_jamColor(jam.level, colors) case final Color color)
              _line(jam.points, <String, Object>{'color': css(color)}),
      ]);

  static String signs(Iterable<({GeoPoint point, String image})> signs) =>
      _collection(<Object>[
        for (final ({GeoPoint point, String image}) sign in signs)
          _point(sign.point, <String, Object>{'image': sign.image}),
      ]);

  static String tollLabels(List<DriveToll> tolls) => _collection(<Object>[
    for (final DriveToll toll in tolls)
      _point(toll.point, <String, Object>{
        'price': toll.price,
        'name': toll.name,
      }),
  ]);

  static String weather(List<DriveWeatherPin> pins) => _collection(<Object>[
    for (final DriveWeatherPin pin in pins)
      _point(pin.point, <String, Object>{'label': pin.label}),
  ]);

  /// A model source holding [models].
  static String modelSource(Iterable<PlacedModel> models) =>
      jsonEncode(<String, Object>{'type': 'model', 'models': _models(models)});

  /// The property of a model source that places [models].
  static String modelPlaces(Iterable<PlacedModel> models) =>
      jsonEncode(<String, Object>{'models': _models(models)});

  /// Models have their front along +x (east) and Mapbox turns them clockwise.
  static Map<String, Object> _models(Iterable<PlacedModel> models) =>
      <String, Object>{
        for (final PlacedModel model in models)
          model.id: <String, Object>{
            'uri': model.uri,
            'position': <double>[model.point.longitude, model.point.latitude],
            'orientation': <double>[0, 0, wrapDegrees(model.heading - 90)],
          },
      };

  static String css(Color color) =>
      'rgba(${(color.r * 255).round()}, ${(color.g * 255).round()}, '
      '${(color.b * 255).round()}, ${color.a.toStringAsFixed(3)})';

  static Color? _jamColor(JamLevel level, DriveMapColors colors) =>
      switch (level) {
        JamLevel.free => null,
        JamLevel.moderate => colors.moderate,
        JamLevel.heavy => colors.heavy,
        JamLevel.severe => colors.severe,
      };

  static String _collection(List<Object> features) => jsonEncode(
    <String, Object>{'type': 'FeatureCollection', 'features': features},
  );

  static Map<String, Object> _line(
    List<GeoPoint> points,
    Map<String, Object> properties,
  ) => <String, Object>{
    'type': 'Feature',
    'properties': properties,
    'geometry': <String, Object>{
      'type': 'LineString',
      'coordinates': <List<double>>[
        for (final GeoPoint p in points) <double>[p.longitude, p.latitude],
      ],
    },
  };

  static Map<String, Object> _point(
    GeoPoint point,
    Map<String, Object> properties,
  ) => <String, Object>{
    'type': 'Feature',
    'properties': properties,
    'geometry': <String, Object>{
      'type': 'Point',
      'coordinates': <double>[point.longitude, point.latitude],
    },
  };
}
