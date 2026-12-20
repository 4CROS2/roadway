import 'dart:math' as math;

import 'package:roadway/src/core/geo/map_viewport.dart';

/// A route line with cumulative great-circle lengths, to find the point a given
/// fraction along it and split it there.
final class GeoPolyline {
  GeoPolyline(List<GeoPoint> points)
    : assert(points.length >= 2, 'A polyline needs two points'),
      points = List<GeoPoint>.unmodifiable(points),
      _cumulative = _cumulativeLengths(points);

  final List<GeoPoint> points;
  final List<double> _cumulative;

  /// Great-circle length in kilometres.
  double get length => _cumulative.last;

  /// The point [fraction] (0..1) of the way along the line.
  GeoPoint pointAt(double fraction) {
    final double target = fraction.clamp(0, 1) * length;
    final int i = _segmentIndex(target);
    final double start = _cumulative[i];
    final double span = _cumulative[i + 1] - start;
    final double t = span == 0 ? 0 : (target - start) / span;
    final GeoPoint a = points[i];
    final GeoPoint b = points[i + 1];
    return GeoPoint(
      a.latitude + (b.latitude - a.latitude) * t,
      a.longitude + (b.longitude - a.longitude) * t,
    );
  }

  /// The part before and after [fraction], both including the split point.
  (List<GeoPoint>, List<GeoPoint>) splitAt(double fraction) {
    final double target = fraction.clamp(0, 1) * length;
    final int i = _segmentIndex(target);
    final GeoPoint split = pointAt(fraction);
    return (
      <GeoPoint>[...points.take(i + 1), split],
      <GeoPoint>[split, ...points.skip(i + 1)],
    );
  }

  /// Kilometres along the line to the vertex nearest [point].
  double distanceAlong(GeoPoint point) {
    int nearest = 0;
    double best = double.infinity;
    for (int i = 0; i < points.length; i++) {
      final double d = _haversine(points[i], point);
      if (d < best) {
        best = d;
        nearest = i;
      }
    }
    return _cumulative[nearest];
  }

  /// Initial compass bearing in degrees (0 = north, clockwise) from [from]
  /// toward [to].
  static double bearing(GeoPoint from, GeoPoint to) {
    double radians(double degrees) => degrees * math.pi / 180;
    final double lat1 = radians(from.latitude);
    final double lat2 = radians(to.latitude);
    final double dLon = radians(to.longitude - from.longitude);
    final double y = math.sin(dLon) * math.cos(lat2);
    final double x =
        math.cos(lat1) * math.sin(lat2) -
        math.sin(lat1) * math.cos(lat2) * math.cos(dLon);
    return (math.atan2(y, x) * 180 / math.pi + 360) % 360;
  }

  int _segmentIndex(double distance) {
    int low = 0;
    int high = _cumulative.length - 2;
    while (low < high) {
      final int mid = (low + high + 1) >> 1;
      if (_cumulative[mid] <= distance) {
        low = mid;
      } else {
        high = mid - 1;
      }
    }
    return low;
  }

  static List<double> _cumulativeLengths(List<GeoPoint> points) {
    final List<double> lengths = <double>[0];
    for (int i = 1; i < points.length; i++) {
      lengths.add(lengths.last + _haversine(points[i - 1], points[i]));
    }
    return lengths;
  }

  static double _haversine(GeoPoint a, GeoPoint b) {
    const double earthRadiusKm = 6371;
    double radians(double degrees) => degrees * math.pi / 180;
    final double dLat = radians(b.latitude - a.latitude);
    final double dLon = radians(b.longitude - a.longitude);
    final double h =
        math.pow(math.sin(dLat / 2), 2) +
        math.cos(radians(a.latitude)) *
            math.cos(radians(b.latitude)) *
            math.pow(math.sin(dLon / 2), 2);
    return 2 * earthRadiusKm * math.asin(math.min(1, math.sqrt(h)));
  }
}
