import 'dart:math' as math;

import 'package:roadway/src/core/geo/map_viewport.dart';

/// A point in normalised Web Mercator: (0, 0) is the world's north-west
/// corner, y grows south. Shapes and angles match what Mapbox draws, so
/// camera maths needs no trigonometry per point.
final class MercatorPoint {
  const MercatorPoint(this.x, this.y);

  factory MercatorPoint.fromGeo(GeoPoint point) {
    final double latitude = point.latitude.clamp(-85.05112878, 85.05112878);
    final double sine = math.sin(latitude * math.pi / 180);
    return MercatorPoint(
      (point.longitude + 180) / 360,
      0.5 - math.log((1 + sine) / (1 - sine)) / (4 * math.pi),
    );
  }

  static const double _earthCircumference = 40075016.686;

  /// Logical pixels of the whole world at zoom 0.
  static const double _tileSize = 512;

  final double x;
  final double y;

  GeoPoint toGeo() {
    final double n = math.pi * (1 - 2 * y);
    final double sinh = (math.exp(n) - math.exp(-n)) / 2;
    return GeoPoint(math.atan(sinh) * 180 / math.pi, x * 360 - 180);
  }

  /// Metres one unit spans at this latitude.
  double get metersPerUnit {
    final double n = math.pi * (1 - 2 * y);
    return _earthCircumference * 2 / (math.exp(n) + math.exp(-n));
  }

  /// Units one logical pixel spans at [zoom].
  static double unitsPerPixel(double zoom) =>
      math.pow(2, -zoom).toDouble() / _tileSize;

  /// Moved [dx], [dy] units.
  MercatorPoint translate(double dx, double dy) =>
      MercatorPoint(x + dx, y + dy);

  /// Moved [meters] towards [heading], in compass degrees.
  MercatorPoint travel(double heading, double meters) {
    final double units = meters / metersPerUnit;
    final double radians = heading * math.pi / 180;
    return MercatorPoint(
      x + math.sin(radians) * units,
      y - math.cos(radians) * units,
    );
  }

  double metersTo(MercatorPoint other) {
    final double dx = other.x - x;
    final double dy = other.y - y;
    return math.sqrt(dx * dx + dy * dy) *
        MercatorPoint(x, (y + other.y) / 2).metersPerUnit;
  }

  /// Compass degrees towards [other].
  double headingTo(MercatorPoint other) =>
      (math.atan2(other.x - x, y - other.y) * 180 / math.pi + 360) % 360;
}
