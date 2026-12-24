import 'dart:math' as math;
import 'dart:typed_data';

import 'package:roadway/src/core/geo/map_viewport.dart';

/// A place on a [RouteLine], found from a point near it.
final class RouteMatch {
  const RouteMatch({
    required this.along,
    required this.offset,
    required this.heading,
  });

  /// Metres from the start of the line.
  final double along;

  /// Metres from the point to the line.
  final double offset;

  /// Compass degrees the line runs in there.
  final double heading;
}

/// A route measured in metres, to find where on it a point is.
///
/// Segments are grouped in blocks with a bounding box, so looking for a point
/// on the whole route only measures the blocks near it.
final class RouteLine {
  RouteLine(List<GeoPoint> points)
    : points = List<GeoPoint>.unmodifiable(points),
      _cumulative = _lengths(points),
      _boxes = _blockBoxes(points);

  static const int _blockSize = 64;
  static const double _metresPerDegree = 6371000 * math.pi / 180;

  /// Passes of the line by the same point closer than this are one.
  static const double _samePass = 200;

  final List<GeoPoint> points;
  final Float64List _cumulative;

  /// South, north, west and east of each block.
  final Float64List _boxes;

  /// Metres.
  double get length => _cumulative.isEmpty ? 0 : _cumulative.last;

  /// Metres from the start to the vertex [index].
  double lengthAt(int index) => _cumulative[index];

  /// The segment (by its first vertex) that contains [along].
  int segmentAt(double along) {
    int low = 0;
    int high = math.max(0, points.length - 2);
    while (low < high) {
      final int mid = (low + high + 1) >> 1;
      if (_cumulative[mid] <= along) {
        low = mid;
      } else {
        high = mid - 1;
      }
    }
    return low;
  }

  /// The line must have a point.
  GeoPoint pointAt(double along) {
    if (points.length < 2) return points.single;
    final int i = segmentAt(along);
    final double span = _cumulative[i + 1] - _cumulative[i];
    final double t = span == 0
        ? 0
        : ((along - _cumulative[i]) / span).clamp(0, 1);
    final GeoPoint a = points[i];
    final GeoPoint b = points[i + 1];
    return GeoPoint(
      a.latitude + (b.latitude - a.latitude) * t,
      a.longitude + (b.longitude - a.longitude) * t,
    );
  }

  /// The points from [along] to the end.
  List<GeoPoint> ahead(double along) => points.length < 2
      ? points
      : <GeoPoint>[pointAt(along), ...points.skip(segmentAt(along) + 1)];

  /// The place between [from] and [to] nearest to [point], at most [within]
  /// metres away. With a [penalty], the one with the least offset plus
  /// penalty; the first of equals.
  RouteMatch? nearest(
    GeoPoint point, {
    double from = 0,
    double to = double.infinity,
    double within = double.infinity,
    double Function(RouteMatch match)? penalty,
  }) {
    RouteMatch? best;
    double bestScore = double.infinity;
    _visit(point, from, to, within, (RouteMatch match) {
      final double score = match.offset + (penalty?.call(match) ?? 0);
      if (score < bestScore) {
        best = match;
        bestScore = score;
      }
    });
    return best;
  }

  /// Every time the line passes within [within] metres of [point], in order.
  /// A stretch clearly farther than another (the next bend of a hairpin) is
  /// not a pass.
  List<RouteMatch> passes(GeoPoint point, {required double within}) {
    final List<RouteMatch> passes = <RouteMatch>[];
    double last = double.negativeInfinity;
    double closest = double.infinity;
    _visit(point, 0, double.infinity, within, (RouteMatch match) {
      if (match.along - last > _samePass) {
        passes.add(match);
      } else if (match.offset < passes.last.offset) {
        passes.last = match;
      }
      last = match.along;
      closest = math.min(closest, match.offset);
    });
    return passes
        .where((RouteMatch match) => match.offset <= closest + 15)
        .toList(growable: false);
  }

  void _visit(
    GeoPoint point,
    double from,
    double to,
    double within,
    void Function(RouteMatch match) visit,
  ) {
    if (points.length < 2) return;
    final double metresPerLongitude =
        _metresPerDegree * math.cos(point.latitude * math.pi / 180);
    final double start = from.clamp(0, length);
    final double end = to.clamp(start, length);
    final int first = segmentAt(start);
    final int last = segmentAt(end);
    for (
      int block = first ~/ _blockSize;
      block <= last ~/ _blockSize;
      block++
    ) {
      if (within.isFinite &&
          _boxDistance(block, point, metresPerLongitude) > within) {
        continue;
      }
      final int stop = math.min(last, (block + 1) * _blockSize - 1);
      for (int i = math.max(first, block * _blockSize); i <= stop; i++) {
        final double span = _cumulative[i + 1] - _cumulative[i];
        if (span == 0) continue;
        // The segment in metres, with the point at the origin.
        final double ax =
            (points[i].longitude - point.longitude) * metresPerLongitude;
        final double ay =
            (points[i].latitude - point.latitude) * _metresPerDegree;
        final double dx =
            (points[i + 1].longitude - points[i].longitude) *
            metresPerLongitude;
        final double dy =
            (points[i + 1].latitude - points[i].latitude) * _metresPerDegree;
        final double t = (-(ax * dx + ay * dy) / (dx * dx + dy * dy)).clamp(
          ((start - _cumulative[i]) / span).clamp(0, 1),
          ((end - _cumulative[i]) / span).clamp(0, 1),
        );
        final double x = ax + dx * t;
        final double y = ay + dy * t;
        final double offset = math.sqrt(x * x + y * y);
        if (offset > within) continue;
        visit(
          RouteMatch(
            along: _cumulative[i] + span * t,
            offset: offset,
            heading: (math.atan2(dx, dy) * 180 / math.pi + 360) % 360,
          ),
        );
      }
    }
  }

  double _boxDistance(int block, GeoPoint point, double metresPerLongitude) {
    final int i = block * 4;
    final double y = math.max(
      0,
      math.max(_boxes[i] - point.latitude, point.latitude - _boxes[i + 1]),
    );
    final double x = math.max(
      0,
      math.max(
        _boxes[i + 2] - point.longitude,
        point.longitude - _boxes[i + 3],
      ),
    );
    final double dx = x * metresPerLongitude;
    final double dy = y * _metresPerDegree;
    return math.sqrt(dx * dx + dy * dy);
  }

  /// Metres between two points, flat: exact enough at road distances.
  static double metres(GeoPoint a, GeoPoint b) {
    final double y = (b.latitude - a.latitude) * _metresPerDegree;
    final double x =
        (b.longitude - a.longitude) *
        _metresPerDegree *
        math.cos((a.latitude + b.latitude) / 2 * math.pi / 180);
    return math.sqrt(x * x + y * y);
  }

  static Float64List _lengths(List<GeoPoint> points) {
    final Float64List lengths = Float64List(points.length);
    for (int i = 1; i < points.length; i++) {
      lengths[i] = lengths[i - 1] + metres(points[i - 1], points[i]);
    }
    return lengths;
  }

  static Float64List _blockBoxes(List<GeoPoint> points) {
    final int segments = math.max(0, points.length - 1);
    final int blocks = (segments / _blockSize).ceil();
    final Float64List boxes = Float64List(blocks * 4);
    for (int block = 0; block < blocks; block++) {
      double south = double.infinity, north = double.negativeInfinity;
      double west = double.infinity, east = double.negativeInfinity;
      final int first = block * _blockSize;
      final int last = math.min(first + _blockSize, segments);
      for (int i = first; i <= last; i++) {
        south = math.min(south, points[i].latitude);
        north = math.max(north, points[i].latitude);
        west = math.min(west, points[i].longitude);
        east = math.max(east, points[i].longitude);
      }
      boxes.setAll(block * 4, <double>[south, north, west, east]);
    }
    return boxes;
  }
}
