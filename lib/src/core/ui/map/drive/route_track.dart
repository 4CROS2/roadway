import 'dart:math' as math;

import 'package:roadway/src/core/geo/map_viewport.dart';
import 'package:roadway/src/core/ui/map/drive/critical_spring.dart';
import 'package:roadway/src/core/ui/map/drive/mercator_point.dart';

/// Where a point falls on a [RouteTrack].
typedef TrackHit = ({
  /// Metres from the start of the route.
  double along,

  /// Metres between the point and the route.
  double offset,

  /// Compass degrees of the route there.
  double heading,
});

/// The route as a rail the vehicle runs on, measured in metres.
final class RouteTrack {
  RouteTrack._(this._points, this._meters, this._units);

  /// Null when [route] has no length.
  static RouteTrack? tryParse(List<GeoPoint> route) {
    final List<MercatorPoint> points = <MercatorPoint>[];
    final List<double> meters = <double>[];
    final List<double> units = <double>[];
    for (final GeoPoint geo in route) {
      final MercatorPoint point = MercatorPoint.fromGeo(geo);
      if (points.isEmpty) {
        points.add(point);
        meters.add(0);
        units.add(0);
        continue;
      }
      final MercatorPoint last = points.last;
      final double step = last.metersTo(point);
      if (step < 0.01) continue;
      points.add(point);
      meters.add(meters.last + step);
      final double dx = point.x - last.x;
      final double dy = point.y - last.y;
      units.add(units.last + math.sqrt(dx * dx + dy * dy));
    }
    return points.length < 2 ? null : RouteTrack._(points, meters, units);
  }

  /// Vertices sharper than this distance are rounded in [headingAt].
  static const double _headingReach = 6;

  final List<MercatorPoint> _points;
  final List<double> _meters;
  final List<double> _units;

  /// Metres.
  double get length => _meters.last;

  MercatorPoint pointAt(double along) {
    final (int i, double t) = _locate(along);
    final MercatorPoint a = _points[i];
    final MercatorPoint b = _points[i + 1];
    return MercatorPoint(a.x + (b.x - a.x) * t, a.y + (b.y - a.y) * t);
  }

  /// Compass degrees the route runs in, eased around its vertices.
  double headingAt(double along) {
    final double from = math.max(0, along - _headingReach);
    final double to = math.min(length, along + _headingReach);
    final MercatorPoint a = pointAt(from);
    final MercatorPoint b = pointAt(to);
    if (a.metersTo(b) > 0.5) return a.headingTo(b);
    final int i = _locate(along).$1;
    return _points[i].headingTo(_points[i + 1]);
  }

  /// How much of the drawn line lies behind [along], 0..1. Measured on the
  /// projected plane like Mapbox's `line-progress`, not in metres.
  double fractionAt(double along) {
    final (int i, double t) = _locate(along);
    return (_units[i] + (_units[i + 1] - _units[i]) * t) / _units.last;
  }

  /// The nearest place on the route. Where it crosses or doubles back on
  /// itself, prefers the stretch running in [heading] and close to [near]
  /// metres along.
  TrackHit project(MercatorPoint point, {double? heading, double? near}) {
    final double scale = point.metersPerUnit;
    TrackHit? best;
    double bestScore = double.infinity;
    for (int i = 0; i < _points.length - 1; i++) {
      final MercatorPoint a = _points[i];
      final MercatorPoint b = _points[i + 1];
      final double dx = b.x - a.x;
      final double dy = b.y - a.y;
      final double t =
          (((point.x - a.x) * dx + (point.y - a.y) * dy) / (dx * dx + dy * dy))
              .clamp(0, 1);
      final double ex = point.x - (a.x + dx * t);
      final double ey = point.y - (a.y + dy * t);
      final double offset = math.sqrt(ex * ex + ey * ey) * scale;
      if (offset >= bestScore) continue;
      final double along = _meters[i] + (_meters[i + 1] - _meters[i]) * t;
      final double direction = a.headingTo(b);
      double score = offset;
      if (heading != null) {
        score += shortestTurn(heading, direction).abs() / 180 * 60;
      }
      if (near != null) score += math.min(30, (along - near).abs() * 0.02);
      if (score < bestScore) {
        bestScore = score;
        best = (along: along, offset: offset, heading: direction);
      }
    }
    return best!;
  }

  (int, double) _locate(double along) {
    final double target = along.clamp(0, length);
    int low = 0;
    int high = _meters.length - 2;
    while (low < high) {
      final int middle = (low + high + 1) >> 1;
      if (_meters[middle] <= target) {
        low = middle;
      } else {
        high = middle - 1;
      }
    }
    final double span = _meters[low + 1] - _meters[low];
    return (low, (target - _meters[low]) / span);
  }
}
