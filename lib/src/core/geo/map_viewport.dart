import 'dart:math' as math;

import 'package:flutter/painting.dart';

/// A WGS84 coordinate. Zero-cost over a record, compared by value.
extension type const GeoPoint._((double, double) _latLon) {
  const GeoPoint(double latitude, double longitude)
    : this._((latitude, longitude));

  double get latitude => _latLon.$1;
  double get longitude => _latLon.$2;
}

/// Web Mercator with 512 px tiles, the projection Mapbox renders with: a point
/// projected here lands on the same pixel as in a Mapbox image of the same
/// [center], [zoom] and [size].
final class MapViewport {
  const MapViewport({
    required this.center,
    required this.zoom,
    required this.size,
  });

  /// The viewport that shows every point of [points] inside [size] minus
  /// [padding], centred on their bounds.
  factory MapViewport.fit(
    Iterable<GeoPoint> points,
    Size size, {
    EdgeInsets padding = EdgeInsets.zero,
    double minZoom = 1,
    double maxZoom = 15,
  }) {
    assert(points.isNotEmpty, 'A viewport needs at least one point');
    double minX = double.infinity, minY = double.infinity;
    double maxX = -double.infinity, maxY = -double.infinity;
    for (final GeoPoint point in points) {
      final Offset m = _mercator(point);
      minX = math.min(minX, m.dx);
      maxX = math.max(maxX, m.dx);
      minY = math.min(minY, m.dy);
      maxY = math.max(maxY, m.dy);
    }

    final double width = math.max(1, size.width - padding.horizontal);
    final double height = math.max(1, size.height - padding.vertical);
    final double spanX = math.max(maxX - minX, 1e-9);
    final double spanY = math.max(maxY - minY, 1e-9);
    final double zoom = _log2(
      math.min(width / (spanX * _tileSize), height / (spanY * _tileSize)),
    ).clamp(minZoom, maxZoom);

    // Centre the bounds inside the padded area, not the whole image.
    final double scale = _tileSize * math.pow(2, zoom);
    final Offset paddingShift = Offset(
      (padding.left - padding.right) / 2,
      (padding.top - padding.bottom) / 2,
    );
    final Offset centerMercator =
        Offset((minX + maxX) / 2, (minY + maxY) / 2) - paddingShift / scale;
    return MapViewport(
      center: _unproject(centerMercator),
      zoom: zoom,
      size: size,
    );
  }

  static const double _tileSize = 512;

  final GeoPoint center;
  final double zoom;
  final Size size;

  double get _scale => _tileSize * math.pow(2, zoom);

  /// Position of [point] in logical pixels from the top-left corner.
  Offset project(GeoPoint point) {
    final Offset delta = (_mercator(point) - _mercator(center)) * _scale;
    return size.center(Offset.zero) + delta;
  }

  List<Offset> projectAll(Iterable<GeoPoint> points) =>
      points.map(project).toList(growable: false);

  @override
  bool operator ==(Object other) =>
      other is MapViewport &&
      other.center == center &&
      other.zoom == zoom &&
      other.size == size;

  @override
  int get hashCode => Object.hash(center, zoom, size);

  /// Normalised Web Mercator: (0, 0) is the north-west corner of the world.
  static Offset _mercator(GeoPoint point) {
    final double latitude = point.latitude.clamp(-85.05112878, 85.05112878);
    final double sinLat = math.sin(latitude * math.pi / 180);
    return Offset(
      (point.longitude + 180) / 360,
      0.5 - math.log((1 + sinLat) / (1 - sinLat)) / (4 * math.pi),
    );
  }

  static GeoPoint _unproject(Offset mercator) {
    final double n = math.pi - 2 * math.pi * mercator.dy;
    final double latitude =
        180 / math.pi * math.atan(0.5 * (math.exp(n) - math.exp(-n)));
    return GeoPoint(latitude, mercator.dx * 360 - 180);
  }

  static double _log2(double value) => math.log(value) / math.ln2;
}
